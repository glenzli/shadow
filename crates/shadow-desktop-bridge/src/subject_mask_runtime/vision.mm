#include "shadow-desktop-bridge/src/subject_mask_runtime/vision.rs.h"

#import <CoreVideo/CoreVideo.h>
#import <Foundation/Foundation.h>
#import <Vision/Vision.h>

#include <array>
#include <stdexcept>
#include <sys/sysctl.h>

namespace shadow_vision {
namespace {
// Keep the lock paired even if copying the native label map throws.
class ReadOnlyPixelBuffer {
  public:
    explicit ReadOnlyPixelBuffer(CVPixelBufferRef buffer) : buffer_(buffer) {
        if (CVPixelBufferLockBaseAddress(buffer_, kCVPixelBufferLock_ReadOnly) != kCVReturnSuccess)
            throw std::runtime_error("could not read Vision's foreground map");
    }
    ~ReadOnlyPixelBuffer() {
        CVPixelBufferUnlockBaseAddress(buffer_, kCVPixelBufferLock_ReadOnly);
    }
    ReadOnlyPixelBuffer(const ReadOnlyPixelBuffer&) = delete;
    ReadOnlyPixelBuffer& operator=(const ReadOnlyPixelBuffer&) = delete;

  private:
    CVPixelBufferRef buffer_;
};
} // namespace

ForegroundLabels foreground_labels(rust::Slice<const std::uint8_t> jpeg) {
    @autoreleasepool {
        VNGenerateForegroundInstanceMaskRequest* request =
            [[VNGenerateForegroundInstanceMaskRequest alloc] init];
        request.revision = VNGenerateForegroundInstanceMaskRequestRevision1;
        // Shadow already normalized image orientation in its bounded JPEG render.
        NSData* input = [NSData dataWithBytesNoCopy:const_cast<std::uint8_t*>(jpeg.data())
                                             length:jpeg.size()
                                       freeWhenDone:NO];
        VNImageRequestHandler* handler = [[VNImageRequestHandler alloc] initWithData:input
                                                                             options:@{}];
        NSError* error = nil;
        if (![handler performRequests:@[ request ] error:&error])
            throw std::runtime_error(
                error.localizedDescription.UTF8String
                    ?: "Vision could not find foreground instances"
            );
        VNInstanceMaskObservation* observation = request.results.firstObject;
        if (observation == nil || observation.allInstances.count == 0)
            return {};

        CVPixelBufferRef map = observation.instanceMask;
        if (!map || CVPixelBufferGetPixelFormatType(map) != kCVPixelFormatType_OneComponent8)
            throw std::runtime_error("Vision returned an unexpected foreground pixel format");
        const std::size_t width = CVPixelBufferGetWidth(map);
        const std::size_t height = CVPixelBufferGetHeight(map);
        const std::size_t stride = CVPixelBufferGetBytesPerRow(map);
        if (width == 0 || width > 1024 || height == 0 || height > 1024 || stride < width)
            throw std::runtime_error("Vision returned invalid foreground dimensions");
        const ReadOnlyPixelBuffer lock(map);
        const auto* pixels = static_cast<const std::uint8_t*>(CVPixelBufferGetBaseAddress(map));
        if (pixels == nullptr)
            throw std::runtime_error("Vision returned no foreground pixels");

        ForegroundLabels result;
        result.width = static_cast<std::uint32_t>(width);
        result.height = static_cast<std::uint32_t>(height);
        result.revision = static_cast<std::uint32_t>(request.revision);
        result.labels.reserve(width * height);
        for (std::size_t y = 0; y < height; ++y)
            for (std::size_t x = 0; x < width; ++x)
                result.labels.push_back(pixels[y * stride + x]);

        std::array<char, 64> build{};
        std::size_t size = build.size();
        if (sysctlbyname("kern.osversion", build.data(), &size, nullptr, 0) != 0 || size < 2
            || build[size - 1] != '\0')
            throw std::runtime_error("could not identify the macOS Vision build");
        result.os_build = rust::String(build.data());
        return result;
    }
}
} // namespace shadow_vision
