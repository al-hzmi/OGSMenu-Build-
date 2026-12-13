# OGS — Developer Challenge Proposal

Status: PROPOSED / NOT IMPLEMENTED / NOT AUTHORIZED FOR NETWORK TESTING

## Requested features

| Feature | Evidence reported in prior investigation (not independently runtime-verified) | Acceptance criteria |
| --- | --- | --- |
| Grenade launcher | GRENADE_LAUNCHER identifier | Developer confirms supported availability and authorized activation; test in approved build |
| C4 | C4 and c4_plant identifiers | Developer confirms supported availability and authorized activation; test in approved build |
| Starting balance | startMoney and startMoneyPrefsName identifiers | Developer confirms room-wide starting balance semantics, permitted values and host authority |

## Release gates

- Obtain developer confirmation of challenge scope, supported version and approved test environment.
- Use developer-supported interfaces and preserve server authorization.
- Verify availability and behavior in an authorized test build before marking any feature complete.
- No live-game modifications, injection, binary release or gameplay activation are included in this proposal.
- Do not modify main. This branch is documentation only.

The proposed features are not represented as completed or ready for release.
