#include "../OGSMenu/OGS59ClockInputPolicy.h"
#include <cassert>
#include <climits>

int main() {
    using namespace ogs59;
    assert(combineShift(0,30)==30);
    assert(combineShift(30,30)==60);
    assert(combineShift(60,-30)==30);
    assert(combineShift(0,-300)==-300);
    assert(combineShift(600,600)==900);
    assert(combineShift(-600,-600)==-900);
    assert(combineShift(900,-300)==600);
    assert(combineShift(-900,INT_MIN)==-900);
    assert(combineShift(900,INT_MAX)==900);
    assert(changeTarget(30,-30)==5);
    assert(changeTarget(30,60)==90);
    assert(changeTarget(1799,300)==1799);
    assert(changeTarget(5,-300)==5);
    assert(changeTarget(1500,INT_MAX)==1799);
    assert(changeTarget(10,INT_MIN)==5);
}
