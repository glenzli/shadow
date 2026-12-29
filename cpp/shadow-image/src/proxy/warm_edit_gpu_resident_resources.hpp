#pragma once

// This contract is Objective-C++ only. Isolate the legacy MacTypes `shadow` token while
// importing the Apple runtime so it cannot collide with Shadow's C++ namespace.
#define shadow shadow_mactypes_legacy_symbol
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#undef shadow

#include <shadow/image/decoder_types.hpp>
#include <shadow/image/sensor_clipping.hpp>
#include <shadow/image/working_rgb.hpp>

#include <cstddef>
#include <memory>
#include <optional>
#include <stop_token>
#include <string>
#include <vector>

#include "warm_edit_gpu_kernel_contract.hpp"

namespace shadow::image {
struct WarmEditPreviewGpuStats;
}

namespace shadow::image::detail {

struct PreparedMetalAdjustment;
struct WarmEditGpuAdoptedSource;

struct WarmGpuResidentLayout final {
    Dimensions dimensions;
    std::size_t source_row_stride_bytes = 0U;
    std::size_t adjusted_row_stride_bytes = 0U;
    std::size_t adjusted_sample_count = 0U;
    std::size_t adjusted_bytes = 0U;
    std::size_t rgb8_bytes = 0U;
    FloatPixelFormat pixel_format = FloatPixelFormat::unknown;
    TransferFunction transfer_function = TransferFunction::unknown;
    ImageReference reference = ImageReference::unknown;
    WorkingRgbSpace working_space;
    double level_zero_to_raster_scale_x = 1.0;
    double level_zero_to_raster_scale_y = 1.0;

    bool operator==(const WarmGpuResidentLayout&) const = default;
};

class RetainedMetalBuffer final {
  public:
    RetainedMetalBuffer() noexcept = default;
    explicit RetainedMetalBuffer(id<MTLBuffer> value) noexcept;
    ~RetainedMetalBuffer();

    RetainedMetalBuffer(const RetainedMetalBuffer&) = delete;
    RetainedMetalBuffer& operator=(const RetainedMetalBuffer&) = delete;
    RetainedMetalBuffer(RetainedMetalBuffer&& other) noexcept;
    RetainedMetalBuffer& operator=(RetainedMetalBuffer&& other) noexcept;

    [[nodiscard]] id<MTLBuffer> get() const noexcept;
    [[nodiscard]] explicit operator bool() const noexcept;

  private:
    id<MTLBuffer> value_ = nil;
};

struct WarmProgramBuffers final {
    RetainedMetalBuffer curve;
    RetainedMetalBuffer lut;
    RetainedMetalBuffer perceptual_mixer;
    RetainedMetalBuffer perceptual_range;
    RetainedMetalBuffer selective_color;
    RetainedMetalBuffer paint;
    RetainedMetalBuffer completion;
};

struct WarmProgramBufferAttempt final {
    WarmProgramBuffers buffers;
    bool cancelled = false;
    std::string diagnostic;
};

struct WarmSideBufferAttempt final {
    RetainedMetalBuffer buffer;
    bool cancelled = false;
    std::string diagnostic;
};

struct WarmRetouchBufferAttempt final {
    RetainedMetalBuffer buffer;
    bool cancelled = false;
    std::string diagnostic;
};

struct WarmLiquifyBufferAttempt final {
    RetainedMetalBuffer buffer;
    bool cancelled = false;
    std::string diagnostic;
};

struct WarmGpuSlotBuffers final {
    id<MTLBuffer> adjusted = nil;
    id<MTLBuffer> denoised = nil;
    id<MTLBuffer> sharpen_log_luminance = nil;
    id<MTLBuffer> sharpen_horizontal = nil;
    id<MTLBuffer> perceptual_small = nil;
    id<MTLBuffer> perceptual_texture = nil;
    id<MTLBuffer> local_contrast_a = nil;
    id<MTLBuffer> local_contrast_b = nil;
    id<MTLBuffer> layer_before = nil;
    id<MTLBuffer> mask_coverage_linear = nil;
    id<MTLBuffer> mask_coverage_r8 = nil;
    id<MTLBuffer> retouch_statistics = nil;
    id<MTLBuffer> retouch_summary = nil;
    id<MTLBuffer> rgb8 = nil;
    id<MTLBuffer> before_operations = nil;
    id<MTLBuffer> after_operations = nil;
    id<MTLBuffer> status = nil;
};

class WarmGpuResidentResources;

class WarmGpuSlotLease final {
  public:
    WarmGpuSlotLease(const WarmGpuSlotLease&) = delete;
    WarmGpuSlotLease& operator=(const WarmGpuSlotLease&) = delete;
    WarmGpuSlotLease(WarmGpuSlotLease&& other) noexcept;
    WarmGpuSlotLease& operator=(WarmGpuSlotLease&&) = delete;
    ~WarmGpuSlotLease();

    [[nodiscard]] WarmGpuSlotBuffers buffers() const noexcept;
    [[nodiscard]] std::string ensure_denoise_resources();
    [[nodiscard]] std::string ensure_sharpen_resources();
    [[nodiscard]] std::string ensure_clarity_resources();
    [[nodiscard]] std::string ensure_texture_clarity_resources();
    [[nodiscard]] std::string ensure_local_contrast_resources();
    [[nodiscard]] std::string ensure_layer_resources();
    [[nodiscard]] std::string ensure_mask_coverage_resources();
    [[nodiscard]] std::string ensure_retouch_resources();
    void mark_completed() noexcept;

  private:
    WarmGpuSlotLease(WarmGpuResidentResources& owner, std::size_t index) noexcept;

    WarmGpuResidentResources* owner_ = nullptr;
    std::size_t index_ = 0U;
    bool completed_ = false;

    friend class WarmGpuResidentResources;
};

struct WarmGpuResidentPreparation;

class WarmGpuResidentResources final {
  public:
    WarmGpuResidentResources(const WarmGpuResidentResources&) = delete;
    WarmGpuResidentResources& operator=(const WarmGpuResidentResources&) = delete;
    ~WarmGpuResidentResources();

    [[nodiscard]] const WarmGpuResidentLayout& layout() const noexcept;
    [[nodiscard]] id<MTLBuffer> source_buffer() const noexcept;
    [[nodiscard]] id<MTLBuffer> highlight_clipping_buffer() const noexcept;
    [[nodiscard]] bool highlight_evidence_available() const noexcept;
    [[nodiscard]] std::size_t operation_capacity() const noexcept;

    [[nodiscard]] WarmProgramBufferAttempt
    acquire_program_buffers(const PreparedMetalAdjustment& program, std::stop_token cancellation);
    [[nodiscard]] WarmSideBufferAttempt acquire_brush_index_buffer(
        const std::vector<std::uint32_t>& words,
        std::stop_token cancellation
    );
    [[nodiscard]] WarmSideBufferAttempt acquire_managed_mask_buffer(
        const std::vector<std::uint8_t>& samples,
        std::stop_token cancellation
    );
    [[nodiscard]] WarmRetouchBufferAttempt acquire_retouch_geometry_buffer(
        const std::vector<WarmRetouchWord>& words,
        std::stop_token cancellation
    );
    [[nodiscard]] WarmLiquifyBufferAttempt acquire_liquify_geometry_buffer(
        const std::vector<WarmPhotoLiquifyWord>& words,
        std::stop_token cancellation
    );
    [[nodiscard]] std::optional<WarmGpuSlotLease> acquire_slot(std::stop_token cancellation);
    [[nodiscard]] WarmEditPreviewGpuStats stats_snapshot() const noexcept;
    void record_presentation_surface_request() noexcept;
    void record_presentation_surface_publish() noexcept;
    void record_presentation_surface_fallback() noexcept;

  private:
    struct Impl;
    WarmGpuResidentResources(
        std::shared_ptr<Impl> impl,
        RetainedMetalBuffer source,
        std::size_t source_bytes,
        bool uploaded_source
    ) noexcept;

    [[nodiscard]] WarmGpuSlotBuffers slot_buffers(std::size_t index) const noexcept;
    [[nodiscard]] std::string ensure_denoise_resources(std::size_t index);
    [[nodiscard]] std::string ensure_sharpen_resources(std::size_t index);
    [[nodiscard]] std::string ensure_clarity_resources(std::size_t index);
    [[nodiscard]] std::string ensure_texture_clarity_resources(std::size_t index);
    [[nodiscard]] std::string ensure_local_contrast_resources(std::size_t index);
    [[nodiscard]] std::string ensure_layer_resources(std::size_t index);
    [[nodiscard]] std::string ensure_mask_coverage_resources(std::size_t index);
    [[nodiscard]] std::string ensure_retouch_resources(std::size_t index);
    void release_slot(std::size_t index, bool completed) noexcept;

    // Compatible source revisions share scratch slots, side tables and their device
    // budget. Each wrapper retains its own immutable scene-linear input separately.
    std::shared_ptr<Impl> impl_;
    RetainedMetalBuffer source_;
    std::size_t source_bytes_;
    bool uploaded_source_;

    friend class WarmGpuSlotLease;
    friend WarmGpuResidentPreparation prepare_warm_gpu_resident_resources(
        const FloatRgbImage& source,
        id<MTLDevice> device,
        const SensorClippingMask* sensor_clipping_mask,
        const HighlightChromaRiskMap* highlight_chroma_risk_map
    );
    friend WarmGpuResidentPreparation prepare_warm_gpu_resident_resources(
        const FloatRgbImage& source,
        id<MTLDevice> device,
        id<MTLBuffer> adopted_source,
        std::uint64_t external_resident_bytes,
        std::uint64_t resident_allowance_bytes,
        const SensorClippingMask* sensor_clipping_mask,
        const HighlightChromaRiskMap* highlight_chroma_risk_map,
        const WarmGpuResidentResources* compatible_execution
    );
};

struct WarmGpuResidentPreparation final {
    std::unique_ptr<WarmGpuResidentResources> resources;
    std::string diagnostic;
    bool reused_execution_resources = false;
};

[[nodiscard]] WarmGpuResidentPreparation prepare_warm_gpu_resident_resources(
    const FloatRgbImage& source,
    id<MTLDevice> device,
    const SensorClippingMask* sensor_clipping_mask,
    const HighlightChromaRiskMap* highlight_chroma_risk_map
);
[[nodiscard]] WarmGpuResidentPreparation prepare_warm_gpu_resident_resources(
    const FloatRgbImage& source,
    id<MTLDevice> device,
    id<MTLBuffer> adopted_source,
    std::uint64_t external_resident_bytes,
    std::uint64_t resident_allowance_bytes,
    const SensorClippingMask* sensor_clipping_mask,
    const HighlightChromaRiskMap* highlight_chroma_risk_map,
    const WarmGpuResidentResources* compatible_execution = nullptr
);

} // namespace shadow::image::detail
