#pragma once

#include "rust/cxx.h"

#include <cstdint>

namespace shadow_vision {
struct ForegroundLabels;
ForegroundLabels foreground_labels(rust::Slice<const std::uint8_t> jpeg);
} // namespace shadow_vision
