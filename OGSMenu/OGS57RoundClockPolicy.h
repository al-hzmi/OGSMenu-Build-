#pragma once
#include <cmath>
#include <cstdint>
#include <algorithm>

// Pure, replayable policy for the *real* round clock. The underlying game
// computes time left as roundDuration + referenceTime - PhotonNetwork.time.
// ReferenceTime is synchronized through room CustomProperties (same key
// and setter verified in OGS56). Local "Time.timeScale" is not involved.
namespace ogs57 {
enum class Action : uint8_t { Delta, SetRemaining, RateCorrection };
enum class Result : uint8_t {
    Allowed, InvalidRoom, NotMaster, NotPrivate, BadInput,
    BadTime, MissingSnapshot, StaleSnapshot, ClockMismatch,
    OutOfBounds, NoChange
};
struct Clock {
    // Clock sample comes from RoomController.FixedUpdate *after original call*.
    // All times in the same photon server-time domain.
    float roundDuration = NAN;
    float displayedRemaining = NAN;
    float gameReference = NAN;
    double sampledPhotonTime = NAN;
};
struct Proposal {
    Result result = Result::BadInput;
    float before = 0;
    float after = 0;
    double estimatedBeforeSeconds = NAN;
    double estimatedAfterSeconds = NAN;
};
constexpr double kMinimumSeconds = 5.0;
constexpr double kMaximumSeconds = 1800.0;
constexpr double kMaximumSampleAge = 2.5;
constexpr double kMaxSampleDisagreement = 3.5;
constexpr double kMaxShiftSeconds = 900.0;

inline bool sensibleClock(const Clock &clock, double now, float currentReference) {
    if (!std::isfinite(now) || now < 0 || now > 1e8 ||
        !std::isfinite(clock.roundDuration) ||
        !std::isfinite(clock.displayedRemaining) ||
        !std::isfinite(clock.gameReference) ||
        !std::isfinite(clock.sampledPhotonTime) ||
        clock.roundDuration < 10 || clock.roundDuration > 1800 ||
        clock.displayedRemaining < 0 || clock.displayedRemaining > 1800 ||
        std::fabs((double)clock.gameReference - currentReference) > 0.30 ||
        now < clock.sampledPhotonTime ||
        now - clock.sampledPhotonTime > kMaximumSampleAge)
        return false;
    // Validate the game mode: the value displayed by FixedUpdate must
    // actually follow the synchronized reference time model.
    double expected = (double)clock.roundDuration + currentReference -
                      clock.sampledPhotonTime;
    return std::fabs(expected - clock.displayedRemaining) <=
           kMaxSampleDisagreement;
}

inline Proposal plan(bool validRoom, bool isMaster, bool isOpen, bool isVisible,
                     Action action, double value, double now,
                     float currentReference, const Clock *sample) {
    Proposal p;
    p.before = currentReference;
    p.after = currentReference;
    if (!validRoom) { p.result = Result::InvalidRoom; return p; }
    if (!isMaster) { p.result = Result::NotMaster; return p; }
    // Do not mutate privacy settings or require hidden/closed rooms.
    // Authority check is based on the current local MasterClient.
    (void)isOpen;
    (void)isVisible;
    if (!std::isfinite(now) || now <= 0 || now > 1e8 ||
        !std::isfinite(currentReference)) {
        p.result = Result::BadTime; return p;
    }
    if (!std::isfinite(value)) { p.result = Result::BadInput; return p; }
    double estimatedBefore = NAN;
    if (sample && sensibleClock(*sample, now, currentReference))
        estimatedBefore = (double)sample->roundDuration +
                          currentReference - now;

    double delta = 0;
    if (action == Action::Delta) {
        if (value == 0 || value < -kMaxShiftSeconds ||
            value > kMaxShiftSeconds) {
            p.result = Result::BadInput; return p;
        }
        // Relative +/- operations do not need a displayed-time sample:
        // update the exact synchronized reference relative to its fresh value.
        // This also permits negative adjustments when live HUD sampling is
        // unavailable. The underlying round may end if time reaches zero.
        delta = value;
    } else if (action == Action::SetRemaining) {
        if (value < kMinimumSeconds || value > kMaximumSeconds) {
            p.result = Result::OutOfBounds; return p;
        }
        if (!sample) { p.result = Result::MissingSnapshot; return p; }
        if (!sensibleClock(*sample, now, currentReference)) {
            p.result = Result::ClockMismatch; return p;
        }
        delta = value - estimatedBefore;
    } else if (action == Action::RateCorrection) {
        // value is the signed shift computed from the elapsed wall-clock
        // since the previous authoritative property change, not a rate.
        if (!sample || !sensibleClock(*sample, now, currentReference)) {
            p.result = Result::ClockMismatch; return p;
        }
        if (value == 0 || std::fabs(value) > 18.0) {
            p.result = Result::BadInput; return p;
        }
        delta = value;
    } else { p.result = Result::BadInput; return p; }
    const double futureRef = (double)currentReference + delta;
    const double futureRemaining = std::isfinite(estimatedBefore) ?
        estimatedBefore + delta : NAN;
    if (!std::isfinite(futureRef) || futureRef < now - 7200.0 ||
        futureRef > now + 1800.0) {
        p.result = Result::OutOfBounds; return p;
    }
    if (std::isfinite(futureRemaining) &&
        (futureRemaining < kMinimumSeconds ||
         futureRemaining > kMaximumSeconds)) {
        p.result = Result::OutOfBounds; return p;
    }
    const float result = static_cast<float>(futureRef);
    if (!std::isfinite(result) ||
        std::fabs((double)result - currentReference) < 0.05) {
        p.result = Result::NoChange; return p;
    }
    p.result = Result::Allowed;
    p.before = currentReference;
    p.after = result;
    p.estimatedBeforeSeconds = estimatedBefore;
    p.estimatedAfterSeconds = futureRemaining;
    return p;
}

inline bool supportedRate(double rate) {
    return std::fabs(rate - 0.5) < 0.0001 ||
           std::fabs(rate - 1.0) < 0.0001 ||
           std::fabs(rate - 2.0) < 0.0001;
}

inline double correctionForRate(double rate, double seconds) {
    if (!supportedRate(rate) || !std::isfinite(seconds) ||
        seconds < 8.0 || seconds > 14.0) return NAN;
    return (1.0 - rate) * seconds;
}
} // namespace ogs57
