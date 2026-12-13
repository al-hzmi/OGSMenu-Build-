// OGS59 — single-room quick actions, no privacy requirement.
// Rapid taps are accepted instantly in the UI; the Photon thread submits
// bounded, coalesced CAS changes of the *existing* round-reference key.
// There is no UIKit UIAlert, no external timer, no privacy mutation.
static uintptr_t gOGS59QueuedRoom = 0;   // gStateLock
static int32_t gOGS59QueuedActor = 0;   // gStateLock
static int32_t gOGS59QueuedDelta = 0;   // gStateLock
static int32_t gOGS59QueuedTarget = 0;  // gStateLock; 0 means relative
static double gOGS59LastDispatchAt = 0.; // gStateLock
static uint32_t gOGS59QueueEpoch = 0;   // gStateLock
static volatile uint32_t gOGS59QueueErrors = 0;
static volatile uint32_t gOGS59QueueWrites = 0;
static volatile uint32_t gOGS59QueueCoalesced = 0;

// API is called by explicit UIKit button presses only, never callbacks
// sourced from other players.
static bool OGS59QueueClockAction(int32_t seconds, bool absolute) {
    uintptr_t room = 0;
    int32_t actor = 0, master = 0;
    if (!OGSReadAutoRoom(&room, &actor, &master) ||
        !room || actor <= 0 || master != actor) return false;
    if (absolute && (seconds < 5 || seconds > 1799)) return false;
    if (!absolute && (seconds == 0 || std::abs(seconds) > 300)) return false;
    OGS57DisableRate(); // Explicit taps override any approximate rate mode.
    os_unfair_lock_lock(&gStateLock);
    if (gOGS59QueuedRoom != room || gOGS59QueuedActor != actor) {
        gOGS59QueuedRoom = room;
        gOGS59QueuedActor = actor;
        gOGS59QueuedDelta = 0;
        gOGS59QueuedTarget = 0;
        ++gOGS59QueueEpoch;
    }
    if (absolute) {
        gOGS59QueuedDelta = 0;
        gOGS59QueuedTarget = seconds;
    } else {
        if (gOGS59QueuedTarget != 0) {
            gOGS59QueuedTarget = std::max(5, std::min(1799,
                gOGS59QueuedTarget + seconds));
        } else {
            gOGS59QueuedDelta = std::max(-900, std::min(900,
                gOGS59QueuedDelta + seconds));
        }
    }
    __atomic_fetch_add(&gOGS59QueueCoalesced, 1u, __ATOMIC_RELAXED);
    os_unfair_lock_unlock(&gStateLock);
    return true;
}

static bool OGS59GetPendingClock(uintptr_t room, int32_t actor,
                                 int32_t *delta, int32_t *target) {
    if (!delta || !target) return false;
    os_unfair_lock_lock(&gStateLock);
    const bool valid = room == gOGS59QueuedRoom &&
        actor == gOGS59QueuedActor && room && actor > 0;
    *delta = valid ? gOGS59QueuedDelta : 0;
    *target = valid ? gOGS59QueuedTarget : 0;
    os_unfair_lock_unlock(&gStateLock);
    return valid;
}

static void OGS59DispatchQuickClockOnPhotonThread(void) {
    uintptr_t room = 0;
    int32_t actor = 0, master = 0;
    if (!OGSReadAutoRoom(&room, &actor, &master) || master != actor) {
        // A queued request for another room or lost host never survives.
        os_unfair_lock_lock(&gStateLock);
        gOGS59QueuedRoom = 0;
        gOGS59QueuedActor = 0;
        gOGS59QueuedDelta = 0;
        gOGS59QueuedTarget = 0;
        os_unfair_lock_unlock(&gStateLock);
        return;
    }
    const double now = CFAbsoluteTimeGetCurrent();
    int32_t delta = 0, target = 0;
    bool dispatch = false;
    os_unfair_lock_lock(&gStateLock);
    const bool same = room == gOGS59QueuedRoom &&
                      actor == gOGS59QueuedActor;
    const bool pending = __atomic_load_n(&gOGS56RoundPending,
                                          __ATOMIC_ACQUIRE) != 0u;
    const bool spaced = gOGS59LastDispatchAt <= 0. ||
                        now - gOGS59LastDispatchAt >= 0.55;
    // Do not queue a conflicting compare-and-swap before the previous
    // reference-time value has had a chance to reach this client.
    const uint32_t status = __atomic_load_n(&gOGS56RoundStatus,
                                            __ATOMIC_ACQUIRE);
    const bool receiving = status == 2u && gOGS56SentAt > 0. &&
                           now >= gOGS56SentAt &&
                           now - gOGS56SentAt < 0.85;
    if (same && !pending && spaced && !receiving &&
        (gOGS59QueuedDelta != 0 || gOGS59QueuedTarget != 0)) {
        delta = gOGS59QueuedDelta;
        target = gOGS59QueuedTarget;
        gOGS59QueuedDelta = 0;
        gOGS59QueuedTarget = 0;
        gOGS59LastDispatchAt = now;
        gOGS56RoundRoom = room;
        gOGS56RoundActor = actor;
        gOGS56AddedSeconds = target == 0 ? delta : 0;
        gOGS57ClockRequestMode = target == 0 ? 0 : 1;
        gOGS57ClockRequestValue = (double)target;
        gOGS57ClockManualReading = 0.;
        gOGS57ClockQueuedAt = now;
        __atomic_store_n(&gOGS56RoundStatus, 1u, __ATOMIC_RELEASE);
        __atomic_store_n(&gOGS56RoundPending, 1u, __ATOMIC_RELEASE);
        dispatch = true;
    }
    os_unfair_lock_unlock(&gStateLock);
    if (dispatch) __atomic_fetch_add(&gOGS59QueueWrites, 1u,
                                    __ATOMIC_RELAXED);
}
