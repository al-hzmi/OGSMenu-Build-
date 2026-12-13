#include "../OGSMenu/OGSLocalTimer.h"
#include <cassert>
#include <cmath>
#include <limits>

static void equal(double actual, double expected) { assert(std::fabs(actual - expected) < 1.0e-9); }
int main() {
    using ogstimer::Timer;
    Timer t;
    equal(t.remaining, 300.0);
    t.toggle(10.0);
    t.advance(20.0);
    equal(t.remaining, 290.0);
    t.setRate(2.0, 20.0);
    t.advance(30.0);
    equal(t.remaining, 270.0);
    t.setRate(0.5, 30.0);
    t.advance(40.0);
    equal(t.remaining, 265.0);
    t.adjust(30.0, 40.0);
    equal(t.remaining, 295.0);
    t.pause(45.0);
    equal(t.remaining, 292.5);
    t.advance(100.0);
    equal(t.remaining, 292.5);
    t.setSeconds(999999.0, 100.0);
    equal(t.remaining, 5999.0);
    t.setSeconds(-5.0, 100.0);
    equal(t.remaining, 0.0);
    assert(!t.running);
    t.setRate(0.0, 100.0);
    equal(t.rate, 0.5);
    t.setRate(std::numeric_limits<double>::quiet_NaN(), 100.0);
    equal(t.rate, 0.5);
    t.toggle(100.0);
    assert(t.running);
    equal(t.remaining, 300.0);
    t.setRate(4.0, 100.0);
    t.advance(200.0);
    equal(t.remaining, 0.0);
    assert(!t.running);
    t.reset(300.0);
    equal(t.remaining, 300.0);
    equal(t.rate, 1.0);
    assert(!t.running);
    t.toggle(300.0);
    t.advance(290.0);
    equal(t.remaining, 300.0);
    t.advance(291.0);
    equal(t.remaining, 299.0);
}
