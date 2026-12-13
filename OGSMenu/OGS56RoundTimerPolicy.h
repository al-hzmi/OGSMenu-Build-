#pragma once
#include <cmath>
#include <cstdint>
namespace ogs56 {
enum class Verdict : uint8_t {
    Allowed, InvalidRoom, NotMaster, PublicOrJoinable,
    InvalidDuration, InvalidClock, UnsafeReference
};
struct RoundChange {
    Verdict verdict = Verdict::InvalidRoom;
    float oldReference = 0.0f;
    float newReference = 0.0f;
};
inline RoundChange planRoundExtension(bool roomValid, bool isMaster,
                                     bool isOpen, bool isVisible,
                                     int32_t addedSeconds,
                                     double serverTime,
                                     float oldReference) {
    if (!roomValid) return {Verdict::InvalidRoom, 0, 0};
    if (!isMaster) return {Verdict::NotMaster, 0, 0};
    // IsOpen=false is the gate; room visibility is intentionally irrelevant.
    // Friends should enter first, then the host closes new joins.
    (void)isVisible;
    if (isOpen) return {Verdict::PublicOrJoinable, 0, 0};
    if (addedSeconds != 60 && addedSeconds != 180 &&
        addedSeconds != 300 && addedSeconds != 600 &&
        addedSeconds != 900) return {Verdict::InvalidDuration, 0, 0};
    if (!std::isfinite(serverTime) || !std::isfinite(oldReference) ||
        serverTime < 0.0 || serverTime > 1.0e8)
        return {Verdict::InvalidClock, 0, 0};
    const double elapsed = serverTime - (double)oldReference;
    // Disallow stale rounds or runaway shifts; do not access gameplay state.
    if (elapsed < -1800.0 || elapsed > 7200.0)
        return {Verdict::UnsafeReference, 0, 0};
    const double target = (double)oldReference + addedSeconds;
    if (!std::isfinite(target) || target > serverTime + 1800.0 ||
        target < serverTime - 7200.0)
        return {Verdict::UnsafeReference, 0, 0};
    return {Verdict::Allowed, oldReference, static_cast<float>(target)};
}
} // namespace ogs56
