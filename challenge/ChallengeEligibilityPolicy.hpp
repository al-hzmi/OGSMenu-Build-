#pragma once

namespace ogs_challenge {
// Standalone release policy. No game hooks or activation interface.
struct Context {
    bool developerGrantVerified = false;
    bool approvedTestEnvironment = false;
    bool freshRoomState = false;
    bool sameAuthorizedRoomAndActor = false;
    bool localHost = false;
    bool hidden = false;
    bool closed = false;
    unsigned playerCount = 0;
};
constexpr bool eligible(const Context& c) noexcept {
    return c.developerGrantVerified && c.approvedTestEnvironment &&
           c.freshRoomState && c.sameAuthorizedRoomAndActor && c.localHost &&
           c.hidden && c.closed && c.playerCount >= 1 && c.playerCount <= 2;
}
constexpr bool policyTests() noexcept {
    if (eligible(Context{})) return false;
    const Context approved{true,true,true,true,true,true,true,2};
    if (!eligible(approved)) return false;
    for (unsigned i=0; i<7; ++i) {
        Context c=approved;
        switch(i) {
            case 0: c.developerGrantVerified=false; break;
            case 1: c.approvedTestEnvironment=false; break;
            case 2: c.freshRoomState=false; break;
            case 3: c.sameAuthorizedRoomAndActor=false; break;
            case 4: c.localHost=false; break;
            case 5: c.hidden=false; break;
            case 6: c.closed=false; break;
        }
        if (eligible(c)) return false;
    }
    Context c=approved;
    c.playerCount=0; if (eligible(c)) return false;
    c.playerCount=1; if (!eligible(c)) return false;
    c.playerCount=3; if (eligible(c)) return false;
    return true;
}
static_assert(policyTests(), "Challenge policy must fail closed");
} // namespace ogs_challenge
