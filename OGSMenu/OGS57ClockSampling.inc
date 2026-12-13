// Read-only observation of the game's ACTUAL displayed round-clock fields.
// Metadata 24.1, fps 3.4.0: RoomController.FixedUpdate MI30041,
// entry 0x013F4408; method pointer slot 0x02392EC8.
// Keep original callback untouched. Not a source of remote authority.
static constexpr uintptr_t kOGS57FixedUpdateSlot = 0x02392EC8u;
static constexpr uintptr_t kOGS57FixedUpdateEntry = 0x013F4408u;
static Update0Fn gOGS57OriginalFixedUpdate = nullptr;
static volatile uint32_t gOGS57ClockHookActive = 0;
static uint64_t gOGS57ClockSamples = 0; // gStateLock
static uintptr_t gOGS57ClockRoom = 0; // gStateLock
static int32_t gOGS57ClockActor = 0; // gStateLock
static double gOGS57ClockSampledAt = 0.0; // gStateLock
static ogs57::Clock gOGS57ClockSample; // gStateLock

static bool OGS57GetSample(uintptr_t room, int32_t actor,
                            ogs57::Clock *out) {
    if (!out || !room || actor <= 0) return false;
    const double now = CFAbsoluteTimeGetCurrent();
    bool found = false;
    os_unfair_lock_lock(&gStateLock);
    if (gOGS57ClockRoom == room && gOGS57ClockActor == actor &&
        gOGS57ClockSampledAt > 0.0 &&
        now >= gOGS57ClockSampledAt &&
        now - gOGS57ClockSampledAt <= 2.5) {
        *out = gOGS57ClockSample;
        found = true;
    }
    os_unfair_lock_unlock(&gStateLock);
    return found;
}

static void hook_OGS57RoomFixedUpdate(void *self, void *method) {
    Update0Fn original = __atomic_load_n(&gOGS57OriginalFixedUpdate,
                                         __ATOMIC_ACQUIRE);
    if (original) original(self, method);
    if (!self) return;
    // Throttle ALL read-only inspection; never allocate or call managed
    // methods from a UIKit timer or under the shared state lock.
    static double lastSampleAt = 0.0; // Unity thread only
    const double now = CFAbsoluteTimeGetCurrent();
    if (now - lastSampleAt < 0.50) return;
    lastSampleAt = now;
    uintptr_t room = 0;
    int32_t actor = 0, master = 0;
    float remaining = NAN, duration = NAN, reference = NAN;
    int32_t currentStatus = -1;
    if (!OGSReadAutoRoom(&room, &actor, &master) || !room || actor <= 0 ||
        !OGSReadMemory((uintptr_t)self + 0x17c, &remaining, sizeof(remaining)) ||
        !OGSReadMemory((uintptr_t)self + 0x168, &duration, sizeof(duration)) ||
        !OGSReadMemory((uintptr_t)self + 0x16c, &reference, sizeof(reference)) ||
        !OGSReadMemory((uintptr_t)self + 0x1c4, &currentStatus, sizeof(currentStatus)) ||
        !std::isfinite(remaining) || !std::isfinite(duration) ||
        !std::isfinite(reference) || remaining < 0 || remaining > 1800 ||
        duration < 10 || duration > 1800 ||
        currentStatus < 0 || currentStatus > 100) return;
    const uintptr_t timeFn = OGSResolveRVA(kOGS56PhotonTimeRVA);
    if (!timeFn || !OGSIsExecutableGameAddress(timeFn)) return;
    const double photonNow = ((OGS56NetworkTimeFn)timeFn)(nullptr);
    if (!std::isfinite(photonNow) || photonNow <= 0.0 ||
        photonNow > 1.0e8) return;
    ogs57::Clock sample;
    sample.roundDuration = duration;
    sample.displayedRemaining = remaining;
    sample.gameReference = reference;
    sample.sampledPhotonTime = photonNow;
    os_unfair_lock_lock(&gStateLock);
    gOGS57ClockRoom = room;
    gOGS57ClockActor = actor;
    gOGS57ClockSampledAt = now;
    gOGS57ClockSample = sample;
    ++gOGS57ClockSamples;
    os_unfair_lock_unlock(&gStateLock);
}
