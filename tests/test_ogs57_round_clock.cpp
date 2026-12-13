#include "../OGSMenu/OGS57RoundClockPolicy.h"
#include <cassert>
#include <cmath>
#include <limits>

int main() {
    using namespace ogs57;
    Clock sample {180.0f, 120.0f, 1000.0f, 1060.0};
    assert(sensibleClock(sample, 1060.0, 1000.0f));
    const auto target = plan(true,true,false,false,Action::SetRemaining,30.0,1060.0,1000.0f,&sample);
    assert(target.result == Result::Allowed);
    assert(std::fabs(target.after - 910.0f) < 0.01f);
    assert(std::fabs(target.estimatedAfterSeconds - 30.0) < 0.01);
    const auto down = plan(true,true,false,false,Action::Delta,-60.0,1060.0,1000.0f,&sample);
    assert(down.result == Result::Allowed && down.after == 940.0f);
    const auto up = plan(true,true,false,false,Action::Delta,300.0,1060.0,1000.0f,&sample);
    assert(up.result == Result::Allowed && up.after == 1300.0f);
    const auto fast = plan(true,true,false,false,Action::RateCorrection,-10.0,1060.0,1000.0f,&sample);
    assert(fast.result == Result::Allowed && fast.after == 990.0f);
    const auto slow = plan(true,true,false,false,Action::RateCorrection,5.0,1060.0,1000.0f,&sample);
    assert(slow.result == Result::Allowed && slow.after == 1005.0f);
    assert(plan(false,true,false,false,Action::SetRemaining,30,1060,1000,&sample).result == Result::InvalidRoom);
    assert(plan(true,false,false,false,Action::SetRemaining,30,1060,1000,&sample).result == Result::NotMaster);
    assert(plan(true,true,true,false,Action::SetRemaining,30,1060,1000,&sample).result == Result::NotPrivate);
    assert(plan(true,true,false,true,Action::SetRemaining,30,1060,1000,&sample).result == Result::NotPrivate);
    assert(plan(true,true,false,false,Action::SetRemaining,0,1060,1000,&sample).result == Result::OutOfBounds);
    assert(plan(true,true,false,false,Action::SetRemaining,1801,1060,1000,&sample).result == Result::OutOfBounds);
    assert(plan(true,true,false,false,Action::SetRemaining,30,1060,1000,nullptr).result == Result::MissingSnapshot);
    assert(plan(true,true,false,false,Action::Delta,-30,1060,1000,nullptr).result == Result::MissingSnapshot);
    assert(plan(true,true,false,false,Action::Delta,60,1060,1000,nullptr).result == Result::Allowed);
    assert(plan(true,true,false,false,Action::SetRemaining,30,1064,1000,&sample).result == Result::ClockMismatch);
    Clock wrong=sample; wrong.roundDuration=220;
    assert(plan(true,true,false,false,Action::SetRemaining,30,1060,1000,&wrong).result == Result::ClockMismatch);
    assert(plan(true,true,false,false,Action::SetRemaining,30,1060,1001,&sample).result == Result::ClockMismatch);
    assert(plan(true,true,false,false,Action::RateCorrection,-19,1060,1000,&sample).result == Result::BadInput);
    assert(plan(true,true,false,false,Action::Delta,1000,1060,1000,&sample).result == Result::BadInput);
    assert(plan(true,true,false,false,Action::Delta,-120,1060,1000,&sample).result == Result::OutOfBounds);
    assert(plan(true,true,false,false,Action::SetRemaining,30,std::numeric_limits<double>::quiet_NaN(),1000,&sample).result == Result::BadTime);
    assert(supportedRate(0.5) && supportedRate(1.0) && supportedRate(2.0) && !supportedRate(4.0));
    assert(std::fabs(correctionForRate(0.5,10.0)-5.0) < 1e-9);
    assert(std::fabs(correctionForRate(2.0,10.0)+10.0) < 1e-9);
    assert(std::isnan(correctionForRate(2.0,30.0)));
    assert(std::isnan(correctionForRate(4.0,10.0)));
}
