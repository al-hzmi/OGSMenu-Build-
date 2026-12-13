#include "../OGSMenu/OGS56RoundTimerPolicy.h"
#include <cassert>
#include <initializer_list>
#include <limits>
#include <cmath>
int main() {
    using namespace ogs56;
    for (auto delta : {60, 180, 300, 600, 900}) {
        auto a = planRoundExtension(true, true, false, false, delta, 1200.0, 1040.0f);
        assert(a.verdict == Verdict::Allowed);
        assert(std::fabs((a.newReference - a.oldReference) - delta) < 0.01f);
    }
    assert(planRoundExtension(false, true, false, false, 60, 1200, 1040).verdict == Verdict::InvalidRoom);
    assert(planRoundExtension(true, false, false, false, 60, 1200, 1040).verdict == Verdict::NotMaster);
    assert(planRoundExtension(true, true, true, false, 60, 1200, 1040).verdict == Verdict::PublicOrJoinable);
    assert(planRoundExtension(true, true, false, true, 60, 1200, 1040).verdict == Verdict::PublicOrJoinable);
    assert(planRoundExtension(true, true, false, false, 0, 1200, 1040).verdict == Verdict::InvalidDuration);
    assert(planRoundExtension(true, true, false, false, -60, 1200, 1040).verdict == Verdict::InvalidDuration);
    assert(planRoundExtension(true, true, false, false, 3600, 1200, 1040).verdict == Verdict::InvalidDuration);
    assert(planRoundExtension(true, true, false, false, 60, -10, 1040).verdict == Verdict::InvalidClock);
    assert(planRoundExtension(true, true, false, false, 60, std::numeric_limits<double>::quiet_NaN(), 1040).verdict == Verdict::InvalidClock);
    assert(planRoundExtension(true, true, false, false, 60, 1200, std::numeric_limits<float>::infinity()).verdict == Verdict::InvalidClock);
    assert(planRoundExtension(true, true, false, false, 60, 12000, 1040).verdict == Verdict::UnsafeReference);
    assert(planRoundExtension(true, true, false, false, 900, 1200, 3200).verdict == Verdict::UnsafeReference);
    assert(planRoundExtension(true, true, false, false, 900, 1200, 3000).verdict == Verdict::UnsafeReference);
}
