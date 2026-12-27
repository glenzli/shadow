#include "embedded_preview.hpp"
#include "../src/proxy/jpeg_proxy_encoding.hpp"

#include <shadow/image/decoder.hpp>
#include <jpeglib.h>

#include <algorithm>
#include <array>
#include <bit>
#include <csetjmp>
#include <cstdint>
#include <fstream>
#include <iostream>
#include <memory>
#include <optional>
#include <stdexcept>
#include <utility>

namespace {

constexpr std::uint64_t maximum_bytes = 64U * 1024U * 1024U;
constexpr std::uint32_t maximum_side = 16'384U;
constexpr std::size_t maximum_jpeg_padding = 7U;
constexpr std::size_t maximum_library_jpeg_trailer = 512U;
constexpr std::uint64_t maximum_trailer_recovery_pixels = 8'388'608U;
constexpr std::uint32_t minimum_library_edge = 768U;
constexpr std::uint32_t minimum_library_short_edge = 320U;
constexpr std::uint32_t preferred_library_edge = 2'048U;
constexpr std::uint64_t maximum_library_bytes = 8U * 1024U * 1024U;

struct JpegHeaderError final {
    jpeg_error_mgr handler{};
    std::jmp_buf recovery;
};

struct JpegHeaderReader final {
    jpeg_decompress_struct decoder{};
    JpegHeaderError error{};

    ~JpegHeaderReader() {
        jpeg_destroy_decompress(&decoder);
    }
};

extern "C" void camera_jpeg_header_error(j_common_ptr context) {
    auto* error = reinterpret_cast<JpegHeaderError*>(context->err);
    std::longjmp(error->recovery, 1);
}

void inspect_camera_jpeg(shadow::image::PreviewPayload& payload, const bool trailing_metadata) {
    const auto reader = std::make_unique<JpegHeaderReader>();
    auto& decoder = reader->decoder;
    decoder.err = jpeg_std_error(&reader->error.handler);
    reader->error.handler.error_exit = camera_jpeg_header_error;
    if (setjmp(reader->error.recovery) != 0) {
        throw std::runtime_error("embedded preview has an invalid JPEG header");
    }
    jpeg_create_decompress(&decoder);
    jpeg_mem_src(&decoder, payload.bytes.data(), static_cast<unsigned long>(payload.bytes.size()));
    auto& descriptor = payload.descriptor;
    if (jpeg_read_header(&decoder, TRUE) != JPEG_HEADER_OK || decoder.data_precision != 8
        || (decoder.num_components != 1 && decoder.num_components != 3)) {
        throw std::runtime_error("embedded preview has an unsupported JPEG sample layout");
    }
    const shadow::image::Dimensions stored{decoder.image_width, decoder.image_height};
    const shadow::image::Dimensions transposed{stored.height, stored.width};
    if (descriptor.dimensions != stored && descriptor.dimensions != transposed) {
        throw std::runtime_error("embedded preview geometry disagrees with its JPEG header");
    }
    if (trailing_metadata) {
        // Some camera containers retain a short metadata trailer in the
        // preview payload. The entropy reader locates the actual outer EOI
        // without mistaking an APP marker's thumbnail for the end of the photo.
        if (stored.pixel_count() > maximum_trailer_recovery_pixels
            || jpeg_read_coefficients(&decoder) == nullptr) {
            throw std::runtime_error("embedded preview trailer exceeds the JPEG recovery budget");
        }
        const auto trailing = decoder.src->bytes_in_buffer;
        if (trailing > maximum_library_jpeg_trailer || trailing > payload.bytes.size() - 4U
            || !jpeg_finish_decompress(&decoder) || decoder.err->num_warnings != 0) {
            throw std::runtime_error("embedded preview has an invalid JPEG trailer");
        }
        payload.bytes.resize(payload.bytes.size() - trailing);
    }
    descriptor.bits_per_channel = static_cast<std::uint16_t>(decoder.data_precision);
    descriptor.channels = static_cast<std::uint16_t>(decoder.num_components);
}

void normalize_camera_jpeg(
    shadow::image::PreviewPayload& payload, const EmbeddedPreviewPurpose purpose
) {
    auto& bytes = payload.bytes;
    auto& descriptor = payload.descriptor;
    if (descriptor.format != shadow::image::PreviewFormat::jpeg || bytes.size() < 4U
        || bytes.size() > maximum_bytes || descriptor.dimensions.width == 0U
        || descriptor.dimensions.height == 0U
        || std::max(descriptor.dimensions.width, descriptor.dimensions.height) > maximum_side
        || bytes[0] != 0xffU || bytes[1] != 0xd8U) {
        throw std::runtime_error("embedded preview is outside the bounded JPEG contract");
    }

    // Canon CR3 preview boxes can align the JPEG to eight bytes with trailing zeros.
    // Strip only that bounded padding and require the original EOI marker.
    for (std::size_t padding = 0; padding < maximum_jpeg_padding && bytes.back() == 0U; ++padding) {
        bytes.pop_back();
    }
    const auto end_marker = [&bytes] {
        return bytes.size() >= 4U && bytes[bytes.size() - 2U] == 0xffU && bytes.back() == 0xd9U;
    };
    if (!end_marker() && purpose == EmbeddedPreviewPurpose::Library) {
        const std::array<std::uint8_t, 2> marker{0xffU, 0xd9U};
        const auto start = bytes.end() - static_cast<std::ptrdiff_t>(
            std::min(bytes.size(), maximum_library_jpeg_trailer + marker.size())
        );
        if (std::search(start, bytes.end(), marker.begin(), marker.end()) != bytes.end()) {
            inspect_camera_jpeg(payload, true);
        }
    }
    if (!end_marker()) {
        throw std::runtime_error("embedded preview is missing its JPEG end marker");
    }
    // LibRaw can leave the component count unset for a valid JPEG preview.
    if (descriptor.bits_per_channel == 0U || descriptor.channels == 0U) {
        inspect_camera_jpeg(payload, false);
    }
    if (descriptor.bits_per_channel != 8U || (descriptor.channels != 1U && descriptor.channels != 3U)) {
        throw std::runtime_error("embedded preview has an unsupported JPEG sample layout");
    }
    descriptor.encoded_bytes = bytes.size();
}

void encode_camera_bitmap(shadow::image::PreviewPayload& payload, const std::int32_t orientation) {
    namespace image = shadow::image;
    auto& descriptor = payload.descriptor;
    if ((descriptor.bits_per_channel != 8U && descriptor.bits_per_channel != 16U)
        || (descriptor.channels != 1U && descriptor.channels != 3U)
        || descriptor.dimensions.pixel_count() > maximum_bytes / 3U
        || (orientation != 0 && orientation != 3 && orientation != 5 && orientation != 6)) {
        throw std::runtime_error("embedded bitmap is outside the bounded camera-preview contract");
    }
    const auto bytes_per_sample = descriptor.bits_per_channel / 8U;
    const auto expected =
        descriptor.dimensions.pixel_count() * descriptor.channels * bytes_per_sample;
    if (payload.bytes.size() != expected) {
        throw std::runtime_error("embedded bitmap has an invalid byte layout");
    }
    if (bytes_per_sample == 2U && payload.byte_order != image::ByteOrder::native
        && payload.byte_order != image::ByteOrder::little_endian
        && payload.byte_order != image::ByteOrder::big_endian) {
        throw std::runtime_error("16-bit camera preview requires an explicit byte order");
    }
    const bool little_endian = payload.byte_order == image::ByteOrder::little_endian
                               || (payload.byte_order == image::ByteOrder::native
                                   && std::endian::native == std::endian::little);
    // LibRaw preview descriptors are already in display geometry; bitmap bytes remain in the
    // stored geometry. Normalize only the camera visual, without invoking RAW development.
    const bool transpose = orientation == 5 || orientation == 6;
    const auto stored_width =
        transpose ? descriptor.dimensions.height : descriptor.dimensions.width;
    const auto stored_height =
        transpose ? descriptor.dimensions.width : descriptor.dimensions.height;
    std::vector<std::uint8_t> rgb(
        static_cast<std::size_t>(descriptor.dimensions.pixel_count() * 3U)
    );
    for (std::uint32_t y = 0U; y < descriptor.dimensions.height; ++y) {
        for (std::uint32_t x = 0U; x < descriptor.dimensions.width; ++x) {
            auto sx = transpose ? y : x;
            auto sy = transpose ? x : y;
            if (orientation == 3 || orientation == 5) {
                sx = stored_width - 1U - sx;
            }
            if (orientation == 3 || orientation == 6) {
                sy = stored_height - 1U - sy;
            }
            const auto source_pixel = static_cast<std::uint64_t>(sy) * stored_width + sx;
            const auto destination_pixel =
                static_cast<std::uint64_t>(y) * descriptor.dimensions.width + x;
            for (std::uint16_t channel = 0U; channel < 3U; ++channel) {
                const auto source_channel = descriptor.channels == 1U ? 0U : channel;
                const auto offset = static_cast<std::size_t>(
                    (source_pixel * descriptor.channels + source_channel) * bytes_per_sample
                );
                std::uint16_t value = payload.bytes[offset];
                if (bytes_per_sample == 2U) {
                    value =
                        little_endian
                            ? static_cast<std::uint16_t>(
                                  value
                                  | (static_cast<std::uint16_t>(payload.bytes[offset + 1U]) << 8U)
                              )
                            : static_cast<std::uint16_t>(
                                  (value << 8U) | payload.bytes[offset + 1U]
                              );
                    value = static_cast<std::uint16_t>(
                        (static_cast<std::uint32_t>(value) + 128U) / 257U
                    );
                }
                rgb[static_cast<std::size_t>(destination_pixel * 3U + channel)] =
                    static_cast<std::uint8_t>(value);
            }
        }
    }
    payload.bytes = image::proxy_detail::encode_proxy_jpeg(rgb, descriptor.dimensions, 90U);
    descriptor.format = image::PreviewFormat::jpeg;
    descriptor.bits_per_channel = 8U;
    descriptor.channels = 3U;
    descriptor.encoded_bytes = payload.bytes.size();
    payload.byte_order = image::ByteOrder::not_applicable;
}

[[nodiscard]] shadow::image::PreviewPayload read_camera_jpeg(
    shadow::image::DecodeSession& session, const std::size_t id, const EmbeddedPreviewPurpose purpose
) {
    auto payload = session.decode_preview(id);
    if (payload.descriptor.format == shadow::image::PreviewFormat::bitmap) {
        encode_camera_bitmap(payload, session.metadata().orientation);
    }
    normalize_camera_jpeg(payload, purpose);
    return payload;
}

} // namespace

int extract_embedded_preview(
    const std::filesystem::path& input,
    const std::filesystem::path& output,
    const std::string_view nonce
) {
    namespace image = shadow::image;
    const auto provider = image::make_photo_decoder_provider();
    const auto session = provider->open(input);
    return write_embedded_preview(*session, output, nonce);
}

int write_embedded_preview(
    shadow::image::DecodeSession& session,
    const std::filesystem::path& output,
    const std::string_view nonce,
    const EmbeddedPreviewPurpose purpose
) {
    namespace image = shadow::image;
    const auto previews = session.previews();
    const image::PreviewDescriptor* largest = nullptr;
    const image::PreviewDescriptor* library = nullptr;
    for (const auto& preview : previews) {
        if (!preview.decodable
            || (preview.format != image::PreviewFormat::jpeg
                && preview.format != image::PreviewFormat::bitmap)
            || preview.dimensions.width == 0U || preview.dimensions.height == 0U
            || std::max(preview.dimensions.width, preview.dimensions.height) > maximum_side
            || preview.encoded_bytes > maximum_bytes) {
            continue;
        }
        const auto area = preview.dimensions.pixel_count();
        if (largest == nullptr || area > largest->dimensions.pixel_count()) {
            largest = &preview;
        }
        const auto [short_edge, long_edge] = std::minmax(preview.dimensions.width, preview.dimensions.height);
        if (purpose == EmbeddedPreviewPurpose::Library && preview.format == image::PreviewFormat::jpeg
            && long_edge >= minimum_library_edge && long_edge <= preferred_library_edge
            && short_edge >= minimum_library_short_edge && preview.encoded_bytes <= maximum_library_bytes
            && (library == nullptr || area < library->dimensions.pixel_count())) {
            library = &preview;
        }
    }
    if (largest == nullptr) {
        std::cout << "shadow-embedded-preview-v1 " << nonce << " none\n";
        return 0;
    }
    std::optional<image::PreviewPayload> library_payload;
    if (library != nullptr && library != largest) {
        try {
            library_payload = read_camera_jpeg(session, library->id, purpose);
        } catch (const std::exception&) {
            // Some cameras advertise an unusable intermediate thumbnail.
            // Recover from the other descriptor in this same open session.
        }
    }
    const auto payload = library_payload ? std::move(*library_payload)
                                         : read_camera_jpeg(session, largest->id, purpose);
    const auto& descriptor = payload.descriptor;
    std::ofstream stream(output, std::ios::binary | std::ios::trunc);
    stream.write(
        reinterpret_cast<const char*>(payload.bytes.data()),
        static_cast<std::streamsize>(payload.bytes.size())
    );
    stream.close();
    if (!stream) {
        throw std::runtime_error("cannot write embedded preview output");
    }
    std::cout << "shadow-embedded-preview-v1 " << nonce << " jpeg " << descriptor.id << ' '
              << descriptor.dimensions.width << ' ' << descriptor.dimensions.height << ' '
              << descriptor.bits_per_channel << ' ' << descriptor.channels << ' '
              << payload.bytes.size() << '\n';
    return 0;
}
