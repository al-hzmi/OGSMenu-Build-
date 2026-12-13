#pragma once
#include <algorithm>
#include <cmath>

// Local-only countdown driven by a monotonic timestamp supplied by UIKit.
// It intentionally does not read or modify Photon clocks, room properties,
// Unity Time.timeScale, or multiplayer round state.
namespace ogstimer {
constexpr double kMaxSeconds = 5999.0; // 99:59
struct Timer {
    double remaining = 300.0;
    double rate = 1.0;
    double anchor = 0.0;
    bool running = false;

    void advance(double now) {
        if (!std::isfinite(now)) return;
        if (anchor <= 0.0 || now < anchor) { anchor = now; return; }
        const double elapsed = now - anchor;
        anchor = now;
        if (!running || elapsed <= 0.0) return;
        remaining = std::max(0.0, remaining - elapsed * rate);
        if (remaining <= 0.0) running = false;
    }
    void setSeconds(double seconds, double now) {
        if (!std::isfinite(seconds)) return;
        advance(now);
        remaining = std::max(0.0, std::min(seconds, kMaxSeconds));
        if (remaining <= 0.0) running = false;
    }
    void adjust(double change, double now) {
        if (!std::isfinite(change)) return;
        advance(now);
        setSeconds(remaining + change, now);
    }
    void setRate(double speed, double now) {
        if (!std::isfinite(speed) || speed < 0.25 || speed > 4.0) return;
        advance(now);
        rate = speed;
    }
    void toggle(double now) {
        advance(now);
        if (remaining <= 0.0) remaining = 300.0;
        running = !running;
    }
    void pause(double now) { advance(now); running = false; }
    void reset(double now) {
        advance(now);
        remaining = 300.0;
        rate = 1.0;
        running = false;
    }
};
} // namespace ogstimer
