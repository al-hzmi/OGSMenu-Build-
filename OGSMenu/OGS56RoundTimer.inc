// OGS56: isolated, single-shot ROOM round-reference extension request.
// This uses the SAME room-property key and float boxing path as
// RoomController.ResetGameStatus in fps 3.4.0, but without restarting
// the round, changing scores, spawning players, or editing local UI time.
// The Photon call is scheduled ONLY on PhotonHandler.Update.
static constexpr uintptr_t kOGS56RoomReferenceTimeKeySlot = 0x0283D950;
static constexpr uintptr_t kOGS56HashtableClassSlot     = 0x0281A3F8;
static constexpr uintptr_t kOGS56SystemSingleClassSlot  = 0x02815AD0;
static constexpr uintptr_t kOGS56NewObjectRVA           = 0x01294520;
static constexpr uintptr_t kOGS56ValueBoxRVA            = 0x01294484;
static constexpr uintptr_t kOGS56HashtableCtorRVA       = 0x0173AEE4;
static constexpr uintptr_t kOGS56HashtableGetRVA        = 0x0173AF94;
static constexpr uintptr_t kOGS56HashtableSetRVA        = 0x0173B00C;
static constexpr uintptr_t kOGS56SetRoomPropsRVA        = 0x013F2774;
static constexpr uintptr_t kOGS56PhotonTimeRVA          = 0x013CC16C;
static uintptr_t gOGS56RoundRoom = 0; // gStateLock
static int32_t gOGS56RoundActor = 0;   // gStateLock
// Legacy positive extension remains supported; new actions are explicit.
static int32_t gOGS56AddedSeconds = 0; // gStateLock
// Request modes: 0=relative seconds, 1=set displayed remaining,
// 2=scheduled rate correction, 3=manual displayed-time fallback.
static int32_t gOGS57ClockRequestMode = 0; // gStateLock
static double gOGS57ClockRequestValue = 0.; // gStateLock
static double gOGS57ClockManualReading = 0.; // gStateLock
static double gOGS57ClockQueuedAt = 0.; // gStateLock
static double gOGS57Rate = 1.0; // gStateLock
static uintptr_t gOGS57RateRoom = 0; // gStateLock
static int32_t gOGS57RateActor = 0; // gStateLock
static double gOGS57RateEnabledAt = 0.; // gStateLock
static double gOGS57RateLastTickAt = 0.; // gStateLock
static double gOGS57RateLastRequestAt = 0.; // gStateLock
static uint32_t gOGS57RateAttempts = 0; // gStateLock
static bool gOGS57RateAwaiting = false; // gStateLock
// Estimate is derived from explicit user input or verified live sampling.
// It is used only to stop bounded corrections before the next round ends;
// it is never displayed as if it were an authoritative server clock.
static double gOGS57RateRemainingEstimate = 0.; // gStateLock
static volatile uint32_t gOGS57RateStopped = 0;
static volatile uint32_t gOGS57RateRequested = 0;
static bool OGS57GetSample(uintptr_t room, int32_t actor, ogs57::Clock *out);

static double gOGS56LastQueueAt = 0.; // gStateLock
static volatile uint32_t gOGS56RoundPending = 0;
// 0=idle, 1=queued, 2=method called (not ACK), 3=unsafe room/client,
// 4=missing game methods/data, 5=invalid current referenceTime,
// 6=observed locally after reply (not evidence of remote success)
static volatile uint32_t gOGS56RoundStatus = 0;
static volatile uint32_t gOGS56RoundAttempts = 0;
static volatile uint32_t gOGS56RoundRejected = 0;
static double gOGS56ObservedReference = 0.;
static uintptr_t gOGS56ObserveRoom = 0;
static int32_t gOGS56ObserveActor = 0;
static double gOGS56SentAt = 0.;

typedef void *(*OGS56ObjNewFn)(void *);
typedef void *(*OGS56ValueBoxFn)(void *, void *);
typedef void (*OGS56TableCtorFn)(void *, const void *);
typedef void *(*OGS56TableGetFn)(void *, void *, const void *);
typedef void (*OGS56TableSetFn)(void *, void *, void *, const void *);
typedef void (*OGS56SetRoomPropsFn)(void *, void *, void *, bool, const void *);
typedef double (*OGS56NetworkTimeFn)(const void *);

static bool OGS56ReadRoomRef(uintptr_t room, void *key, void *floatType,
                            uintptr_t getItem, float *result, void **boxed = nullptr) {
    void *table = nullptr;
    if (!OGSReadPointer(room + 0x18u, &table) || !table) return false;
    void *object = ((OGS56TableGetFn)getItem)(table, key, nullptr);
    if (!object) return false;
    void *observedType = nullptr;
    float current = NAN;
    if (!OGSReadPointer((uintptr_t)object, &observedType) ||
        observedType != floatType ||
        !OGSReadMemory((uintptr_t)object + 0x10u, &current, sizeof(current)) ||
        !std::isfinite(current)) return false;
    *result = current;
    if (boxed) *boxed = object;
    return true;
}

static void OGS56ProcessRoundExtensionOnPhotonThread(void) {
    uintptr_t requestedRoom = 0;
    int32_t requestedActor = 0, delta = 0, mode = 0;
    double requestedValue = 0., manualReading = 0., queuedAt = 0.;
    os_unfair_lock_lock(&gStateLock);
    if (__atomic_load_n(&gOGS56RoundPending, __ATOMIC_ACQUIRE)) {
        requestedRoom = gOGS56RoundRoom;
        requestedActor = gOGS56RoundActor;
        delta = gOGS56AddedSeconds;
        mode = gOGS57ClockRequestMode;
        requestedValue = gOGS57ClockRequestValue;
        manualReading = gOGS57ClockManualReading;
        queuedAt = gOGS57ClockQueuedAt;
        __atomic_store_n(&gOGS56RoundPending, 0u, __ATOMIC_RELEASE);
    }
    os_unfair_lock_unlock(&gStateLock);

    if (!delta && mode == 0) return;
    uintptr_t room = 0;
    int32_t actor = 0, master = 0;
    uint8_t isOpen = 1, isVisible = 1;
    const bool roomValid = OGSReadAutoRoom(&room, &actor, &master) &&
        room == requestedRoom && actor == requestedActor &&
        OGSReadMemory(room + 0x38u, &isOpen, sizeof(isOpen)) &&
        OGSReadMemory(room + 0x39u, &isVisible, sizeof(isVisible));
    if (!roomValid || actor != master || isOpen || isVisible) {
        __atomic_store_n(&gOGS56RoundStatus, 3u, __ATOMIC_RELEASE);
        __atomic_fetch_add(&gOGS56RoundRejected, 1u, __ATOMIC_RELAXED);
        return;
    }

    // Game-version-locked symbols. Fail CLOSED if any slot or entry differs.
    const uintptr_t objectNew = OGSResolveRVA(kOGS56NewObjectRVA);
    const uintptr_t boxValue = OGSResolveRVA(kOGS56ValueBoxRVA);
    const uintptr_t tableCtor = OGSResolveRVA(kOGS56HashtableCtorRVA);
    const uintptr_t tableGet = OGSResolveRVA(kOGS56HashtableGetRVA);
    const uintptr_t tableSet = OGSResolveRVA(kOGS56HashtableSetRVA);
    const uintptr_t setProps = OGSResolveRVA(kOGS56SetRoomPropsRVA);
    const uintptr_t photonTime = OGSResolveRVA(kOGS56PhotonTimeRVA);
    void *key = nullptr, *hashtableType = nullptr, *floatType = nullptr;
    uint32_t keyLength = 0;
    if (!objectNew || !boxValue || !tableCtor || !tableGet ||
        !tableSet || !setProps || !photonTime ||
        !OGSIsExecutableGameAddress(objectNew) ||
        !OGSIsExecutableGameAddress(boxValue) ||
        !OGSIsExecutableGameAddress(tableCtor) ||
        !OGSIsExecutableGameAddress(tableGet) ||
        !OGSIsExecutableGameAddress(tableSet) ||
        !OGSIsExecutableGameAddress(setProps) ||
        !OGSIsExecutableGameAddress(photonTime) ||
        !OGSReadPointer(OGSResolveRVA(kOGS56RoomReferenceTimeKeySlot), &key) ||
        !OGSReadPointer(OGSResolveRVA(kOGS56HashtableClassSlot), &hashtableType) ||
        !OGSReadPointer(OGSResolveRVA(kOGS56SystemSingleClassSlot), &floatType) ||
        !key || !hashtableType || !floatType ||
        !OGSReadMemory((uintptr_t)key + 0x10u, &keyLength, sizeof(keyLength)) ||
        keyLength == 0u || keyLength > 64u) {
        __atomic_store_n(&gOGS56RoundStatus, 4u, __ATOMIC_RELEASE);
        return;
    }

    float oldReference = NAN;
    void *expectedValue = nullptr;
    if (!OGS56ReadRoomRef(room, key, floatType, tableGet,
                          &oldReference, &expectedValue)) {
        __atomic_store_n(&gOGS56RoundStatus, 5u, __ATOMIC_RELEASE);
        return;
    }
    const double now = ((OGS56NetworkTimeFn)photonTime)(nullptr);
    ogs57::Clock sample;
    ogs57::Clock *clock = OGS57GetSample(room, actor, &sample) ?
                          &sample : nullptr;
    ogs57::Proposal proposal;
    if (mode == 3) {
        // Human-supplied HUD reading is an explicit fallback when the
        // read-only RoomController clock hook has not been reached.
        const double wallElapsed = CFAbsoluteTimeGetCurrent() - queuedAt;
        const double reportedNow = manualReading - wallElapsed;
        const double shift = requestedValue - reportedNow;
        if (!std::isfinite(reportedNow) || !std::isfinite(shift) ||
            wallElapsed < 0.0 || wallElapsed > 4.0 ||
            reportedNow < 5.0 || reportedNow > 1800.0 ||
            requestedValue < 5.0 || requestedValue > 1800.0 ||
            std::fabs(shift) > 1800.0) {
            __atomic_store_n(&gOGS56RoundStatus, 8u, __ATOMIC_RELEASE);
            return;
        }
        const double targetRef = (double)oldReference + shift;
        proposal.result = std::isfinite(targetRef) &&
            targetRef >= now - 7200.0 && targetRef <= now + 1800.0 ?
            ogs57::Result::Allowed : ogs57::Result::OutOfBounds;
        proposal.before = oldReference;
        proposal.after = static_cast<float>(targetRef);
    } else if (mode == 2 && !clock) {
        // Documented manual-HUD fallback for the rate mode. Read-only
        // sampling hooks are not guaranteed to be called by Unity.
        double estimated = 0., rate = 1.0;
        os_unfair_lock_lock(&gStateLock);
        estimated = gOGS57RateRemainingEstimate;
        rate = gOGS57Rate;
        os_unfair_lock_unlock(&gStateLock);
        const double nextRef = (double)oldReference + requestedValue;
        if (rate == 1.0 || !ogs57::supportedRate(rate) ||
            !std::isfinite(estimated) || estimated < 15.0 ||
            !std::isfinite(requestedValue) ||
            std::fabs(requestedValue) > 18.0 ||
            std::fabs(requestedValue) < 0.05 ||
            !std::isfinite(nextRef) ||
            nextRef < now - 7200.0 || nextRef > now + 1800.0) {
            __atomic_store_n(&gOGS56RoundStatus, 8u, __ATOMIC_RELEASE);
            return;
        }
        proposal.result = ogs57::Result::Allowed;
        proposal.before = oldReference;
        proposal.after = static_cast<float>(nextRef);
    } else {
        const ogs57::Action action = mode == 1 ? ogs57::Action::SetRemaining :
                                   mode == 2 ? ogs57::Action::RateCorrection :
                                               ogs57::Action::Delta;
        proposal = ogs57::plan(true, true, false, false, action,
                               mode == 0 ? (double)delta : requestedValue,
                               now, oldReference, clock);
    }
    if (proposal.result != ogs57::Result::Allowed ||
        !std::isfinite(proposal.after)) {
        __atomic_store_n(&gOGS56RoundStatus,
            proposal.result == ogs57::Result::MissingSnapshot ||
            proposal.result == ogs57::Result::ClockMismatch ? 7u : 8u,
            __ATOMIC_RELEASE);
        return;
    }

    // Two independent Hashtables: new custom value + old expected value (CAS).
    // The original game uses these exact classes and boxing APIs in
    // ResetGameStatus at RVA 0x013F3C58.
    void *nextProperties = ((OGS56ObjNewFn)objectNew)(hashtableType);
    void *expectedProperties = ((OGS56ObjNewFn)objectNew)(hashtableType);
    if (!nextProperties || !expectedProperties) {
        __atomic_store_n(&gOGS56RoundStatus, 4u, __ATOMIC_RELEASE);
        return;
    }
    ((OGS56TableCtorFn)tableCtor)(nextProperties, nullptr);
    ((OGS56TableCtorFn)tableCtor)(expectedProperties, nullptr);
    float nextFloat = proposal.after;
    void *nextValue = ((OGS56ValueBoxFn)boxValue)(floatType, &nextFloat);
    if (!nextValue) {
        __atomic_store_n(&gOGS56RoundStatus, 4u, __ATOMIC_RELEASE);
        return;
    }
    ((OGS56TableSetFn)tableSet)(nextProperties, key, nextValue, nullptr);
    ((OGS56TableSetFn)tableSet)(expectedProperties, key, expectedValue, nullptr);

    // Re-evaluate authority and room identity after allocations before send.
    uintptr_t finalRoom = 0;
    int32_t finalActor = 0, finalMaster = 0;
    uint8_t finalOpen = 1, finalVisible = 1;
    if (!OGSReadAutoRoom(&finalRoom, &finalActor, &finalMaster) ||
        finalRoom != room || finalActor != actor || finalMaster != actor ||
        !OGSReadMemory(room + 0x38u, &finalOpen, sizeof(finalOpen)) ||
        !OGSReadMemory(room + 0x39u, &finalVisible, sizeof(finalVisible)) ||
        finalOpen || finalVisible) {
        __atomic_store_n(&gOGS56RoundStatus, 3u, __ATOMIC_RELEASE);
        return;
    }

    ++gOGS56RoundAttempts;
    gOGS56ObserveRoom = room;
    gOGS56ObserveActor = actor;
    gOGS56ObservedReference = (double)proposal.after;
    gOGS56SentAt = CFAbsoluteTimeGetCurrent();
    ((OGS56SetRoomPropsFn)setProps)((void *)room, nextProperties,
                                    expectedProperties, false, nullptr);
    // Method returns void. This means DISPATCHED, not successful on server.
    __atomic_store_n(&gOGS56RoundStatus, 2u, __ATOMIC_RELEASE);
}

static void OGS56ObserveRoundExtensionOnPhotonThread(void) {
    if (__atomic_load_n(&gOGS56RoundStatus, __ATOMIC_ACQUIRE) != 2u ||
        gOGS56ObserveRoom == 0u || gOGS56SentAt <= 0.) return;
    if (CFAbsoluteTimeGetCurrent() - gOGS56SentAt > 7.) return;

    uintptr_t room = 0;
    int32_t actor = 0, master = 0;
    if (!OGSReadAutoRoom(&room, &actor, &master) ||
        room != gOGS56ObserveRoom || actor != gOGS56ObserveActor) return;
    const uintptr_t getItem = OGSResolveRVA(kOGS56HashtableGetRVA);
    void *key = nullptr, *floatType = nullptr;
    if (!getItem || !OGSIsExecutableGameAddress(getItem) ||
        !OGSReadPointer(OGSResolveRVA(kOGS56RoomReferenceTimeKeySlot), &key) ||
        !OGSReadPointer(OGSResolveRVA(kOGS56SystemSingleClassSlot), &floatType) ||
        !key || !floatType) return;
    float observed = 0.0f;
    if (OGS56ReadRoomRef(room, key, floatType, getItem, &observed) &&
        std::fabs((double)observed - gOGS56ObservedReference) < 0.25)
        __atomic_store_n(&gOGS56RoundStatus, 6u, __ATOMIC_RELEASE);
    // Local observation still does NOT prove another player's timer changed.
}


// Rate simulation for the original Photon room clock. A single shared
// reference timestamp cannot encode a continuous multiplier for stock
// clients; these bounded, spaced corrections only approximate x0.5/x2.
// No background timers, no per-frame property writes, hard 24-request cap.
static void OGS57DisableRate(void) {
    os_unfair_lock_lock(&gStateLock);
    gOGS57Rate = 1.0;
    gOGS57RateAwaiting = false;
    gOGS57RateRoom = 0;
    gOGS57RateActor = 0;
    os_unfair_lock_unlock(&gStateLock);
    __atomic_fetch_add(&gOGS57RateStopped, 1u, __ATOMIC_RELAXED);
}

static void OGS57RatePhotonTick(void) {
    double rate = 1.0, since = 0.0, last = 0.0, lastSend = 0.0;
    uintptr_t expectedRoom = 0;
    int32_t expectedActor = 0;
    uint32_t attempts = 0;
    bool awaiting = false;
    os_unfair_lock_lock(&gStateLock);
    rate = gOGS57Rate;
    since = gOGS57RateEnabledAt;
    last = gOGS57RateLastTickAt;
    lastSend = gOGS57RateLastRequestAt;
    expectedRoom = gOGS57RateRoom;
    expectedActor = gOGS57RateActor;
    attempts = gOGS57RateAttempts;
    awaiting = gOGS57RateAwaiting;
    os_unfair_lock_unlock(&gStateLock);
    if (rate == 1.0) return;

    const double wallNow = CFAbsoluteTimeGetCurrent();
    uintptr_t room = 0;
    int32_t actor = 0, master = 0;
    uint8_t open = 1, visible = 1;
    if (!ogs57::supportedRate(rate) || since <= 0 ||
        wallNow < since || wallNow - since > 300.0 ||
        attempts >= 24u ||
        !OGSReadAutoRoom(&room, &actor, &master) ||
        room != expectedRoom || actor != expectedActor ||
        master != actor ||
        !OGSReadMemory(room + 0x38u, &open, sizeof(open)) ||
        !OGSReadMemory(room + 0x39u, &visible, sizeof(visible)) ||
        open || visible) {
        OGS57DisableRate();
        return;
    }
    const uint32_t status = __atomic_load_n(&gOGS56RoundStatus, __ATOMIC_ACQUIRE);
    if (awaiting) {
        if (status == 6u) {
            os_unfair_lock_lock(&gStateLock);
            gOGS57RateAwaiting = false;
            os_unfair_lock_unlock(&gStateLock);
            return;
        }
        if ((lastSend > 0 && wallNow - lastSend > 8.0) ||
            (status != 1u && status != 2u)) {
            OGS57DisableRate();
        }
        return;
    }
    if (last <= 0.0 || wallNow < last) {
        OGS57DisableRate();
        return;
    }
    const double dt = wallNow - last;
    if (dt < 10.0) return;
    // No "catch-up flood" after application suspension or callback stalls.
    if (dt > 14.0) { OGS57DisableRate(); return; }
    const double shift = ogs57::correctionForRate(rate, dt);
    if (!std::isfinite(shift) || std::fabs(shift) < 0.05) {
        OGS57DisableRate(); return;
    }
    ogs57::Clock sample;
    const bool sampled = OGS57GetSample(room, actor, &sample);
    double estimate = 0.0;
    os_unfair_lock_lock(&gStateLock);
    estimate = gOGS57RateRemainingEstimate;
    os_unfair_lock_unlock(&gStateLock);
    if (!sampled && (!std::isfinite(estimate) ||
                     estimate - rate * dt < 15.0)) {
        OGS57DisableRate(); return;
    }
    if (sampled && sample.displayedRemaining - rate * dt < 15.0) {
        OGS57DisableRate(); return;
    }

    bool queued = false;
    os_unfair_lock_lock(&gStateLock);
    if (gOGS57Rate == rate &&
        gOGS57RateRoom == room && gOGS57RateActor == actor &&
        !gOGS57RateAwaiting &&
        !__atomic_load_n(&gOGS56RoundPending, __ATOMIC_ACQUIRE)) {
        gOGS56RoundRoom = room;
        gOGS56RoundActor = actor;
        gOGS56AddedSeconds = 0;
        gOGS57ClockRequestMode = 2;
        gOGS57ClockRequestValue = shift;
        gOGS57ClockManualReading = 0.0;
        gOGS57ClockQueuedAt = wallNow;
        gOGS57RateLastTickAt = wallNow;
        gOGS57RateLastRequestAt = wallNow;
        ++gOGS57RateAttempts;
        gOGS57RateRemainingEstimate = sampled ?
            (double)sample.displayedRemaining - rate * dt :
            estimate - rate * dt;
        gOGS57RateAwaiting = true;
        gOGS56LastQueueAt = wallNow;
        __atomic_store_n(&gOGS56RoundStatus, 1u, __ATOMIC_RELEASE);
        __atomic_store_n(&gOGS56RoundPending, 1u, __ATOMIC_RELEASE);
        queued = true;
    }
    os_unfair_lock_unlock(&gStateLock);
    if (queued) __atomic_fetch_add(&gOGS57RateRequested, 1u, __ATOMIC_RELAXED);
    else OGS57DisableRate();
}
