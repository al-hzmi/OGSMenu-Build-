#pragma once
#include <algorithm>
#include <cstdint>

namespace ogs59 {
// This is input coalescing, not a network retry loop. Hard cap on queued
// relative seconds prevents repeated taps from generating unbounded jumps.
constexpr int32_t kMaxPendingShift = 900;
constexpr int32_t kMinTargetSeconds = 5;
constexpr int32_t kMaxTargetSeconds = 1799;
inline int32_t combineShift(int32_t current, int32_t added) {
    int64_t total = static_cast<int64_t>(current) + added;
    if (total > kMaxPendingShift) return kMaxPendingShift;
    if (total < -kMaxPendingShift) return -kMaxPendingShift;
    return static_cast<int32_t>(total);
}
inline int32_t changeTarget(int32_t current, int32_t added) {
    int64_t next = static_cast<int64_t>(current) + added;
    return static_cast<int32_t>(std::max<int64_t>(kMinTargetSeconds,
        std::min<int64_t>(kMaxTargetSeconds, next)));
}
}
