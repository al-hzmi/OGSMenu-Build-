#include "OGS51TrainingPolicy.h"
#include "OGS56RoundTimerPolicy.h"
#include "OGS57RoundClockPolicy.h"
#include "OGS59ClockInputPolicy.h"
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <os/lock.h>
#include <mach-o/dyld.h>
#include <mach/mach.h>
#include <stdint.h>
#include <stdbool.h>
#include <string.h>
#include <stdlib.h>
#include <math.h>
#include <mach/vm_region.h>
#include "OGSShieldPolicy.h"
#include <initializer_list>

#define OGS_MAX_PEERS       64
#define OGS_MAX_NAME_BYTES  128
#define OGS_MAX_STRING_LEN  256

static NSString * const kDefaultGitHubConfigURL = @"https://raw.githubusercontent.com/al-hzmi/OGSMenu-Build-/main/ogs_config.json";

static NSArray<NSString *> *OGSCandidateCloudURLs(NSString *customURL) {
    NSMutableArray<NSString *> *urls = [NSMutableArray array];
    if (customURL.length > 8) [urls addObject:customURL];
    [urls addObject:@"https://raw.githubusercontent.com/al-hzmi/OGSMenu-Build-/main/ogs_config.json"];
    [urls addObject:@"https://raw.githubusercontent.com/al-hzmi/OGSMenu-Build-/main/OGSMenu/ogs_config.json"];
    [urls addObject:@"https://raw.githubusercontent.com/Al-hzmi/ogsmenu/main/ogs_config.json"];
    return urls;
}

// ============================================================
// MARK: - Verified Engine Offsets
// ============================================================
static const uintptr_t RVA_PHOTON_NET_TYPEINFO = 0x0281B1C8;

typedef struct {
    uintptr_t tblCashUpdate;
    uintptr_t tblChatUpdate;
    uintptr_t tblSendChatRemote;
    uintptr_t tblOnEvent;
    uintptr_t tblLeaveRoom;
    uintptr_t tblType4995LeaveRoom;
    uintptr_t tblOnMasterSwitched1;
    uintptr_t tblOnMasterSwitched2;
    uintptr_t tblOnMasterSwitched3;
    uintptr_t tblOnMasterSwitched4;
    uintptr_t tblOnMasterSwitched5;
    uintptr_t tblPeerSync;
    uintptr_t tblSetMaster;
    uintptr_t tblOnDisconnect;

    uintptr_t rvaSetTimescale;
    uintptr_t rvaInRoom;
    uintptr_t rvaIsMaster;
    uintptr_t rvaGetMasterPeer;
    uintptr_t rvaGetLocalPlayer;
    uintptr_t rvaGetRoom;
    uintptr_t rvaAllPlayers;
    uintptr_t rvaGetPeers;
    uintptr_t rvaPlayerGetName;
    uintptr_t rvaPlayerGetID;
    uintptr_t rvaNetPeerGetMMasterId;
    uintptr_t rvaNetPeerSetMMasterId;
    uintptr_t rvaNetPeerSetMasterProp;
    uintptr_t rvaIsLocalClientInside;
    uintptr_t rvaArabicFix;
    uintptr_t rvaFastAllocateString;

    // Aimbot & Unity RVAs
    uintptr_t rvaCameraGetMain;
    uintptr_t rvaComponentGetTransform;
    uintptr_t rvaTransformGetPosition;
    uintptr_t rvaTransformLookAtVec3;

    // Damage & Magic Bullet RVAs
    uintptr_t rvaApplyDamage;
    uintptr_t rvaDamageRemote;
} OGSOffsetsConfig;

static OGSOffsetsConfig gOffsets = {
    0x23918B8, // tblCashUpdate
    0x238FD68, // tblChatUpdate
    0x238FD80, // tblSendChatRemote
    0x2390048, // tblOnEvent
    0x2390A10, // tblLeaveRoom
    0x238E518, // tblType4995LeaveRoom
    0x2392628, // tblOnMasterSwitched1
    0x2391000, // tblOnMasterSwitched2
    0x238F228, // tblOnMasterSwitched3
    0x23903E0, // tblOnMasterSwitched4
    0x238E730, // tblOnMasterSwitched5
    0x2390A98, // tblPeerSync
    0x2390AA0, // tblSetMaster
    0x2391930, // tblOnDisconnect

    0x198AC4C, // rvaSetTimescale
    0x013CC38C, // rvaInRoom
    0x013CC2BC, // rvaIsMaster
    0x013CACA4, // rvaGetMasterPeer
    0x013CABF0, // rvaGetLocalPlayer
    0x013CAB28, // rvaGetRoom
    0x013CAEC4, // rvaAllPlayers
    0x013CAF78, // rvaGetPeers
    0x013D7534, // rvaPlayerGetName
    0x013CC384, // rvaPlayerGetID
    0x013AB2A4, // rvaNetPeerGetMMasterId
    0x013AB2AC, // rvaNetPeerSetMMasterId
    0x013B0C54, // rvaNetPeerSetMasterProp
    0x013FD758, // rvaIsLocalClientInside
    0x0130F538, // rvaArabicFix
    0x01B33DB8, // rvaFastAllocateString

    0x19655A4, // rvaCameraGetMain
    0x1966984, // rvaComponentGetTransform
    0x198B948, // rvaTransformGetPosition
    0x198CCFC, // rvaTransformLookAtVec3

    0x13E7360, // rvaApplyDamage
    0x13E7588  // rvaDamageRemote
};

// ============================================================
// MARK: - Function Signatures & Math Structs
// ============================================================
struct Vector3 {
    float x, y, z;
};

typedef void    (*Update0Fn)(void *, void *);
typedef void    (*SetTime1Fn)(float, void *);
typedef void    (*SendChatRemoteFn)(void *, void *, void *, int32_t, bool, const void *);
typedef void    (*OnEventFn)(void *, void *, void *);
typedef bool    (*LeaveRoomFn)(int32_t, void *);
typedef void    (*Type4995LeaveFn)(void *, void *);
typedef void    (*OnMasterSwitchFn)(void *, void *, void *);
typedef bool    (*Bool0Fn)(void *);
typedef void*   (*Object0Fn)(void *);
typedef bool    (*PeerAction1Fn)(void *, void *);
typedef void*   (*PlayerGetNameFn)(void *, void *);
typedef int32_t (*PlayerGetIDFn)(void *, void *);
typedef int32_t (*GetMasterIdFn)(void *, void *);
typedef void    (*SetMasterIdFn)(void *, int32_t, void *);
typedef void*   (*ArabicFixFn)(void *, void *);
typedef void*   (*FastAllocateStringFn)(int32_t length, const void *);
typedef void    (*OnDisconnectFn)(void *, void *, void *);

// IL2CPP fps 3.4.0: values points to Int32[3], not an ARM64 float register.
typedef void (*ApplyDamageFn)(void *, void *, const void *);
typedef void (*DamageRemoteFn)(void *, void *, int32_t, const void *);

// Unity Engine Signatures
typedef void*   (*Camera_GetMain_Fn)();
typedef void*   (*Component_GetTransform_Fn)(void *component, const void *method);
typedef Vector3 (*Transform_GetPosition_Fn)(void *transform, const void *method);
typedef void    (*Transform_LookAt_Vec3_Fn)(void *transform, Vector3 worldPosition, const void *method);

static Update0Fn        orig_CashUpdate      = NULL;
static Update0Fn        orig_ChatUpdate      = NULL;
static SendChatRemoteFn orig_SendChatRemote  = NULL;
static OnDisconnectFn   orig_OnDisconnect    = NULL;
static OnEventFn        orig_OnEvent         = NULL;
static OnEventFn        orig_OnOperationResponse = NULL;
static Update0Fn        orig_PhotonHandlerUpdate = NULL;
static LeaveRoomFn      orig_LeaveRoom       = NULL;
static Type4995LeaveFn  orig_Type4995Leave   = NULL;
static OnMasterSwitchFn orig_OnMasterSwitch1 = NULL;
static OnMasterSwitchFn orig_OnMasterSwitch2 = NULL;
static OnMasterSwitchFn orig_OnMasterSwitch3 = NULL;
static OnMasterSwitchFn orig_OnMasterSwitch4 = NULL;
static OnMasterSwitchFn orig_OnMasterSwitch5 = NULL;
// MD31058: GameLogic.OnMasterClientSwitched() has NO PhotonPlayer argument.
static void (*orig_GameLogicMasterSwitch)(void *, void *) = NULL;
static Update0Fn orig_WorkerInGameDisconnected = NULL;

static ApplyDamageFn  orig_ApplyDamage = NULL;
static DamageRemoteFn orig_DamageRemote = NULL;
// PlayerNetwork.KillPlayer has one explicit IL2CPP argument (preserved as an
// unmodified raw machine word). Passive diagnostics only, never block a kill.
typedef void (*OGSKillPlayerFn)(void *, uintptr_t, const void *);
static OGSKillPlayerFn orig_OGSKillPlayer = NULL;
// FPSWeapon.FireOneShot() instance ABI: self, MethodInfo* (MD30438).
typedef void (*KnifeFire28Fn)(void*, const void*);
static KnifeFire28Fn orig_KnifeFire28 = NULL;
// fps ARM64 FPSWeapon.ShootBullet(Vector3, Vector3): two Vector3 arguments
// travel in s0..s5; this hook leaves all other weapons unchanged.
typedef void (*KnifeShoot29Fn)(void *, Vector3, Vector3, const void *);
static KnifeShoot29Fn orig_KnifeShoot29 = NULL;
// OGS31 FPSWeapon.Fire2 / GrenadeShootm: no explicit method parameters.
typedef void (*OGSWeaponZeroFn)(void *, const void *);
static OGSWeaponZeroFn orig_OGSGrenadeFire2 = NULL;
static OGSWeaponZeroFn orig_OGSGrenadeShoot = NULL;

// ============================================================
// MARK: - Thread-Safe Runtime State & Locks
// ============================================================
static os_unfair_lock gBanSetLock   = OS_UNFAIR_LOCK_INIT;
static os_unfair_lock gStateLock    = OS_UNFAIR_LOCK_INIT;
static os_unfair_lock gSnapshotLock = OS_UNFAIR_LOCK_INIT;
static os_unfair_lock gHookInstallLock = OS_UNFAIR_LOCK_INIT; // serialize installer only

// OGS36: user-requested SELF nickname edit, bound to the same room/actor.
// UIKit only queues a string; the Photon Update thread performs the call.
static NSString *gOGSSelfNicknamePending = nil; // gStateLock
static uintptr_t gOGSSelfNicknameRoom = 0;       // gStateLock
static int32_t gOGSSelfNicknameActor = 0;        // gStateLock
static double gOGSSelfNicknameLastQueuedAt = 0.; // gStateLock
// Name pairing state is scoped to the current local actor and room.
typedef enum : uint8_t { OGSNameManual, OGSNamePair, OGSNameRestore } OGSNameAction;
static OGSNameAction gOGSNamePendingAction = OGSNameManual; // gStateLock
static NSString *gOGSNameBeforePair = nil; // gStateLock
static uintptr_t gOGSNameBeforePairRoom = 0; // gStateLock
static int32_t gOGSNameBeforePairActor = 0; // gStateLock
static volatile uint32_t gOGSSelfNicknameQueuedCount = 0;
static volatile uint32_t gOGSSelfNicknameLocalApplied = 0;
static volatile uint32_t gOGSSelfNicknameRejected = 0;
static volatile uint32_t gOGSSelfNicknameFailed = 0;

typedef struct {
    volatile bool     inRoom;
    volatile bool     isMaster;
    volatile bool     heldMasterStably;
    volatile uint32_t selectedPeer;
    volatile float    gameSpeed;
    volatile bool     speedDirty;
    volatile uint64_t readFailures;
    volatile int32_t  autoHostOn;
    volatile int32_t  aimbotOn;
    volatile int32_t  godModeOn;       // منع استلام الضرر
    volatile int32_t  magicBulletOn;   // مضاعفة الضرر
    volatile int32_t  antiKickHardLock;
    volatile int32_t  chatMode;
    volatile int32_t  kickMsgArmed;
    volatile int32_t  forceHostReq;
    volatile int32_t  kickTargetID;
    volatile int32_t  kickRetries;
    volatile int32_t  insideNetworkEvent;
    volatile int32_t  userInitiatedLeave;
    volatile uint32_t blockedKicksCount;
    volatile int32_t  cachedLocalActorID;
    void * volatile   capturedNetPeer;
    double            roomEnterTime;
    double            masterAcquiredTime;
    double            lastMasterClaimTime;
    double            lastKickPacketTime;
    double            lastUnityFrameTick;
    double            lastThreatTime;
    char              kickTargetName[OGS_MAX_NAME_BYTES];
    char              lastHijackerName[OGS_MAX_NAME_BYTES];
    char              customKickPhrase[OGS_MAX_NAME_BYTES];
} OGSRuntimeState;

static OGSRuntimeState gOGS = {
    false, // inRoom
    false, // isMaster
    false, // heldMasterStably
    0,     // selectedPeer
    1.0f,  // gameSpeed
    false, // speedDirty
    0,     // readFailures
    0,     // autoHostOn (legacy Unity tick path unused)
    0,     // aimbotOn
    0,     // godModeOn
    0,     // magicBulletOn
    0,     // antiKickHardLock
    0,     // chatMode
    0,     // kickMsgArmed
    0,     // forceHostReq
    -1,    // kickTargetID
    0,     // kickRetries
    0,     // insideNetworkEvent
    0,     // userInitiatedLeave
    0,     // blockedKicksCount
    0,     // cachedLocalActorID
    NULL,  // capturedNetPeer
    0.0,   // roomEnterTime
    0.0,   // masterAcquiredTime
    0.0,   // lastMasterClaimTime
    0.0,   // lastKickPacketTime
    0.0,   // lastUnityFrameTick
    0.0,   // lastThreatTime
    {0},   // kickTargetName
    {0},   // lastHijackerName
    " تم طرده من الغرفة " // customKickPhrase
};

// عداد ذكي لمنع الفيض الشبكي (Server Flood) ضد اللاعبين الذين لديهم مضاد طرد
typedef struct {
    int32_t actorID;
    int32_t attempts;
    double  lastAttemptTime;
} OGSAutoKickTracker;

static OGSAutoKickTracker gAutoKickTrackers[OGS_MAX_PEERS];

static void OGSResetAutoKickTrackers(void) {
    os_unfair_lock_lock(&gStateLock);
    memset(gAutoKickTrackers, 0, sizeof(gAutoKickTrackers));
    os_unfair_lock_unlock(&gStateLock);
}

static bool OGSIsAutoKickAllowedForActor(int32_t actorID, double now) {
    if (actorID <= 0) return true;
    bool allowed = false;
    os_unfair_lock_lock(&gStateLock);
    int emptySlot = -1;
    int foundSlot = -1;
    for (int i = 0; i < OGS_MAX_PEERS; i++) {
        if (gAutoKickTrackers[i].actorID == actorID) {
            foundSlot = i;
            break;
        }
        if (emptySlot == -1 && gAutoKickTrackers[i].actorID == 0) {
            emptySlot = i;
        }
    }
    if (foundSlot == -1) {
        int slot = (emptySlot != -1) ? emptySlot : 0;
        gAutoKickTrackers[slot].actorID = actorID;
        gAutoKickTrackers[slot].attempts = 1;
        gAutoKickTrackers[slot].lastAttemptTime = now;
        allowed = true;
    } else {
        // إذا تم إرسال 6 محاولات طرد ولم يخرج اللاعب (لديه مضاد)، نتوقف مؤقتاً لمنع السيرفر من طردنا
        if (gAutoKickTrackers[foundSlot].attempts < 6) {
            if ((now - gAutoKickTrackers[foundSlot].lastAttemptTime) >= 0.35) {
                gAutoKickTrackers[foundSlot].attempts++;
                gAutoKickTrackers[foundSlot].lastAttemptTime = now;
                allowed = true;
            }
        } else if ((now - gAutoKickTrackers[foundSlot].lastAttemptTime) >= 8.0) {
            // إعادة محاولة هادئة كل 8 ثوانٍ فقط دون التسبب في فيض للسيرفر
            gAutoKickTrackers[foundSlot].attempts = 1;
            gAutoKickTrackers[foundSlot].lastAttemptTime = now;
            allowed = true;
        }
    }
    os_unfair_lock_unlock(&gStateLock);
    return allowed;
}

static void OGSResetTrackerForActor(int32_t actorID) {
    if (actorID <= 0) return;
    os_unfair_lock_lock(&gStateLock);
    for (int i = 0; i < OGS_MAX_PEERS; i++) {
        if (gAutoKickTrackers[i].actorID == actorID) {
            gAutoKickTrackers[i].attempts = 0;
            gAutoKickTrackers[i].lastAttemptTime = 0.0;
            break;
        }
    }
    os_unfair_lock_unlock(&gStateLock);
}

// ============================================================
// MARK: - Safe Memory Layer & Image Resolver
// ============================================================
static volatile uintptr_t gImageBase = 0;

static uintptr_t OGSFindGameImage(void) {
    uintptr_t cached = __atomic_load_n(&gImageBase, __ATOMIC_ACQUIRE);
    if (cached) return cached;

    uint32_t count = _dyld_image_count();
    for (uint32_t i = 0; i < count; i++) {
        const char *name = _dyld_get_image_name(i);
        if (!name) continue;
        const char *last = strrchr(name, '/');
        const char *file = last ? last + 1 : name;
        if (strcmp(file, "fps") != 0) continue;

        const struct mach_header *header = _dyld_get_image_header(i);
        if (!header) continue;
        uintptr_t base = (uintptr_t)header;
        __atomic_store_n(&gImageBase, base, __ATOMIC_RELEASE);
        NSLog(@"[OGS] Found fps image: %s header=%p", name, header);
        return base;
    }
    return 0;
}

static uintptr_t OGSResolveRVA(uintptr_t rva) {
    if (!rva) return 0;
    uintptr_t base = OGSFindGameImage();
    if (!base || (UINTPTR_MAX - base < rva)) return 0;
    return base + rva;
}

static bool OGSReadMemory(uintptr_t address, void *output, size_t size) {
    if (address < 0x100000000ULL || !output || size == 0) return false;
    vm_size_t copied = 0;
    kern_return_t kr = vm_read_overwrite(mach_task_self(), (vm_address_t)address, (vm_size_t)size, (vm_address_t)output, &copied);
    if (kr != KERN_SUCCESS || copied != (vm_size_t)size) {
        __atomic_fetch_add(&gOGS.readFailures, 1, __ATOMIC_RELAXED);
        return false;
    }
    return true;
}

static bool OGSReadPointer(uintptr_t address, void **output) {
    if (!output) return false;
    uintptr_t value = 0;
    if (!OGSReadMemory(address, &value, sizeof(value))) return false;
    if (value < 0x100000000ULL) return false;
    *output = (void *)value;
    return true;
}

// ============================================================
// MARK: - Safe IL2CPP Strings
// ============================================================
static NSString *OGSReadIl2CppString(void *object) {
    if (!object || (uintptr_t)object < 0x100000000ULL) return nil;
    uintptr_t address = (uintptr_t)object;
    int32_t length = 0;
    if (!OGSReadMemory(address + 0x10, &length, sizeof(length))) return nil;
    if (length <= 0 || length > OGS_MAX_STRING_LEN) return nil;
    size_t bytes = (size_t)length * sizeof(unichar);
    unichar *buffer = (unichar *)calloc((size_t)length, sizeof(unichar));
    if (!buffer) return nil;
    if (!OGSReadMemory(address + 0x14, buffer, bytes)) { free(buffer); return nil; }
    NSString *result = [[NSString alloc] initWithCharacters:buffer length:(NSUInteger)length];
    free(buffer);
    return result;
}

static void *OGSManagedStringFromNSString(NSString *text) {
    if (!text) return NULL;
    NSUInteger nsLen = text.length;
    if (nsLen == 0 || nsLen > INT32_MAX) return NULL;
    uintptr_t addr = OGSResolveRVA(gOffsets.rvaFastAllocateString);
    if (!addr) return NULL;
    FastAllocateStringFn allocString = (FastAllocateStringFn)addr;
    void *managed = allocString((int32_t)nsLen, NULL);
    if (!managed) return NULL;
    unichar *chars = (unichar *)((uintptr_t)managed + 0x14);
    [text getCharacters:chars range:NSMakeRange(0, nsLen)];
    return managed;
}

// Foundation's controlCharacterSet also includes Unicode Cf format marks.
// A leading RLM (U+200F) is common in Arabic/stylized nicknames, and was
// rejected by OGS39 despite being harmless as a nickname character.
// Allow only the explicitly enumerated formatting marks. Continue rejecting
// C0/C1 controls and bidi embedding/override characters that can spoof UI.
static bool OGSHasForbiddenNicknameControls(NSString *text) {
    NSCharacterSet *controls = [NSCharacterSet controlCharacterSet];
    for (NSUInteger index = 0; index < text.length; ++index) {
        unichar c = [text characterAtIndex:index];
        if (![controls characterIsMember:c]) continue;
        if (c == 0x061C || // Arabic Letter Mark
            c == 0x200C || // Zero Width Non-Joiner
            c == 0x200D || // Zero Width Joiner
            c == 0x200E || // Left-to-Right Mark
            c == 0x200F)   // Right-to-Left Mark
            continue;
        return true;
    }
    return false;
}

static void *OGSCreateFreshKickString(void *templateIl2CppStr) {
    char phraseBuf[OGS_MAX_NAME_BYTES];
    os_unfair_lock_lock(&gStateLock);
    memcpy(phraseBuf, gOGS.customKickPhrase, sizeof(phraseBuf));
    phraseBuf[OGS_MAX_NAME_BYTES - 1] = '\0';
    os_unfair_lock_unlock(&gStateLock);

    NSString *phrase = [NSString stringWithUTF8String:phraseBuf];
    if (!phrase.length) phrase = @" تم طرده من الغرفة ";
    if (phrase.length > 90) phrase = [phrase substringToIndex:90];

    void *managed = OGSManagedStringFromNSString(phrase);
    if (!managed) return NULL;

    bool origIsPreFixed = false;
    NSString *origText = OGSReadIl2CppString(templateIl2CppStr);
    if (origText) {
        for (NSUInteger i = 0; i < origText.length; i++) {
            unichar c = [origText characterAtIndex:i];
            if (c >= 0xFE70 && c <= 0xFEFF) { origIsPreFixed = true; break; }
        }
    }

    if (origIsPreFixed) {
        uintptr_t fixAddr = OGSResolveRVA(gOffsets.rvaArabicFix);
        if (fixAddr) {
            void *fixed = ((ArabicFixFn)fixAddr)(managed, NULL);
            if (fixed) return fixed;
        }
    }
    return managed;
}

static NSString *OGSNormalizeKey(NSString *value) {
    if (!value) return @"";
    return [[value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] lowercaseString];
}

// ============================================================
// MARK: - Snapshot Model & Peer Management
// ============================================================
typedef struct {
    int32_t actorID;
    bool    isHost;
    void    *playerObject; 
    char    name[OGS_MAX_NAME_BYTES];
    // PhotonPlayer.get_UserId (fps 3.4.0 RVA 0x13D693C) loads player+0x20.
    // May be empty when PublishUserId is disabled; never synthesize identity.
    char    userId[OGS_MAX_NAME_BYTES];
} OGSPeerSnapshot;

typedef struct {
    bool            inRoom;
    bool            isMaster;
    uintptr_t       roomAddress;
    uint32_t        count;
    OGSPeerSnapshot peers[OGS_MAX_PEERS];
} OGSRoomSnapshot;

static OGSRoomSnapshot gSnapshot;

static void OGSPublishSnapshotValue(const OGSRoomSnapshot *src) {
    if (!src) return;
    os_unfair_lock_lock(&gSnapshotLock);
    gSnapshot = *src;
    os_unfair_lock_unlock(&gSnapshotLock);
}

static OGSRoomSnapshot OGSCurrentSnapshot(void) {
    OGSRoomSnapshot out;
    os_unfair_lock_lock(&gSnapshotLock);
    out = gSnapshot;
    os_unfair_lock_unlock(&gSnapshotLock);
    return out;
}

struct OGSUserIdCacheEntry {
    uintptr_t player = 0;
    int32_t actor = 0;
    double lastProbe = 0.;
    char value[OGS_MAX_NAME_BYTES] = {};
};
static os_unfair_lock gOGSUserIdCacheLock = OS_UNFAIR_LOCK_INIT;
static OGSUserIdCacheEntry gOGSUserIdCache[OGS_MAX_PEERS];
static uint32_t gOGSUserIdCacheReplace = 0;
static volatile uint32_t gOGSNameStableIdsAvailable = 0;
static volatile uint32_t gOGSNameNotifications = 0;

static void OGSReadCachedPeerUserId(void *player, int32_t actor,
                                   char output[OGS_MAX_NAME_BYTES]) {
    if (!output) return;
    output[0] = '\0';
    if ((uintptr_t)player < 0x100000000ULL || actor <= 0) return;
    double time = CACurrentMediaTime();
    int slot = -1;
    os_unfair_lock_lock(&gOGSUserIdCacheLock);
    for (int i=0; i<OGS_MAX_PEERS; ++i)
        if (gOGSUserIdCache[i].player == (uintptr_t)player &&
            gOGSUserIdCache[i].actor == actor) { slot = i; break; }
    if (slot < 0) {
        slot = (int)(gOGSUserIdCacheReplace++ % OGS_MAX_PEERS);
        gOGSUserIdCache[slot] = {};
        gOGSUserIdCache[slot].player = (uintptr_t)player;
        gOGSUserIdCache[slot].actor = actor;
    }
    OGSUserIdCacheEntry &entry = gOGSUserIdCache[slot];
    if (entry.value[0]) {
        snprintf(output, OGS_MAX_NAME_BYTES, "%s", entry.value);
        os_unfair_lock_unlock(&gOGSUserIdCacheLock);
        return;
    }
    // One read per 3 seconds for IDs not yet published, rather than rereading
    // every peer's managed string on every (roughly 6 Hz) roster sample.
    bool due = entry.lastProbe <= 0. || time-entry.lastProbe >= 3.0;
    if (due) entry.lastProbe = time;
    os_unfair_lock_unlock(&gOGSUserIdCacheLock);
    if (!due) return;
    int32_t currentActor = 0;
    void *userObject = NULL;
    if (!OGSReadMemory((uintptr_t)player + 0x10,&currentActor,sizeof(currentActor)) ||
        currentActor != actor ||
        !OGSReadPointer((uintptr_t)player + 0x20,&userObject) || !userObject) return;
    NSString *uid = OGSReadIl2CppString(userObject);
    const char *utf8 = uid.UTF8String;
    if (!utf8 || !utf8[0] || strlen(utf8) >= OGS_MAX_NAME_BYTES) return;
    os_unfair_lock_lock(&gOGSUserIdCacheLock);
    // A new player may have replaced the cache slot while VM was read.
    if (gOGSUserIdCache[slot].player == (uintptr_t)player &&
        gOGSUserIdCache[slot].actor == actor) {
        snprintf(gOGSUserIdCache[slot].value, OGS_MAX_NAME_BYTES, "%s", utf8);
        snprintf(output, OGS_MAX_NAME_BYTES, "%s", utf8);
    }
    os_unfair_lock_unlock(&gOGSUserIdCacheLock);
}

static bool OGSReadPeer(void *peer, void *master, OGSPeerSnapshot *output) {
    if (!peer || (uintptr_t)peer < 0x100000000ULL || !output) return false;
    memset(output, 0, sizeof(*output));
    output->isHost = (peer == master);
    output->playerObject = peer;

    uintptr_t idAddress   = OGSResolveRVA(gOffsets.rvaPlayerGetID);
    uintptr_t nameAddress = OGSResolveRVA(gOffsets.rvaPlayerGetName);
    if (!idAddress || !nameAddress) return false;

    void *klassPtr = NULL;
    if (!OGSReadPointer((uintptr_t)peer, &klassPtr)) return false;

    output->actorID = ((PlayerGetIDFn)idAddress)(peer, NULL);
    void *nameObject = ((PlayerGetNameFn)nameAddress)(peer, NULL);
    NSString *name = OGSReadIl2CppString(nameObject);
    OGSReadCachedPeerUserId(peer, output->actorID, output->userId);

    if (!name.length) {
        snprintf(output->name, sizeof(output->name), "ID:%d", output->actorID);
        return true;
    }

    const char *utf8 = name.UTF8String;
    if (!utf8) return false;
    snprintf(output->name, sizeof(output->name), "%s", utf8);
    return true;
}

static uint32_t OGSReadPlayerArray(uintptr_t listRVA, void *output[OGS_MAX_PEERS]) {
    if (!output) return 0;
    memset(output, 0, sizeof(void *) * OGS_MAX_PEERS);

    uintptr_t inRoomAddress = OGSResolveRVA(gOffsets.rvaInRoom);
    uintptr_t listAddress   = OGSResolveRVA(listRVA);
    if (!inRoomAddress || !listAddress) return 0;

    if (!((Bool0Fn)inRoomAddress)(NULL)) return 0;

    void *array = ((Object0Fn)listAddress)(NULL);
    if (!array || (uintptr_t)array < 0x100000000ULL) return 0;

    uintptr_t arrayAddress = (uintptr_t)array;
    uintptr_t count = 0;
    if (!OGSReadMemory(arrayAddress + 0x18, &count, sizeof(count))) return 0;
    if (count == 0 || count > OGS_MAX_PEERS) return 0;

    uint32_t valid = 0;
    for (uint32_t i = 0; i < (uint32_t)count; i++) {
        void *peer = NULL;
        uintptr_t itemAddress = arrayAddress + 0x20 + ((uintptr_t)i * sizeof(void *));
        if (!OGSReadPointer(itemAddress, &peer)) continue;
        output[valid++] = peer;
    }
    return valid;
}

// ============================================================
// MARK: - Aimbot Engine Implementation
// ============================================================
static void OGSExecuteAimbot(void) {
    if (!__atomic_load_n(&gOGS.aimbotOn, __ATOMIC_ACQUIRE)) return;
    if (!__atomic_load_n(&gOGS.inRoom, __ATOMIC_ACQUIRE)) return;

    uintptr_t camMainAddr = OGSResolveRVA(gOffsets.rvaCameraGetMain);
    if (!camMainAddr) return;
    void *mainCamera = ((Camera_GetMain_Fn)camMainAddr)();
    if (!mainCamera || (uintptr_t)mainCamera < 0x100000000ULL) return;

    uintptr_t getTransAddr = OGSResolveRVA(gOffsets.rvaComponentGetTransform);
    uintptr_t getPosAddr   = OGSResolveRVA(gOffsets.rvaTransformGetPosition);
    uintptr_t lookAtAddr   = OGSResolveRVA(gOffsets.rvaTransformLookAtVec3);
    if (!getTransAddr || !getPosAddr || !lookAtAddr) return;

    Component_GetTransform_Fn getTransform = (Component_GetTransform_Fn)getTransAddr;
    Transform_GetPosition_Fn getPosition   = (Transform_GetPosition_Fn)getPosAddr;
    Transform_LookAt_Vec3_Fn lookAt        = (Transform_LookAt_Vec3_Fn)lookAtAddr;

    // TODO: استبدل دالة OGSGetLocalPlayerID مستقبلاً بدالة دقيقة لجلب الـ PlayerNetwork الخاص بك
    // حالياً Aimbot معلق حتى نستخرج الـ LocalPlayer Network Object بدقة في التحديث القادم
}

// ============================================================
// MARK: - Real Server Host Claim & Gate-Bypass Kick
// ============================================================
static void *OGSFindLocalPlayer(void) {
    uintptr_t getLocalAddr = OGSResolveRVA(gOffsets.rvaGetLocalPlayer);
    if (getLocalAddr) {
        void *p = ((Object0Fn)getLocalAddr)(NULL);
        if (p && (uintptr_t)p > 0x100000000ULL) return p;
    }

    void *allPeers[OGS_MAX_PEERS];
    uint32_t allCount = OGSReadPlayerArray(gOffsets.rvaAllPlayers, allPeers);
    if (allCount == 0) return NULL;

    void *otherPeers[OGS_MAX_PEERS];
    uint32_t otherCount = OGSReadPlayerArray(gOffsets.rvaGetPeers, otherPeers);
    if (otherCount == 0) return allPeers[0];

    uintptr_t idAddress = OGSResolveRVA(gOffsets.rvaPlayerGetID);
    PlayerGetIDFn getID = (PlayerGetIDFn)idAddress;

    for (uint32_t i = 0; i < allCount; i++) {
        void *cand = allPeers[i];
        int32_t candID = getID ? getID(cand, NULL) : 0;
        bool isOther = false;
        for (uint32_t j = 0; j < otherCount; j++) {
            if (otherPeers[j] == cand) { isOther = true; break; }
            if (candID > 0 && getID && getID(otherPeers[j], NULL) == candID) { isOther = true; break; }
        }
        if (!isOther) return cand;
    }
    return NULL;
}

static int32_t OGSGetLocalPlayerID(void **outPlayerObj) {
    void *myPlayer = OGSFindLocalPlayer();
    if (outPlayerObj) *outPlayerObj = myPlayer;
    if (!myPlayer) return 0;
    uintptr_t idAddr = OGSResolveRVA(gOffsets.rvaPlayerGetID);
    if (!idAddr) return 0;
    int32_t pid = ((PlayerGetIDFn)idAddr)(myPlayer, NULL);
    if (pid > 0) {
        __atomic_store_n(&gOGS.cachedLocalActorID, pid, __ATOMIC_RELEASE);
    }
    return pid;
}

static void *OGSGetNetworkingPeerSafe(void) {
    uintptr_t typeInfoSlot = OGSResolveRVA(RVA_PHOTON_NET_TYPEINFO);
    if (typeInfoSlot) {
        void *typeInfo = NULL;
        if (OGSReadPointer(typeInfoSlot, &typeInfo)) {
            void *staticFields = NULL;
            if (OGSReadPointer((uintptr_t)typeInfo + 0xB8, &staticFields)) {
                void *netPeer = NULL;
                if (OGSReadPointer((uintptr_t)staticFields + 0x10, &netPeer)) {
                    void *localPlayer = NULL;
                    void *currentRoom = NULL;
                    OGSReadPointer((uintptr_t)netPeer + 0x160, &localPlayer);
                    OGSReadPointer((uintptr_t)netPeer + 0x158, &currentRoom);
                    if (localPlayer || currentRoom) {
                        __atomic_store_n((uintptr_t *)&gOGS.capturedNetPeer, (uintptr_t)netPeer, __ATOMIC_RELEASE);
                        return netPeer;
                    }
                }
            }
        }
    }
    return nil;
}

// Defined below in the pre-sign bridge validation section.
static bool OGSIsExecutableGameAddress(uintptr_t addr);

static bool OGSClaimMasterReal(bool bypassCooldown) {
    uintptr_t inRoomAddr = OGSResolveRVA(gOffsets.rvaInRoom);
    if (!inRoomAddr || !((Bool0Fn)inRoomAddr)(NULL)) return false;

    double now = CFAbsoluteTimeGetCurrent();
    if (!bypassCooldown && (now - gOGS.lastMasterClaimTime) < 0.32) return false;
    if (bypassCooldown && (now - gOGS.lastMasterClaimTime) < 0.14) return false;

    void *myPlayer = NULL;
    int32_t myID = OGSGetLocalPlayerID(&myPlayer);
    if (!myPlayer || myID <= 0) return false;

    gOGS.lastMasterClaimTime = now;
    os_unfair_lock_lock(&gStateLock);
    gOGS.lastThreatTime = now;
    os_unfair_lock_unlock(&gStateLock);

    void *netPeer = OGSGetNetworkingPeerSafe();
    // rvaNetPeerSetMMasterId is not a verified callable function entry.
    // Do not call an instruction inside another function or rewrite Photon
    // MasterClient fields locally; request authorization through game APIs.

    bool sent = false;
    uintptr_t slotAddr = OGSResolveRVA(gOffsets.tblSetMaster);
    void *fnPtr = NULL;
    if (slotAddr && OGSReadPointer(slotAddr, &fnPtr) && fnPtr &&
        OGSIsExecutableGameAddress((uintptr_t)fnPtr)) {
        sent = ((PeerAction1Fn)fnPtr)(myPlayer, NULL);
    }

    if (netPeer) {
        void *currentRoom = NULL;
        if (OGSReadPointer((uintptr_t)netPeer + 0x158, &currentRoom) && currentRoom) {
            uintptr_t setPropMasterAddr = OGSResolveRVA(gOffsets.rvaNetPeerSetMasterProp);
            if (setPropMasterAddr && OGSIsExecutableGameAddress(setPropMasterAddr)) {
                ((SetMasterIdFn)setPropMasterAddr)(netPeer, myID, NULL);
                sent = true;
            }
        }
    }

    return sent;
}

// Stage 7: explicit, single-shot recovery experiment (OFF until user taps).
// Call only from the already-active Photon event-processing context,
// never the UIKit timer. Request the game API to ask Photon to restore the
// local actor; do not edit MasterClient fields or send duplicate requests.
static volatile uint32_t gOGSManualRecoveryPending = 0;
static volatile uint32_t gOGSManualRecoveryAttempts = 0;
static volatile uint32_t gOGSManualRecoveryAccepted = 0;
static volatile uint32_t gOGSManualRecoveryFailed = 0;
static volatile uint32_t gOGSRecoveryScopeRejected = 0; // local context mismatch, not server denial
static volatile uint32_t gOGSManualRecoverySkipped = 0;
// Stage 18: preserve a room-bound manual intent behind the shared limiter.
static uintptr_t gOGSManualRecoveryRoom = 0;        // gStateLock
static int32_t gOGSManualRecoveryActor = 0;         // gStateLock
static double gOGSManualRecoveryQueuedAt = 0.;     // gStateLock
static bool gOGSManualRecoveryDeferredCounted = false; // gStateLock
static volatile uint32_t gOGSManualRecoveryDeferred = 0;
static volatile uint32_t gOGSManualRecoveryExpired = 0;
static volatile uint32_t gOGSImmediateLocalMaster = 0;
static volatile uint32_t gOGSImmediateOtherMaster = 0;
static volatile uint32_t gOGSImmediateMasterReadFail = 0;
// Stage 11: defensive accounting only. A locally filtered event is not
// proof that Photon server-side disconnects or hostile clients were stopped.
// User-initiated, one-shot peer management request, scoped to current room.
static volatile uint32_t gOGSManualKickPending = 0;
static int32_t gOGSManualKickActor = 0; // gStateLock
static uintptr_t gOGSManualKickRoom = 0; // gStateLock
static double gOGSManualKickQueuedAt = 0.; // gStateLock
static volatile uint32_t gOGSManualKickSubmitted = 0;
static volatile uint32_t gOGSManualKickPreflightDenied = 0;
static volatile uint32_t gOGSManualKickRejected = 0;
static volatile uint32_t gOGSManualKickExpired = 0;
static volatile uint32_t gOGSFilteredEvent203 = 0;
static volatile uint32_t gOGSEvent203NearRecovery = 0;
static volatile uint32_t gOGSLastEvent203ProximityMs = 0;
static double gOGSLastRecoveryAttemptAt = 0.0; // guarded by gStateLock
static volatile uint32_t gOGSBanEvaluations = 0;
static volatile uint32_t gOGSBanMatches = 0;
static volatile uint32_t gOGSBanKickLocalAccepted = 0;
// Room-scoped automatic recovery; disabled until the room owner opts in.
static volatile uint32_t gOGSAutoEnabled = 0;
static uintptr_t gOGSAutoRoom = 0;             // gStateLock
static int32_t gOGSAutoOwner = 0;               // gStateLock
static double gOGSAutoLastRequestAt = 0.;      // gStateLock
static volatile uint32_t gOGSAutoAttempts = 0;
static volatile uint32_t gOGSAutoAccepted = 0;
static volatile uint32_t gOGSAutoFailed = 0;
static volatile uint32_t gOGSAutoCooldown = 0;
static volatile uint32_t gOGSAutoGuarded = 0;
static volatile uint32_t gOGSAutoDisarmed = 0;
static volatile uint32_t gOGSAutoRejoinApprovals = 0;
// Stage 14: Photon-event-driven fast recovery, bounded by a shared
// token bucket. Never patch local master fields or run engine APIs on UIKit.
// Manual and automatic recovery share one quota in the same room.
static volatile uint32_t gOGSAutoPendingLoss = 0;
// OGS27: a cached MasterClient callback can run outside OnEvent.
// Wake the already-bounded recovery dispatcher on the NEXT Photon Update,
// not from the callback or a UIKit timer. Coalesce repeated notifications.
static volatile uint32_t gOGSHostSwitchWakePending = 0;
static volatile uint64_t gOGSHostSwitchWakeSignals = 0;
static volatile uint64_t gOGSHostSwitchFastProbes = 0;
static volatile uint64_t gOGSHostSwitchManualFastProbes = 0;
static volatile uint32_t gOGSAutoDeferredQueued = 0;
static volatile uint32_t gOGSAutoDeferredExecuted = 0;
static volatile uint32_t gOGSAutoDeferredCancelled = 0;
static volatile uint32_t gOGSAutoRateLimitedWindows = 0;
static volatile uint32_t gOGSAutoRetriesWhileLost = 0;
static uint32_t gOGSAutoWindowAttempts = 0;      // gStateLock
static uintptr_t gOGSAutoWindowRoom = 0;          // gStateLock
static int32_t gOGSAutoWindowActor = 0;            // gStateLock
static double gOGSAutoWindowStartedAt = 0.;       // gStateLock
static bool gOGSAutoWindowPauseCounted = false;   // gStateLock
static bool gOGSAutoAttemptedPending = false;     // gStateLock
static bool gOGSAutoSawOwnedMaster = false;        // gStateLock
static const uint32_t kOGSAutoWindowAttemptLimit = 6;
static const double kOGSAutoWindowSeconds = 60.0;
static const double kOGSAutoCooldownSeconds = 0.65; // first counter after a confirmed loss can be immediate
static const double kOGSRecoveryTokenCapacity = 3.0;
static const double kOGSRecoveryTokenRefillSeconds = 10.0;
static double gOGSRecoveryTokens = 3.0;          // gStateLock
static double gOGSRecoveryTokenRefillAt = 0.0;  // gStateLock

// Stage 20: bounded, read-only, room-scoped local MasterClient chronology.
// The timeline records OBSERVED local state changes, not server approvals.
#define OGS_MASTER_TIMELINE_CAPACITY 32
typedef struct {
    double observedAt;
    int32_t localActor;
    int32_t fromActor;
    int32_t toActor;
    uint32_t eventCode;      // 0 for PhotonHandler.Update
    uint8_t viaUpdate;
    double locallyHeldMs;    // approximate observation gap, not server duration
} OGSHostTimelineEntry;
static OGSHostTimelineEntry gOGSHostTimeline[OGS_MASTER_TIMELINE_CAPACITY];
static uint64_t gOGSHostTimelineWrites = 0;  // gStateLock
static uintptr_t gOGSHostObservedRoom = 0;   // gStateLock
static int32_t gOGSHostObservedActor = 0;    // gStateLock
static int32_t gOGSHostObservedMaster = 0;   // gStateLock
static double gOGSHostLocalObservedSince = 0.; // gStateLock
static volatile uint32_t gOGSHostLossEvent208 = 0;
static volatile uint32_t gOGSHostLossEvent253 = 0;
static volatile uint32_t gOGSHostLossUpdate = 0;

// Verified room + local actor + master are read using Mach VM only.
static bool OGSReadAutoRoom(uintptr_t *roomOut, int32_t *localOut, int32_t *masterOut) {
    void *peer = OGSGetNetworkingPeerSafe();
    uintptr_t room = 0, localPtr = 0;
    int32_t localID = 0, masterID = 0;
    if (!peer ||
        !OGSReadMemory((uintptr_t)peer + 0x158, &room, sizeof(room)) ||
        !OGSReadMemory((uintptr_t)peer + 0x160, &localPtr, sizeof(localPtr)) ||
        room < 0x100000000ULL || localPtr < 0x100000000ULL ||
        !OGSReadMemory(localPtr + 0x10, &localID, sizeof(localID)) ||
        !OGSReadMemory(room + 0x48, &masterID, sizeof(masterID)) ||
        localID < 1 || localID >= 1000000 ||
        masterID < 1 || masterID >= 1000000) return false;
    if (roomOut) *roomOut = room;
    if (localOut) *localOut = localID;
    if (masterOut) *masterOut = masterID;
    return true;
}

// OGS32 verified directly in fps 3.4.0 ARM64 RoomInfo getters:
// get_MaxPlayers (RVA 0x013FD768) reads BYTE room+0x20;
// get_PlayerCount (RVA 0x013FD748) reads INT32 room+0x50.
// Neither visibility nor IsOpen is relevant to this test. The room MUST
// have exactly two slots, both occupied, and retain the same local actor.
#include "OGS56RoundTimer.inc"
#include "OGS57ClockSampling.inc"
#include "OGS59QuickClock.inc"

static bool OGSReadTwoPlayerLabRoom(uintptr_t *roomOut, int32_t *actorOut,
                                     int32_t *masterOut, uint8_t *maxOut,
                                     int32_t *countOut) {
    uintptr_t room = 0;
    int32_t localActor = 0, masterActor = 0, playerCount = 0;
    uint8_t maxPlayers = 0;
    bool ok = OGSReadAutoRoom(&room, &localActor, &masterActor) &&
        OGSReadMemory(room + 0x20u, &maxPlayers, sizeof(maxPlayers)) &&
        OGSReadMemory(room + 0x50u, &playerCount, sizeof(playerCount)) &&
        maxPlayers > 0 && maxPlayers <= 32 &&
        playerCount >= 0 && playerCount <= maxPlayers;
    if (!ok) return false;
    if (roomOut) *roomOut = room;
    if (actorOut) *actorOut = localActor;
    if (masterOut) *masterOut = masterActor;
    if (maxOut) *maxOut = maxPlayers;
    if (countOut) *countOut = playerCount;
    return true;
}

// Never modify or synthesize a Photon event. Capture only cross-callback
// observations under one lock, resetting baseline whenever room/actor changes.
static void OGSRecordHostLocalObservation(uintptr_t room, int32_t actor,
                                          int32_t master, uint32_t code,
                                          bool viaUpdate) {
    if (!room || actor <= 0 || master <= 0) return;
    double observedAt = CFAbsoluteTimeGetCurrent();
    os_unfair_lock_lock(&gStateLock);
    if (gOGSHostObservedRoom != room || gOGSHostObservedActor != actor ||
        gOGSHostObservedMaster <= 0) {
        gOGSHostObservedRoom = room;
        gOGSHostObservedActor = actor;
        gOGSHostObservedMaster = master;
        gOGSHostLocalObservedSince = master == actor ? observedAt : 0.;
    } else if (gOGSHostObservedMaster != master) {
        OGSHostTimelineEntry *entry =
            &gOGSHostTimeline[gOGSHostTimelineWrites % OGS_MASTER_TIMELINE_CAPACITY];
        entry->observedAt = observedAt;
        entry->localActor = actor;
        entry->fromActor = gOGSHostObservedMaster;
        entry->toActor = master;
        entry->eventCode = code;
        entry->viaUpdate = viaUpdate ? 1u : 0u;
        entry->locallyHeldMs =
            (gOGSHostObservedMaster == actor && gOGSHostLocalObservedSince > 0.) ?
            fmax(0., (observedAt - gOGSHostLocalObservedSince) * 1000.) : 0.;
        ++gOGSHostTimelineWrites;
        if (entry->fromActor == actor && master != actor) {
            if (viaUpdate)
                __atomic_fetch_add(&gOGSHostLossUpdate, 1u, __ATOMIC_RELAXED);
            else if (code == 208)
                __atomic_fetch_add(&gOGSHostLossEvent208, 1u, __ATOMIC_RELAXED);
            else if (code == 253)
                __atomic_fetch_add(&gOGSHostLossEvent253, 1u, __ATOMIC_RELAXED);
        }
        gOGSHostObservedMaster = master;
        gOGSHostLocalObservedSince = master == actor ? observedAt : 0.;
    }
    os_unfair_lock_unlock(&gStateLock);
}

static void OGSDisarmAutoRoom(void) {
    os_unfair_lock_lock(&gStateLock);
    if (__atomic_exchange_n(&gOGSAutoEnabled, 0u, __ATOMIC_ACQ_REL))
        __atomic_fetch_add(&gOGSAutoDisarmed, 1u, __ATOMIC_RELAXED);
    gOGSAutoRoom = 0;
    gOGSAutoOwner = 0;
    // Do not reset cooldown/rate budget here: disabling and immediately
    // re-enabling within the same room must not bypass the rate limiter.
    if (__atomic_exchange_n(&gOGSAutoPendingLoss, 0u, __ATOMIC_ACQ_REL))
        __atomic_fetch_add(&gOGSAutoDeferredCancelled, 1u, __ATOMIC_RELAXED);
    gOGSAutoAttemptedPending = false;
    gOGSAutoSawOwnedMaster = false;
    __atomic_store_n(&gOGSHostSwitchWakePending, 0u, __ATOMIC_RELEASE);
    os_unfair_lock_unlock(&gStateLock);
}

// Invoked after the player explicitly enables recovery for the current room.
// Re-arming the same room preserves its rate limit and last request time.
static void OGSArmAutoRoomBounded(uintptr_t room, int32_t actor, int32_t master) {
    if (!room || actor <= 0 || master <= 0) return;
    os_unfair_lock_lock(&gStateLock);
    if (gOGSAutoWindowRoom != room || gOGSAutoWindowActor != actor) {
        gOGSAutoWindowRoom = room;
        gOGSAutoWindowActor = actor;
        gOGSAutoWindowAttempts = 0;
        gOGSAutoWindowStartedAt = 0.;
        gOGSAutoWindowPauseCounted = false;
        gOGSAutoLastRequestAt = 0.;
        gOGSRecoveryTokens = kOGSRecoveryTokenCapacity;
        gOGSRecoveryTokenRefillAt = 0.;
    }
    gOGSAutoRoom = room;
    gOGSAutoOwner = actor;
    __atomic_store_n(&gOGSHostSwitchWakePending, 1u, __ATOMIC_RELEASE);
    gOGSAutoAttemptedPending = false;
    gOGSAutoSawOwnedMaster = (master == actor);
    __atomic_store_n(&gOGSAutoPendingLoss, master != actor ? 1u : 0u,
                     __ATOMIC_RELEASE);
    __atomic_store_n(&gOGSAutoEnabled, 1u, __ATOMIC_RELEASE);
    os_unfair_lock_unlock(&gStateLock);
}


/*
 * Atomic reservation for BOTH manual and automatic SetMasterClient requests.
 * Requires gStateLock. No Photon/IL2CPP methods are invoked here.
 * - maximum 3 immediately available requests, 650ms apart;
 * - one token refills every 10 seconds, up to 3;
 * - strict ceiling of 6 submissions in each 60-second window.
 * This constrains client traffic; the server may still reject any request.
 */
static bool OGSReserveMasterRequestLocked(uintptr_t room, int32_t actor, double now) {
    if (!room || actor <= 0) return false;
    if (gOGSAutoWindowRoom != room || gOGSAutoWindowActor != actor) {
        gOGSAutoWindowRoom = room;
        gOGSAutoWindowActor = actor;
        gOGSAutoWindowAttempts = 0;
        gOGSAutoWindowStartedAt = 0.;
        gOGSAutoWindowPauseCounted = false;
        gOGSAutoLastRequestAt = 0.;
        gOGSRecoveryTokens = kOGSRecoveryTokenCapacity;
        gOGSRecoveryTokenRefillAt = now;
    }
    if (gOGSRecoveryTokenRefillAt <= 0.) gOGSRecoveryTokenRefillAt = now;
    if (now > gOGSRecoveryTokenRefillAt) {
        gOGSRecoveryTokens = fmin(kOGSRecoveryTokenCapacity,
            gOGSRecoveryTokens + (now - gOGSRecoveryTokenRefillAt) /
                                 kOGSRecoveryTokenRefillSeconds);
        gOGSRecoveryTokenRefillAt = now;
    }
    if (gOGSAutoWindowStartedAt <= 0. ||
        now - gOGSAutoWindowStartedAt >= kOGSAutoWindowSeconds) {
        gOGSAutoWindowStartedAt = now;
        gOGSAutoWindowAttempts = 0;
        gOGSAutoWindowPauseCounted = false;
    }
    if (gOGSAutoLastRequestAt > 0. &&
        now - gOGSAutoLastRequestAt < kOGSAutoCooldownSeconds)
        return false;
    if (gOGSAutoWindowAttempts >= kOGSAutoWindowAttemptLimit) {
        if (!gOGSAutoWindowPauseCounted) {
            gOGSAutoWindowPauseCounted = true;
            __atomic_fetch_add(&gOGSAutoRateLimitedWindows, 1u, __ATOMIC_RELAXED);
        }
        return false;
    }
    if (gOGSRecoveryTokens < 1.0) return false;
    --gOGSRecoveryTokens;
    ++gOGSAutoWindowAttempts;
    gOGSAutoLastRequestAt = now;
    return true;
}

// Verified for fps 3.4.0 (IL2CPP metadata Room.set_IsOpen / Room.set_IsVisible).
// Both are PUN Room property setters; invoke only on the game's Photon callback,
// never from the UIKit timer. Slot pointers have been checked against ARM64.
static const uintptr_t kOGSRoomSetOpenSlot = 0x02391758;
static const uintptr_t kOGSRoomSetVisibleSlot = 0x02391768;
// Room.set_MaxPlayers MD31704 / MI29298, ARM64 RVA 0x013F1AF0.
// The native implementation clamps the input at 255, sends a Photon room
// property update, then stores the local one-byte room capacity at +0x20.
// OGS39: RoomInfo.playerCount (+0x50) is NOT Room.get_PlayerCount.
// The verified Room getter (MD31705 / MI29299) reads the actual PUN roster.
// Capacity setters still update local state optimistically before the server
// acknowledges anything; do not report a successful remote resize from it.
static const uintptr_t kOGSRoomSetMaxPlayersSlot = 0x02391790;
static const uintptr_t kOGSRoomSetMaxPlayersEntry = 0x013F1AF0;
static const uintptr_t kOGSRoomGetPlayerCountSlot = 0x02391798;
static const uintptr_t kOGSRoomGetPlayerCountEntry = 0x013ED320;
static volatile uintptr_t gOGSRoomRosterObservedRoom = 0;
static volatile int32_t gOGSRoomRosterObservedCount = 0;
static volatile uint32_t gOGSRoomRosterGetterVerified = 0;
static volatile uint32_t gOGSRoomRosterGetterFailures = 0;
static double gOGSRoomRosterLastPollAt = 0.; // Photon callback only
static volatile uint32_t gOGSRoomCapacityPending = 0;
static uintptr_t gOGSRoomCapacityBoundRoom = 0; // gStateLock
static int32_t gOGSRoomCapacityBoundActor = 0; // gStateLock
static uint8_t gOGSRoomCapacityTarget = 0; // gStateLock
static uint8_t gOGSRoomCapacityExpectedBefore = 0; // gStateLock
static double gOGSRoomCapacityLastQueuedAt = 0.; // gStateLock
static volatile uint32_t gOGSRoomCapacityQueued = 0;
static volatile uint32_t gOGSRoomCapacityAttempted = 0;
static volatile uint32_t gOGSRoomCapacityLocalApplied = 0;
static volatile uint32_t gOGSRoomCapacityRejected = 0;
static volatile uint32_t gOGSRoomCapacityFailed = 0;
static volatile uint32_t gOGSRoomCapacityBelowOccupancy = 0;
static volatile uint32_t gOGSRoomCapacityLastBefore = 0;
static volatile uint32_t gOGSRoomCapacityLastAfter = 0;
static volatile uint32_t gOGSRoomCapacityLastTarget = 0;
static volatile uint32_t gOGSRoomCapacityLastOccupancy = 0;
// Unattributed signals within 8s of a request, NEVER called a server ACK.
// Concurrent room operations can generate the very same OpCode 252/Event253.
static uintptr_t gOGSRoomCapacitySignalRoom = 0; // gStateLock
static double gOGSRoomCapacitySignalTime = 0.;  // gStateLock
static volatile uint32_t gOGSRoomCapacityNearby252Ok = 0;
static volatile uint32_t gOGSRoomCapacityNearby252Error = 0;
static volatile int32_t gOGSRoomCapacityNearby252LastCode = INT32_MAX;
static volatile uint32_t gOGSRoomCapacityNearby253 = 0;
static volatile uint32_t gOGSRoomCapacityAfter253 = 0;
// 0=no action, 1=hidden & joinable, 2=hidden & closed, 3=public & joinable.
static volatile uint32_t gOGSPrivacyPending = 0;
static uintptr_t gOGSPrivacyRequestedRoom = 0; // gStateLock
static int32_t gOGSPrivacyRequestedActor = 0; // gStateLock
static volatile uint32_t gOGSPrivacyApplied = 0;
static volatile uint32_t gOGSPrivacyRejected = 0;
// Stage26: explicit, room/actor-bound entry guard. Only enforces the user's
// existing "closed and hidden" room setting. Never writes MasterClient.
static volatile uint32_t gOGSClosedGuardEnabled = 0;
static uintptr_t gOGSClosedGuardRoom = 0; // gStateLock
static int32_t gOGSClosedGuardActor = 0;   // gStateLock
static double gOGSClosedGuardLastScan = 0.;  // gStateLock
static double gOGSClosedGuardLastRequest = 0.; // gStateLock
static double gOGSClosedGuardWindowStart = 0.; // gStateLock
static uint32_t gOGSClosedGuardWindowRequests = 0; // gStateLock
static const double kOGSClosedGuardScanSeconds = 1.0;
static const double kOGSClosedGuardRetrySeconds = 5.0;
static const uint32_t kOGSClosedGuardWindowLimit = 6;
static volatile uint32_t gOGSClosedGuardQueued = 0;
static volatile uint32_t gOGSClosedGuardClosedObserved = 0;
static volatile uint32_t gOGSClosedGuardNoAuthority = 0;
static volatile uint32_t gOGSClosedGuardRateLimited = 0;
static volatile uint32_t gOGSClosedGuardDisarmed = 0;
// Independent Unity/PUN frame callback handles queued actions even when
// a private room has no incoming Photon OnEvent callbacks.
static volatile uint64_t gOGSPhotonHandlerUpdateCalls = 0;
// Recovery fallback is throttled separately from the unchanged Photon request quota.
static double gOGSRecoveryLastUpdateProbeAt = 0.; // gStateLock
static volatile uint32_t gOGSRecoveryUpdateProbes = 0;
static volatile uint32_t gOGSRecoveryEventProbes = 0;
static const uintptr_t kOGSPhotonHandlerUpdateSlot = 0x023905F0;
// Stage23 isolated repair: cached Unity Update MethodInfo only.
// Status: 0 pending, 1 already hooked, 2 repaired, 3 cache unavailable,
// 4 identity mismatch, 5 unsafe memory, 6 original pointer mismatch.
static volatile uint32_t gOGSCachedUpdateStatus = 0;
static volatile uint32_t gOGSCachedUpdateAttempts = 0;
static volatile uint32_t gOGSCachedUpdateEntryMatched = 0;
static volatile uintptr_t gOGSCachedUpdateObservedEntry = 0;
// Verified MD31284 / MI28551: NetworkingPeer.OnOperationResponse(OperationResponse).
// 0x02358400 + MI*8 = 0x02390038 in fps 3.4.0 ARM64 metadata table.
static const uintptr_t kOGSOnOperationResponseSlot = 0x02390038;
static const uintptr_t kOGSOnOperationResponseEntry = 0x013B0F3C;
static volatile uint32_t gOGSResponseHookStatus = 0; // 0 pending, 1 installed, 2 slot mismatch, 3 unavailable
static volatile uint64_t gOGSResponseEntryCalls = 0;
static volatile uint64_t gOGSResponseExitCalls = 0;
static volatile uint64_t gOGSSetProps252Replies = 0;
static volatile uint64_t gOGSSetProps252ZeroReturn = 0;
static volatile uint64_t gOGSSetProps252NonzeroReturn = 0;
static volatile uint32_t gOGSSetProps252ParseErrors = 0;
static volatile int32_t gOGSSetProps252LastReturnCode = 2147483647;
static volatile uint32_t gOGSOnEventInstallFailures = 0;
static volatile uint32_t gOGSPhotonUpdateInstallFailures = 0;
static volatile uint64_t gOGSPhotonHandlerUpdateExitCalls = 0;
// Verified against fps 3.4.0 IL2CPP metadata: PhotonHandler.Update method
// index 28734 maps to the ARM64 entry at RVA 0x013C8400 via this slot.

static bool OGSReadRoomPrivacy(uintptr_t room, bool *isOpen, bool *isVisible) {
    uint8_t o = 0, v = 0;
    if (room < 0x100000000ULL ||
        !OGSReadMemory(room + 0x38, &o, sizeof(o)) ||
        !OGSReadMemory(room + 0x39, &v, sizeof(v)) ||
        o > 1 || v > 1) return false;
    if (isOpen) *isOpen = (o != 0);
    if (isVisible) *isVisible = (v != 0);
    return true;
}

typedef void (*OGSRoomBoolSetterFn)(void *room, bool value, void *methodInfo);

// Process a user-requested room privacy mode from a Photon callback. A room
// and local-master check prevents applying a stale request after rejoin/transfer.
// Property setter updates locally and queues Photon room properties; server
// acceptance is not assumed by this local action.
static void OGSProcessRoomPrivacyOnEvent(void) {
    uintptr_t wantedRoom = 0;
    int32_t wantedActor = 0;
    os_unfair_lock_lock(&gStateLock);
    uint32_t mode = __atomic_exchange_n(&gOGSPrivacyPending, 0u, __ATOMIC_ACQ_REL);
    wantedRoom = gOGSPrivacyRequestedRoom;
    wantedActor = gOGSPrivacyRequestedActor;
    os_unfair_lock_unlock(&gStateLock);
    if (mode < 1 || mode > 5) return;
    const bool entryOnly = mode == 4u || mode == 5u;

    uintptr_t room = 0;
    int32_t localActor = 0, masterActor = 0;
    bool isOpen = true, isVisible = true;
    uintptr_t openSlot = OGSResolveRVA(kOGSRoomSetOpenSlot);
    uintptr_t visibleSlot = OGSResolveRVA(kOGSRoomSetVisibleSlot);
    void *openSetter = NULL, *visibleSetter = NULL;
    if (!OGSReadAutoRoom(&room, &localActor, &masterActor) ||
        room != wantedRoom || localActor != wantedActor ||
        localActor != masterActor ||
        !OGSReadRoomPrivacy(room, &isOpen, &isVisible) ||
        !openSlot ||
        !OGSReadPointer(openSlot, &openSetter) ||
        !OGSIsExecutableGameAddress((uintptr_t)openSetter) ||
        (!entryOnly && (!visibleSlot ||
          !OGSReadPointer(visibleSlot, &visibleSetter) ||
          !OGSIsExecutableGameAddress((uintptr_t)visibleSetter)))) {
        __atomic_fetch_add(&gOGSPrivacyRejected, 1u, __ATOMIC_RELAXED);
        return;
    }

    if (entryOnly) {
        // OGS58: one-shot change to IsOpen, NEVER touch IsVisible.
        // Do not arm the old closed+hidden poller; no recurring requests.
        const bool requestedOpen = mode == 5u;
        if (isOpen != requestedOpen)
            ((OGSRoomBoolSetterFn)openSetter)((void *)room, requestedOpen, NULL);
        __atomic_fetch_add(&gOGSPrivacyApplied, 1u, __ATOMIC_RELAXED);
        return;
    }

    bool targetOpen = mode != 2;
    bool targetVisible = mode == 3;
    // Hide first when closing. Open first when publishing. Both changes
    // use the verified PUN Room property API, never direct memory writes.
    if (!targetVisible && isVisible)
        ((OGSRoomBoolSetterFn)visibleSetter)((void *)room, false, NULL);
    if (isOpen != targetOpen)
        ((OGSRoomBoolSetterFn)openSetter)((void *)room, targetOpen, NULL);
    if (targetVisible && !isVisible)
        ((OGSRoomBoolSetterFn)visibleSetter)((void *)room, true, NULL);
    __atomic_fetch_add(&gOGSPrivacyApplied, 1u, __ATOMIC_RELAXED);
}

// Poll at most once per second from PhotonHandler.Update only.
// A fresh snapshot must match the explicitly guarded room AND actor.
// Never submit room settings while another player is MasterClient.
// "Closed" is observed locally; an independent join test is needed for
// server-side confirmation.
static void OGSProcessClosedGuardOnPhotonCallback(void) {
    if (!__atomic_load_n(&gOGSClosedGuardEnabled, __ATOMIC_ACQUIRE)) return;
    double now = CFAbsoluteTimeGetCurrent();
    uintptr_t wantedRoom = 0;
    int32_t wantedActor = 0;
    os_unfair_lock_lock(&gStateLock);
    if (!__atomic_load_n(&gOGSClosedGuardEnabled, __ATOMIC_ACQUIRE) ||
        (gOGSClosedGuardLastScan > 0. &&
         now - gOGSClosedGuardLastScan < kOGSClosedGuardScanSeconds)) {
        os_unfair_lock_unlock(&gStateLock);
        return;
    }
    gOGSClosedGuardLastScan = now;
    wantedRoom = gOGSClosedGuardRoom;
    wantedActor = gOGSClosedGuardActor;
    os_unfair_lock_unlock(&gStateLock);

    uintptr_t liveRoom = 0;
    int32_t liveActor = 0, liveMaster = 0;
    if (!OGSReadAutoRoom(&liveRoom, &liveActor, &liveMaster)) return;
    if (liveRoom != wantedRoom || liveActor != wantedActor) {
        os_unfair_lock_lock(&gStateLock);
        if (gOGSClosedGuardRoom == wantedRoom &&
            gOGSClosedGuardActor == wantedActor &&
            __atomic_exchange_n(&gOGSClosedGuardEnabled, 0u,
                                __ATOMIC_ACQ_REL))
            __atomic_fetch_add(&gOGSClosedGuardDisarmed, 1u,
                               __ATOMIC_RELAXED);
        os_unfair_lock_unlock(&gStateLock);
        return;
    }
    if (liveMaster != liveActor) {
        __atomic_fetch_add(&gOGSClosedGuardNoAuthority, 1u,
                           __ATOMIC_RELAXED);
        return;
    }
    bool open = true, visible = true;
    if (!OGSReadRoomPrivacy(liveRoom, &open, &visible)) return;
    if (!open && !visible) {
        __atomic_fetch_add(&gOGSClosedGuardClosedObserved, 1u,
                           __ATOMIC_RELAXED);
        return;
    }
    // A queued explicit user privacy action always takes precedence.
    if (__atomic_load_n(&gOGSPrivacyPending, __ATOMIC_ACQUIRE)) return;

    os_unfair_lock_lock(&gStateLock);
    if (__atomic_load_n(&gOGSClosedGuardEnabled, __ATOMIC_ACQUIRE) &&
        gOGSClosedGuardRoom == liveRoom &&
        gOGSClosedGuardActor == liveActor &&
        !__atomic_load_n(&gOGSPrivacyPending, __ATOMIC_ACQUIRE)) {
        if (gOGSClosedGuardWindowStart <= 0. ||
            now - gOGSClosedGuardWindowStart >= 60.0) {
            gOGSClosedGuardWindowStart = now;
            gOGSClosedGuardWindowRequests = 0;
        }
        if (gOGSClosedGuardWindowRequests >= kOGSClosedGuardWindowLimit) {
            __atomic_fetch_add(&gOGSClosedGuardRateLimited, 1u,
                               __ATOMIC_RELAXED);
        } else if (gOGSClosedGuardLastRequest <= 0. ||
                   now - gOGSClosedGuardLastRequest >= kOGSClosedGuardRetrySeconds) {
            gOGSPrivacyRequestedRoom = liveRoom;
            gOGSPrivacyRequestedActor = liveActor;
            __atomic_store_n(&gOGSPrivacyPending, 2u, __ATOMIC_RELEASE);
            gOGSClosedGuardLastRequest = now;
            ++gOGSClosedGuardWindowRequests;
            __atomic_fetch_add(&gOGSClosedGuardQueued, 1u, __ATOMIC_RELAXED);
        }
    }
    os_unfair_lock_unlock(&gStateLock);
}

static bool OGSRequestLocalMasterOnceOnEvent(uintptr_t expectedRoom, int32_t expectedActor) {
    void *netPeer = OGSGetNetworkingPeerSafe();
    if (!netPeer) return false;
    uintptr_t room = 0, localPlayer = 0;
    int32_t localActor = 0, roomMaster = 0;
    if (!OGSReadMemory((uintptr_t)netPeer + 0x158, &room, sizeof(room)) ||
        !OGSReadMemory((uintptr_t)netPeer + 0x160, &localPlayer, sizeof(localPlayer)) ||
        room < 0x100000000ULL || localPlayer < 0x100000000ULL ||
        !OGSReadMemory(localPlayer + 0x10, &localActor, sizeof(localActor)) ||
        !OGSReadMemory(room + 0x48, &roomMaster, sizeof(roomMaster)) ||
        localActor <= 0 || localActor >= 1000000 ||
        roomMaster <= 0 || roomMaster >= 1000000 ||
        localActor == roomMaster) return false;
    // A reservation in room A must not be submitted from room B after a rejoin.
    if (room != expectedRoom || localActor != expectedActor) {
        __atomic_fetch_add(&gOGSRecoveryScopeRejected, 1u, __ATOMIC_RELAXED);
        return false;
    }

    uintptr_t slot = OGSResolveRVA(gOffsets.tblSetMaster);
    void *candidate = NULL;
    if (!slot || !OGSReadPointer(slot, &candidate) || !candidate ||
        !OGSIsExecutableGameAddress((uintptr_t)candidate)) return false;
    // Capture the moment before submission so a rapid incoming 203 cannot
    // outrun the telemetry. Timestamp means attempted, not accepted/authorized.
    os_unfair_lock_lock(&gStateLock);
    gOGSLastRecoveryAttemptAt = CFAbsoluteTimeGetCurrent();
    os_unfair_lock_unlock(&gStateLock);
    // A true return means the local API accepted the request for submission.
    // Local room reads may be optimistic; server confirmation needs other evidence.
    bool submitted = ((PeerAction1Fn)candidate)((void *)localPlayer, NULL);
    // Read-only telemetry: PUN Classic may optimistically change the local
    // MasterClient prior to any server acknowledgement.
    int32_t immediate = 0;
    if (OGSReadMemory(room + 0x48, &immediate, sizeof(immediate))) {
        if (immediate == localActor)
            __atomic_fetch_add(&gOGSImmediateLocalMaster, 1u, __ATOMIC_RELAXED);
        else
            __atomic_fetch_add(&gOGSImmediateOtherMaster, 1u, __ATOMIC_RELAXED);
    } else {
        __atomic_fetch_add(&gOGSImmediateMasterReadFail, 1u, __ATOMIC_RELAXED);
    }
    return submitted;
}

static bool OGSKickPeerReal(void *peerObj, bool bypassCooldown) {
    if (!peerObj || (uintptr_t)peerObj < 0x100000000ULL) return false;

    void *klassPtr = NULL;
    if (!OGSReadPointer((uintptr_t)peerObj, &klassPtr)) return false;

    double now = CFAbsoluteTimeGetCurrent();
    if (!bypassCooldown && (now - gOGS.lastKickPacketTime) < 0.25) return false;

    void *myPlayer = NULL;
    int32_t myID = OGSGetLocalPlayerID(&myPlayer);
    if (!myPlayer || myID <= 0 || peerObj == myPlayer) return false;

    gOGS.lastKickPacketTime = now;
    gOGS.kickMsgArmed = 1;

    uintptr_t isMasterAddr = OGSResolveRVA(gOffsets.rvaIsMaster);
    bool currentlyMaster = isMasterAddr ? ((Bool0Fn)isMasterAddr)(NULL) : false;
    if (!currentlyMaster) {
        OGSClaimMasterReal(false);
    }

    // No temporary MasterClient spoofing. Photon ownership has to be
    // confirmed by the game before invoking peer-management operations.
    if (!currentlyMaster) return false;

    bool result = false;
    uintptr_t slotAddr = OGSResolveRVA(gOffsets.tblPeerSync);
    void *fnPtr = NULL;
    if (slotAddr && OGSReadPointer(slotAddr, &fnPtr) && fnPtr &&
        OGSIsExecutableGameAddress((uintptr_t)fnPtr)) {
        result = ((PeerAction1Fn)fnPtr)(peerObj, NULL);
    }

    return result;
}

// ============================================================
// MARK: - Speed Control
// ============================================================
static void OGSApplyTimescaleNow(float speed) {
    uintptr_t address = OGSResolveRVA(gOffsets.rvaSetTimescale);
    if (!address) return;
    ((SetTime1Fn)address)(speed, NULL);
}

static void OGSRequestSpeed(float speed) {
    if (!isfinite(speed)) return;
    speed = fmaxf(0.1f, fminf(speed, 20.0f));
    os_unfair_lock_lock(&gStateLock);
    gOGS.gameSpeed = speed;
    os_unfair_lock_unlock(&gStateLock);
    __atomic_store_n(&gOGS.speedDirty, true, __ATOMIC_RELEASE);
}
static volatile uint32_t gOGSSpeedApplied = 0;
static volatile uint32_t gOGSSpeedDeferred = 0;
static void OGSProcessSpeed(void) {
    // Only when a new speed value is requested; no every-frame updates.
    if (!__atomic_exchange_n(&gOGS.speedDirty, false, __ATOMIC_ACQ_REL)) return;
    float speed = 1.0f;
    os_unfair_lock_lock(&gStateLock);
    speed = gOGS.gameSpeed;
    os_unfair_lock_unlock(&gStateLock);
    uintptr_t setter = OGSResolveRVA(gOffsets.rvaSetTimescale);
    if (!setter || !OGSIsExecutableGameAddress(setter)) {
        __atomic_store_n(&gOGS.speedDirty, true, __ATOMIC_RELEASE);
        __atomic_fetch_add(&gOGSSpeedDeferred, 1u, __ATOMIC_RELAXED);
        return;
    }
    ((SetTime1Fn)setter)(speed, NULL);
    __atomic_fetch_add(&gOGSSpeedApplied, 1u, __ATOMIC_RELAXED);
}

// ============================================================
// MARK: - UI Forward Declarations
// ============================================================
@interface OGSPassthroughContainer : UIView
@property (weak, nonatomic) UIView *flightPad;
@property (weak, nonatomic) UIView *roundClockPanel;
@property (weak, nonatomic) UIButton *floatingButton;
@property (weak, nonatomic) UIView *menuPanel;
@end

@implementation OGSPassthroughContainer
- (BOOL)pointInside:(CGPoint)p withEvent:(UIEvent *)e {
    if (self.flightPad && !self.flightPad.hidden && [self.flightPad pointInside:[self convertPoint:p toView:self.flightPad] withEvent:e]) return YES;
    if (self.roundClockPanel && !self.roundClockPanel.hidden && [self.roundClockPanel pointInside:[self convertPoint:p toView:self.roundClockPanel] withEvent:e]) return YES;
    if (self.floatingButton && !self.floatingButton.hidden && [self.floatingButton pointInside:[self convertPoint:p toView:self.floatingButton] withEvent:e]) return YES;
    if (self.menuPanel && !self.menuPanel.hidden && [self.menuPanel pointInside:[self convertPoint:p toView:self.menuPanel] withEvent:e]) return YES;
    return NO;
}
@end

@interface OGSModMenu : NSObject
@property (strong, nonatomic) OGSPassthroughContainer *containerView;
@property (strong, nonatomic) UIButton *floatingButton;
@property (strong, nonatomic) UIScrollView *menuPanel;
@property (strong, nonatomic) UILabel *titleLabel;
@property (strong, nonatomic) UILabel *playerLabel;
@property (strong, nonatomic) UILabel *statusLabel;
@property (strong, nonatomic) UIButton *syncCloudButton;
@property (strong, nonatomic) UIButton *unbanButton;
@property (strong, nonatomic) UIButton *lockButton;
@property (strong, nonatomic) UIButton *hostLockButton;
@property (strong, nonatomic) UIButton *privacyHiddenButton;
@property (strong, nonatomic) UIButton *privacyClosedButton;
@property (strong, nonatomic) UIButton *roundClockButton;
@property (strong, nonatomic) UIView *instantClockPanel;
@property (strong, nonatomic) UILabel *instantClockValue;
@property (strong, nonatomic) UILabel *instantClockStatus;
@property (strong, nonatomic) NSArray<UIButton *> *instantClockTargets;
@property (strong, nonatomic) NSArray<UIButton *> *instantClockRates;
@property (strong, nonatomic) UIView *flightPad;
@property (strong, nonatomic) UIButton *flightButton;
@property (strong, nonatomic) UIButton *receiveTeamButton;
@property (strong, nonatomic) UILabel *training51Label;
@property (strong, nonatomic) UILabel *training51Marker;
@property (strong, nonatomic) CADisplayLink *training51DisplayLink;
@property (strong, nonatomic) UIButton *training51Button;
@property (assign, nonatomic) int32_t selectionActor51;
@property (assign, nonatomic) uintptr_t selectionRoom51;
@property (strong, nonatomic) UIButton *godModeButton;     // درع الحماية
@property (strong, nonatomic) UIButton *magicBulletButton; // مدى السكين
@property (strong, nonatomic) UIButton *antiKickLockButton;
@property (strong, nonatomic) UIButton *muteChatButton;
@property (strong, nonatomic) UIButton *quickChatShortcut;
@property (strong, nonatomic) UIButton *savedNamesShortcut;
@property (strong, nonatomic) UIView *savedNamesPanel;
@property (assign, nonatomic) CGFloat savedNamesContentHeight;
@property (strong, nonatomic) NSURL *openedArchiveURL;
@property (strong, nonatomic) UIButton *archiveButton;
@property (strong, nonatomic) CAGradientLayer *quickChatGradient;
@property (strong, nonatomic) NSArray<NSString *> *displayedSavedNames;
@property (assign, nonatomic) uint64_t quickChatNoticeVersion;
@property (strong, nonatomic) UIButton *speedSetButton;
@property (strong, nonatomic) UILabel *nameChangeToast;
@property (assign, nonatomic) NSUInteger toastSequence;
@property (assign, nonatomic) uint64_t handoffNoticeVersion;
@property (strong, nonatomic) NSMutableSet<NSString *> *bannedNames;
@property (strong, nonatomic) NSMutableSet<NSNumber *> *bannedActorIDs;
@property (strong, nonatomic) NSMutableSet<NSString *> *allowedNamesWhenLocked;
@property (assign, nonatomic) BOOL roomLockActive;
@property (strong, nonatomic) NSTimer *masterTimer;
// Prefer a nonempty Photon UserId, if the room publishes one; otherwise the
// room-scoped actor ID is a fallback, never proof of identity after rejoin.
@property (strong, nonatomic) NSMutableDictionary<NSString *, NSMutableArray<NSString *> *> *sessionNameHistory;
@property (strong, nonatomic) NSMutableDictionary<NSString *, NSString *> *sessionNameCandidates;
@property (strong, nonatomic) NSMutableDictionary<NSString *, NSNumber *> *sessionNameCandidateSamples;
@property (strong, nonatomic) NSMutableDictionary<NSString *, NSNumber *> *sessionNameLastActor;
@property (assign, nonatomic) uintptr_t sessionNameRoom;
@property (assign, nonatomic) int32_t sessionNameLocalActor;
+ (instancetype)sharedInstance;
- (void)setupMenu;
- (void)ensureMenuVisible;
- (void)updateQuickChatShortcutInWindow:(UIWindow *)window;
- (void)openQuickChatComposer:(UIButton *)sender;
- (void)updatePersonalShortcutsInWindow:(UIWindow *)window;
- (void)toggleSavedNames:(UIButton *)sender;
- (void)rebuildSavedNamesPanel;
- (void)openChatArchive:(UIButton *)sender;
- (void)recordHijackerName:(NSString *)normName actorID:(int32_t)actID;
- (void)fetchGitHubCloudConfigWithFeedback:(BOOL)showFeedback;
- (BOOL)shouldAutoKickPeerWithName:(NSString *)normName actorID:(int32_t)actID;
- (NSUInteger)bannedCountSafe;
- (BOOL)queueSelfNickname:(NSString *)entry room:(uintptr_t)room actor:(int32_t)actor action:(OGSNameAction)action;
@end

// ============================================================
// MARK: - Room Snapshot & Engine Tick (Unity Thread)
// ============================================================
static volatile bool s_inSnapshotUpdate = false;

static void OGSUpdateRoomSnapshot(bool passive = false) {
    if (__atomic_exchange_n(&s_inSnapshotUpdate, true, __ATOMIC_ACQ_REL)) return;

    uintptr_t inRoomAddress       = OGSResolveRVA(gOffsets.rvaInRoom);
    uintptr_t masterStateAddress  = OGSResolveRVA(gOffsets.rvaIsMaster);
    uintptr_t masterPlayerAddress = OGSResolveRVA(gOffsets.rvaGetMasterPeer);

    if (!inRoomAddress || !masterStateAddress || !masterPlayerAddress) {
        __atomic_store_n(&s_inSnapshotUpdate, false, __ATOMIC_RELEASE);
        return;
    }

    bool inRoom = ((Bool0Fn)inRoomAddress)(NULL);
    OGSRoomSnapshot snapshot;
    memset(&snapshot, 0, sizeof(snapshot));
    snapshot.inRoom = inRoom;
    if (inRoom) {
        uintptr_t roomAddress = 0;
        int32_t localActor = 0, masterActor = 0;
        if (OGSReadAutoRoom(&roomAddress, &localActor, &masterActor))
            snapshot.roomAddress = roomAddress;
    }

    double now = CFAbsoluteTimeGetCurrent();
    bool wasInRoom = __atomic_load_n(&gOGS.inRoom, __ATOMIC_ACQUIRE);
    __atomic_store_n(&gOGS.inRoom, inRoom, __ATOMIC_RELEASE);

    if (!inRoom) {
        __atomic_store_n(&gOGS.isMaster, false, __ATOMIC_RELEASE);
        __atomic_store_n(&gOGS.heldMasterStably, false, __ATOMIC_RELEASE);
        os_unfair_lock_lock(&gStateLock);
        gOGS.roomEnterTime = 0.0;
        gOGS.masterAcquiredTime = 0.0;
        gOGS.kickRetries = 0;
        os_unfair_lock_unlock(&gStateLock);
        OGSResetAutoKickTrackers();
        OGSPublishSnapshotValue(&snapshot);
        __atomic_store_n(&s_inSnapshotUpdate, false, __ATOMIC_RELEASE);
        return;
    }

    os_unfair_lock_lock(&gStateLock);
    if (!wasInRoom || gOGS.roomEnterTime == 0.0) {
        gOGS.roomEnterTime = now;
        gOGS.masterAcquiredTime = 0.0;
        __atomic_store_n(&gOGS.heldMasterStably, false, __ATOMIC_RELEASE);
    }
    double enterTime = gOGS.roomEnterTime;
    os_unfair_lock_unlock(&gStateLock);

    bool master = ((Bool0Fn)masterStateAddress)(NULL);
    void *masterPlayer = ((Object0Fn)masterPlayerAddress)(NULL);
    void *myPlayer = NULL;
    int32_t myID = OGSGetLocalPlayerID(&myPlayer);
    OGSModMenu *menu = [OGSModMenu sharedInstance];

    bool roomSettled = ((now - enterTime) >= 0.8 && myPlayer != NULL && myID > 0);
    int32_t forceReq = passive ? 0 : __atomic_exchange_n(&gOGS.forceHostReq, 0, __ATOMIC_ACQ_REL);

    if (master) {
        os_unfair_lock_lock(&gStateLock);
        if (gOGS.masterAcquiredTime == 0.0) {
            gOGS.masterAcquiredTime = now;
        } else if ((now - gOGS.masterAcquiredTime) >= 0.30) {
            __atomic_store_n(&gOGS.heldMasterStably, true, __ATOMIC_RELEASE);
        }
        os_unfair_lock_unlock(&gStateLock);
    } else {
        os_unfair_lock_lock(&gStateLock);
        gOGS.masterAcquiredTime = 0.0;
        int32_t curRetries = gOGS.kickRetries;
        os_unfair_lock_unlock(&gStateLock);

        if (!passive && roomSettled && (gOGS.autoHostOn || forceReq > 0 || curRetries > 0)) {
            bool heldStably = __atomic_load_n(&gOGS.heldMasterStably, __ATOMIC_ACQUIRE);

            if (gOGS.autoHostOn && heldStably && masterPlayer && masterPlayer != myPlayer) {
                OGSPeerSnapshot thiefSnap;
                if (OGSReadPeer(masterPlayer, masterPlayer, &thiefSnap) && thiefSnap.actorID != myID && thiefSnap.actorID > 0) {
                    NSString *thiefName = [NSString stringWithUTF8String:thiefSnap.name];
                    NSString *normThief = OGSNormalizeKey(thiefName);

                    os_unfair_lock_lock(&gStateLock);
                    gOGS.lastThreatTime = now;
                    gOGS.kickTargetID = thiefSnap.actorID;
                    if (normThief.UTF8String) {
                        snprintf(gOGS.kickTargetName, sizeof(gOGS.kickTargetName), "%s", normThief.UTF8String);
                        snprintf(gOGS.lastHijackerName, sizeof(gOGS.lastHijackerName), "%s", thiefSnap.name);
                    }
                    // تحديد محاولات طرد السارق بـ 6 محاولات فقط بعد استرجاع الهوست لمنع السيرفر من طردنا إذا كان لديه مضاد
                    if (gOGS.kickRetries <= 0) {
                        gOGS.kickRetries = 6;
                    }
                    os_unfair_lock_unlock(&gStateLock);
                }
            }

            // الأولوية القصوى: استرجاع الهوست أولاً وعدم إرسال حزم طرد أثناء فقدان الصلاحية
            OGSClaimMasterReal(forceReq > 0);
        }
    }

    snapshot.isMaster = master;
    __atomic_store_n(&gOGS.isMaster, master, __ATOMIC_RELEASE);

    void *players[OGS_MAX_PEERS];
    uint32_t count = OGSReadPlayerArray(gOffsets.rvaGetPeers, players);
    bool targetStillInRoom = false;

    int32_t curKickID = -1;
    int32_t curRetries = 0;
    char curKickName[OGS_MAX_NAME_BYTES];
    memset(curKickName, 0, sizeof(curKickName));

    os_unfair_lock_lock(&gStateLock);
    curKickID = gOGS.kickTargetID;
    curRetries = gOGS.kickRetries;
    memcpy(curKickName, gOGS.kickTargetName, sizeof(curKickName));
    os_unfair_lock_unlock(&gStateLock);

    for (uint32_t i = 0; i < count; i++) {
        OGSPeerSnapshot peerSnap;
        if (!OGSReadPeer(players[i], masterPlayer, &peerSnap)) continue;

        snapshot.peers[snapshot.count++] = peerSnap;

        NSString *pName = [NSString stringWithUTF8String:peerSnap.name];
        NSString *normName = OGSNormalizeKey(pName);

        // لا يتم إرسال حزم الطرد إلا بعد تأكيد استلامنا للهوست (master == true) لمنع تفعيل مضاد الخصم أو طردنا من السيرفر
        if (!passive && roomSettled && master && curRetries > 0) {
            bool matchID = (curKickID > 0 && peerSnap.actorID == curKickID);
            bool matchName = (curKickName[0] != '\0' && normName.UTF8String && strcmp(normName.UTF8String, curKickName) == 0);
            if (matchID || matchName) {
                targetStillInRoom = true;
                OGSKickPeerReal(players[i], false);
            }
        }

        if (!passive && roomSettled && master && [menu shouldAutoKickPeerWithName:normName actorID:peerSnap.actorID]) {
            if (OGSIsAutoKickAllowedForActor(peerSnap.actorID, now)) {
                if (OGSKickPeerReal(players[i], false))
                    __atomic_fetch_add(&gOGSBanKickLocalAccepted, 1u, __ATOMIC_RELAXED);
            }
        }
    }

    if (!passive && master && curRetries > 0) {
        os_unfair_lock_lock(&gStateLock);
        if (!targetStillInRoom) {
            gOGS.kickRetries = 0;
            gOGS.kickTargetID = -1;
            gOGS.kickTargetName[0] = '\0';
        } else if (gOGS.kickRetries > 0) {
            gOGS.kickRetries--;
        }
        os_unfair_lock_unlock(&gStateLock);
    }

    OGSPublishSnapshotValue(&snapshot);
    __atomic_store_n(&s_inSnapshotUpdate, false, __ATOMIC_RELEASE);
}

static void OGSUnityThreadTick(void) {
    double now = CFAbsoluteTimeGetCurrent();
    os_unfair_lock_lock(&gStateLock);
    gOGS.lastUnityFrameTick = now;
    os_unfair_lock_unlock(&gStateLock);

    OGSProcessSpeed();

    int32_t forceReq = __atomic_load_n(&gOGS.forceHostReq, __ATOMIC_ACQUIRE);
    static double s_lastSnapTime = 0.0;

    if (forceReq > 0 || (now - s_lastSnapTime) >= 0.16) {
        s_lastSnapTime = now;
        OGSUpdateRoomSnapshot(false);
    }
}

// ============================================================
// MARK: - Damage, Network, Chat & Lifecycle Hooks
// ============================================================

// Executable trampolines are installed OFFLINE into the unsigned IPA, before
// the device signs it. Runtime changes only writable callback pointers.
static bool OGSIsWritableMappedSlot(uintptr_t address);
static const uintptr_t OGS_MAGIC_STUB = 0x3000;
static const uintptr_t OGS_GOD_STUB = 0x3040;
static const uintptr_t OGS_MAGIC_SLOT = 0x2813EF0;
static const uintptr_t OGS_GOD_SLOT = 0x2813EF8;
static const uintptr_t OGS_MAGIC_ORIGINAL = 0x3014;
static const uintptr_t OGS_GOD_ORIGINAL = 0x3054;
// OGS40 offline-prepared, verified PlayerNetwork.KillPlayer bridge. The
// writable callback slot sits in the documented 0x3230-byte gap AFTER the
// __DATA,__common section, not inside existing game globals.
static const uintptr_t OGS_KILL_STUB = 0x3080;
static const uintptr_t OGS_KILL_SLOT = 0x02A98DD0;
static const uintptr_t OGS_KILL_ORIGINAL = 0x3094;
static const uintptr_t OGS_KILL_ENTRY = 0x013E8FBC;

// Safe, runtime-only diagnostics for the pre-sign bridge.
// Counts let us distinguish a working bridge from an unused game call path.
static volatile uint32_t gMagicCallbacks = 0;
static volatile uint32_t gMagicArrayReads = 0;
static volatile uint32_t gMagicMutations = 0;
static volatile int32_t gMagicLastOriginalDamage = 0;
static volatile uintptr_t gMagicLastArrayCount = 0;
static volatile uint32_t gGodCallbacks = 0;
static volatile uint32_t gGodLocalBypasses = 0;
static volatile uint32_t gGodOtherPlayerPasses = 0;
static volatile uint32_t gGodUnverifiedPasses = 0;
// OGS41: HitBox.Damage and FPSController.FallingDamageAlert invoke
// PlayerNetwork.ApplyDamage directly, bypassing DamageRemote. Track this
// independent entry point to distinguish uncovered damage from other paths.
static volatile uint32_t gGodApplyCallbacks = 0;
static volatile uint32_t gGodApplyLocalBypasses = 0;
static volatile uint32_t gGodApplyOtherPlayerPasses = 0;
static volatile uint32_t gGodApplyUnknownPasses = 0;
static volatile uint32_t gKnife28On = 0, gKnife28Calls = 0, gKnife28Swaps = 0;
static volatile uint32_t gKnife28OldFloatBits = 0;
static volatile uint32_t gKnife28PrivateSkipped = 0;
static volatile uint32_t gKnife28RangeInvalid = 0;
static uintptr_t gKnife28Room = 0; // gStateLock
static int32_t gKnife28Actor = 0;   // gStateLock
// OGS29: reversible, private-room melee raycast-range test.
static volatile uint32_t gKnife29Mode = 0; // 0=off, 1=x10, 2=x30
static volatile uint32_t gKnife29Calls = 0;
static volatile uint32_t gKnife29KnifeCalls = 0;
static volatile uint32_t gKnife29Changed = 0;
static volatile uint32_t gKnife29Restored = 0;
static volatile uint32_t gKnife29RoomRejected = 0;
static volatile uint32_t gKnife29InvalidRange = 0;
static volatile int32_t gKnife29LastBaseRange = 0;
static volatile int32_t gKnife29LastTrialRange = 0;
static uintptr_t gKnife29Room = 0; // guarded by gStateLock
static int32_t gKnife29Actor = 0;   // guarded by gStateLock
// Private two-account grenade restock experiment. All writes are bounded
// to a verified local FPSWeapon of type 5 and a closed, hidden room.
static volatile uint32_t gOGSGrenade31Enabled = 0;
static volatile uint32_t gOGSGrenade31Fire2Calls = 0;
static volatile uint32_t gOGSGrenade31ThrowCalls = 0;
static volatile uint32_t gOGSGrenade31Type5Calls = 0;
static volatile uint32_t gOGSGrenade31Replenished = 0;
static volatile uint32_t gOGSGrenade31LocalOwnerRejects = 0;
static volatile uint32_t gOGSGrenade31InvalidCount = 0;
static volatile uint32_t gOGSGrenade31RoomDisarms = 0;
static volatile int32_t gOGSGrenade31LastBefore = -1;
static volatile int32_t gOGSGrenade31LastAfter = -1;
static uintptr_t gOGSGrenade31Room = 0; // gStateLock
static int32_t gOGSGrenade31Actor = 0;  // gStateLock
// OGS32 diagnostics: actual two-person room and restock against the
// reached GrenadeShootm entry instead of the silent Fire2 entry.
static volatile uint32_t gOGSGrenade32RoomRejected = 0;
static volatile uint32_t gOGSGrenade32ThrowValidated = 0;
static volatile uint32_t gOGSGrenade32Preloaded = 0;
static volatile uint32_t gOGSGrenade32PostRestocked = 0;
static volatile uint32_t gOGSGrenade32PreWriteErrors = 0;
static volatile uint32_t gOGSGrenade32NotType5 = 0;
static volatile uint32_t gOGSGrenade32LastMax = 0;
static volatile int32_t gOGSGrenade32LastCount = -1;
static volatile int32_t gOGSGrenade32LastAfterOriginal = -1;
// OGS33: arm/disarm is user-controlled, never gated by Photon room status.
static volatile uint32_t gOGSGrenade33ToggleTaps = 0;
static volatile uint32_t gOGSGrenade33ArmedCount = 0;
static volatile uint32_t gOGSGrenade33ThrowsWhenArmed = 0;
// OGS34 raw ammo diagnostics. OGS33 collapsed these three failure modes
// into one 'invalid ammo' counter, hiding whether the slot or value failed.
static volatile uint32_t gOGSGrenade34AmmoReadFailed = 0;
static volatile uint32_t gOGSGrenade34AmmoOutOfRange = 0;
static volatile uint32_t gOGSGrenade34AmmoNotWritable = 0;
static volatile uint32_t gOGSGrenade34AmmoMinusOne = 0;
static volatile uint32_t gOGSGrenade34Eligible = 0;
static volatile uint32_t gOGSGrenade34AfterReadFailed = 0;
static volatile uint32_t gOGSGrenade34AfterOutOfRange = 0;
static volatile int32_t gOGSGrenade34LastRawAmmo = INT32_MIN;
static volatile int32_t gOGSGrenade34LastRawAfter = INT32_MIN;
// OGS35: observe both phases even when the OGS34 ammo gate rejects a value.
// These are read-only samples; unknown values are NEVER made write-eligible.
static volatile uint32_t gOGSGrenade35LocalPhaseSamples = 0;
static volatile uint32_t gOGSGrenade35AfterReadOk = 0;
static volatile uint32_t gOGSGrenade35ChangedDuringOriginal = 0;
static volatile uint32_t gOGSGrenade35AdjacentReadFail = 0;
static volatile uint32_t gOGSGrenade35MissingOriginal = 0;
static volatile int32_t gOGSGrenade35BeforeAdjacent = INT32_MIN;
static volatile int32_t gOGSGrenade35AfterAdjacent = INT32_MIN;
// OGS39: read-only probe of FPSWeapon.playerWeapons (+0xC8) and the
// PlayerWeapons.Grenade array (+0x60) / selectedGrenade (+0x8C). The
// SwitchWeaponGrenade native ARM64 method uses +0x60 and +0x8C. These are
// NOT ammunition counters, and no array or selection is ever modified.
static volatile uint32_t gOGSGrenade39InventoryReads = 0;
static volatile uint32_t gOGSGrenade39InventoryReadFailures = 0;
static volatile uint32_t gOGSGrenade39SelectionChanges = 0;
static volatile int32_t gOGSGrenade39SlotsBefore = -1;
static volatile int32_t gOGSGrenade39SlotsAfter = -1;
static volatile int32_t gOGSGrenade39SelectedBefore = -1;
static volatile int32_t gOGSGrenade39SelectedAfter = -1;
static volatile uint32_t gOGS40KillBridgeStatus = 0;
static volatile uint32_t gOGS40KillCallbacks = 0;
static volatile uint32_t gOGS40LocalKillCallbacks = 0;
static volatile uint32_t gOGS40OtherKillCallbacks = 0;
static volatile uint32_t gOGS40UnknownKillCallbacks = 0;
// OGS42 avoids trapping the avatar in a dead-but-moving state. The original
// KillPlayer calls RoomController.PrepareRespawn and must be forwarded even
// while shielded. Observe its verified local state BEFORE the original call.
static volatile uint32_t gOGS42KillLocalOriginalForwarded = 0;
static volatile uint32_t gOGS42KillPreDeadFlagZero = 0;
static volatile uint32_t gOGS42KillPreDeadFlagOne = 0;
static volatile uint32_t gOGS42KillPreDeadFlagUnknown = 0;

static bool OGSReadGrenadeSelectionProbe(void *weapon, int32_t *slotCount,
                                         int32_t *selected) {
    if (!weapon || !slotCount || !selected) return false;
    uintptr_t playerWeapons = 0, grenadeList = 0, items = 0, capacity = 0, klass = 0;
    int32_t length = 0;
    int32_t selectedIndex = -1;
    if (!OGSReadMemory((uintptr_t)weapon + 0xC8u,
                       &playerWeapons, sizeof(playerWeapons)) ||
        playerWeapons < 0x100000000ULL ||
        !OGSReadMemory(playerWeapons, &klass, sizeof(klass)) ||
        klass < 0x100000000ULL ||
        !OGSReadMemory(playerWeapons + 0x60u,
                       &grenadeList, sizeof(grenadeList)) ||
        grenadeList < 0x100000000ULL ||
        !OGSReadMemory(grenadeList + 0x18u, &length, sizeof(length)) ||
        length < 0 || length > 64 ||
        !OGSReadMemory(playerWeapons + 0x8Cu,
                       &selectedIndex, sizeof(selectedIndex)) ||
        !OGSReadMemory(grenadeList + 0x10u, &items, sizeof(items)) ||
        items < 0x100000000ULL ||
        !OGSReadMemory(items + 0x18u, &capacity, sizeof(capacity)) ||
        !ogs51::listSize(length, selectedIndex, capacity)) return false;
    *slotCount = (int32_t)length;
    *selected = selectedIndex;
    return true;
}

// Verified in the original fps 3.4.0 ARM64 executable:
// PlayerNetwork.GetPhotonView RVA 0x13A9964 (self -> PhotonView),
// PhotonView.ownerId at +0x20,
// PhotonNetwork.get_player RVA 0x13CABF0 (PhotonPlayer),
// PhotonPlayer.ID at +0x10.
static bool OGSIsDamageToLocalPlayerWithActor(void *playerNetwork, bool *verified, int32_t *actorOut) {
    if (verified) *verified = false;
    if (actorOut) *actorOut = 0;
    if (!playerNetwork || (uintptr_t)playerNetwork < 0x100000000ULL) return false;
    void *klass = NULL;
    if (!OGSReadPointer((uintptr_t)playerNetwork, &klass)) return false;

    uintptr_t localGetter = OGSResolveRVA(gOffsets.rvaGetLocalPlayer);
    uintptr_t viewGetter = OGSResolveRVA(0x13A9964);
    if (!localGetter || !viewGetter) return false;

    void *localPhotonPlayer = ((Object0Fn)localGetter)(NULL);
    if (!localPhotonPlayer) return false;
    int32_t localActorID = 0;
    if (!OGSReadMemory((uintptr_t)localPhotonPlayer + 0x10, &localActorID, sizeof(localActorID)) ||
        localActorID <= 0) return false;

    // Use the same cached/getter PhotonView that DamageRemote itself uses.
    void *photonView = ((void *(*)(void *, const void *))viewGetter)(playerNetwork, NULL);
    if (!photonView) return false;
    int32_t ownerActorID = 0;
    if (!OGSReadMemory((uintptr_t)photonView + 0x20, &ownerActorID, sizeof(ownerActorID)) ||
        ownerActorID <= 0) return false;
    if (verified) *verified = true;
    if (actorOut) *actorOut = localActorID;
    return localActorID == ownerActorID;
}
static uintptr_t gOGS46ShieldRoom = 0; // published before godModeOn
static int32_t gOGS46ShieldActor = 0;
static uintptr_t gOGS46ShieldPlayer = 0;

static bool OGS46ShouldBlockSelfDamage(void *pn) {
    if (!__atomic_load_n(&gOGS.godModeOn, __ATOMIC_ACQUIRE) ||
        (uintptr_t)pn != __atomic_load_n(&gOGS46ShieldPlayer, __ATOMIC_ACQUIRE)) return false;
    bool verified = false; int32_t ownerActor = 0;
    if (!OGSIsDamageToLocalPlayerWithActor(pn, &verified, &ownerActor) || !verified) return false;
    uintptr_t room = 0; int32_t actor = 0, master = 0;
    uint8_t killed = 255;
    return OGSReadAutoRoom(&room, &actor, &master) && actor == master && actor == ownerActor &&
        room == __atomic_load_n(&gOGS46ShieldRoom, __ATOMIC_ACQUIRE) &&
        actor == __atomic_load_n(&gOGS46ShieldActor, __ATOMIC_ACQUIRE) &&
        OGSReadMemory((uintptr_t)pn + 0x12C, &killed, 1) && killed == 0;
}

static bool OGSIsDamageToLocalPlayer(void *playerNetwork, bool *verified) {
    return OGSIsDamageToLocalPlayerWithActor(playerNetwork, verified, NULL);
}

// OGS42: KillPlayer is NOT a safe invulnerability interception point: the
// original sets playerKilled (+0x12C) AND invokes PrepareRespawn. OGS41
// skipped both, leaving the client in a dead-animation/moving-avatar state.
// Keep the native bridge to observe and classify calls, but ALWAYS forward
// the original. The independent pre-death damage bridges remain shield-gated.
static void OGSBridgeKillPlayer(void *self, uintptr_t argument,
                                 const void *method) {
    __atomic_fetch_add(&gOGS40KillCallbacks, 1u, __ATOMIC_RELAXED);
    bool verified = false;
    bool mine = OGSIsDamageToLocalPlayer(self, &verified);
    if (!verified)
        __atomic_fetch_add(&gOGS40UnknownKillCallbacks, 1u, __ATOMIC_RELAXED);
    else if (mine)
        __atomic_fetch_add(&gOGS40LocalKillCallbacks, 1u, __ATOMIC_RELAXED);
    else
        __atomic_fetch_add(&gOGS40OtherKillCallbacks, 1u, __ATOMIC_RELAXED);
    if (verified && mine &&
        __atomic_load_n(&gOGS.godModeOn, __ATOMIC_ACQUIRE)) {
        __atomic_fetch_add(&gOGS42KillLocalOriginalForwarded, 1u,
                           __ATOMIC_RELAXED);
        uint8_t killed = 0xFF;
        if (!OGSReadMemory((uintptr_t)self + 0x12Cu,
                           &killed, sizeof(killed)))
            __atomic_fetch_add(&gOGS42KillPreDeadFlagUnknown, 1u,
                               __ATOMIC_RELAXED);
        else if (killed == 0)
            __atomic_fetch_add(&gOGS42KillPreDeadFlagZero, 1u,
                               __ATOMIC_RELAXED);
        else if (killed == 1)
            __atomic_fetch_add(&gOGS42KillPreDeadFlagOne, 1u,
                               __ATOMIC_RELAXED);
        else
            __atomic_fetch_add(&gOGS42KillPreDeadFlagUnknown, 1u,
                               __ATOMIC_RELAXED);
    }
    OGSKillPlayerFn original = __atomic_load_n(&orig_OGSKillPlayer,
                                               __ATOMIC_ACQUIRE);
    if (original) original(self, argument, method);
}

// OGS41: the ARM64 direct-call scan identified HitBox.Damage at 0x138A8A0
// and FPSController.FallingDamageAlert at 0x137CF70 as callers of
// PlayerNetwork.ApplyDamage (RVA 0x13E7360). The magic-bullet bridge was
// previously installed only for that separate toggle. Shield now installs
// this existing pre-sign bridge independently and bypasses ONLY verified SELF
// damage while armed. All other targets and unknown owners are forwarded.
// The magic-bullet experiment remains separately gated by its own toggle.
static void OGSBridgeOutgoingDamage(void *self, void *values, const void *method) {
    __atomic_fetch_add(&gMagicCallbacks, 1u, __ATOMIC_RELAXED);
    __atomic_fetch_add(&gGodApplyCallbacks, 1u, __ATOMIC_RELAXED);
    if (self && __atomic_load_n(&gOGS.godModeOn, __ATOMIC_ACQUIRE)) {
        bool verified = false;
        bool isLocalOwner = OGSIsDamageToLocalPlayer(self, &verified);
        if (verified && isLocalOwner && OGS46ShouldBlockSelfDamage(self)) {
            __atomic_fetch_add(&gGodApplyLocalBypasses, 1u,
                               __ATOMIC_RELAXED);
            return;
        }
        if (verified)
            __atomic_fetch_add(&gGodApplyOtherPlayerPasses, 1u,
                               __ATOMIC_RELAXED);
        else
            __atomic_fetch_add(&gGodApplyUnknownPasses, 1u,
                               __ATOMIC_RELAXED);
    }
    if (values && __atomic_load_n(&gOGS.magicBulletOn, __ATOMIC_ACQUIRE)) {
        uintptr_t a = (uintptr_t)values;
        uintptr_t n = 0;
        int32_t damage = 0;
        bool hasCount = OGSReadMemory(a + 0x18, &n, sizeof(n));
        if (hasCount) __atomic_store_n(&gMagicLastArrayCount, n, __ATOMIC_RELAXED);
        if (hasCount && n == 3 &&
            OGSReadMemory(a + 0x20, &damage, sizeof(damage))) {
            __atomic_fetch_add(&gMagicArrayReads, 1u, __ATOMIC_RELAXED);
            __atomic_store_n(&gMagicLastOriginalDamage, damage, __ATOMIC_RELAXED);
            if (damage < 0 && damage > -10000 &&
                OGSIsWritableMappedSlot(a + 0x20)) {
                __atomic_store_n((int32_t *)(a + 0x20), -50000, __ATOMIC_RELEASE);
                __atomic_fetch_add(&gMagicMutations, 1u, __ATOMIC_RELAXED);
            }
        }
    }
    if (orig_ApplyDamage) orig_ApplyDamage(self, values, method);
}

// OGS28 PRIVATE TEST. Verified in fps 3.4.0 ARM64:
// FPSWeapon.FireOneShot() MD30438/MI27851 (RVA 0x137F584),
// Historical OGS28 experiment (unexposed): +0x158 is highestBulletSpread,
// +0x15C is bulletSpread. These are NOT the native range fields.
// Native code passes +/- spread to direction perturbations;
// it is NOT proven to be a server-authoritative melee reach value.
// Try only a bounded 2x multiplier around ONE shot in a closed, hidden room.
static void hook_KnifeFire28(void *self, const void *method) {
    __atomic_fetch_add(&gKnife28Calls, 1u, __ATOMIC_RELAXED);
    bool patched = false;
    uintptr_t field = (uintptr_t)self + 0x15Cu;
    uint32_t originalBits = 0, trialBits = 0;
    if (self && __atomic_load_n(&gKnife28On, __ATOMIC_ACQUIRE)) {
        uintptr_t room = 0, wantedRoom = 0;
        int32_t actor = 0, master = 0, wantedActor = 0;
        bool open = true, visible = true;
        os_unfair_lock_lock(&gStateLock);
        wantedRoom = gKnife28Room;
        wantedActor = gKnife28Actor;
        os_unfair_lock_unlock(&gStateLock);
        bool privateOwned = OGSReadAutoRoom(&room, &actor, &master) &&
            room == wantedRoom && actor == wantedActor && master == actor &&
            OGSReadRoomPrivacy(room, &open, &visible) && !open && !visible;
        if (!privateOwned) {
            __atomic_fetch_add(&gKnife28PrivateSkipped, 1u, __ATOMIC_RELAXED);
        } else {
            float original = 0.0f;
            if (OGSReadMemory(field, &original, sizeof(original)) &&
                isfinite(original) && original > 0.001f &&
                original < 100.0f && OGSIsWritableMappedSlot(field)) {
                float trial = fminf(original * 2.0f, 100.0f);
                memcpy(&originalBits, &original, sizeof(originalBits));
                memcpy(&trialBits, &trial, sizeof(trialBits));
                uint32_t expected = originalBits;
                if (__atomic_compare_exchange_n((uint32_t *)field,
                    &expected, trialBits, false, __ATOMIC_ACQ_REL,
                    __ATOMIC_ACQUIRE)) {
                    patched = true;
                    __atomic_store_n(&gKnife28OldFloatBits, originalBits,
                                     __ATOMIC_RELEASE);
                    __atomic_fetch_add(&gKnife28Swaps, 1u,
                                       __ATOMIC_RELAXED);
                }
            } else {
                __atomic_fetch_add(&gKnife28RangeInvalid, 1u,
                                   __ATOMIC_RELAXED);
            }
        }
    }
    KnifeFire28Fn original = __atomic_load_n(&orig_KnifeFire28,
                                             __ATOMIC_ACQUIRE);
    if (original) original(self, method);
    // Do not undo legitimate game changes to this field during FireOneShot.
    // Restore only when the temporary test value is still present.
    if (patched && OGSIsWritableMappedSlot(field)) {
        uint32_t expected = trialBits;
        __atomic_compare_exchange_n((uint32_t *)field, &expected, originalBits,
                                    false, __ATOMIC_ACQ_REL,
                                    __ATOMIC_ACQUIRE);
    }
}
// fps 3.4.0 ARM64 verified by disassembling 0x01381B50:
//   weapon = self->descriptor (+0xA8), weaponType at weapon+0x24;
//   weaponType 4 uses signed int32 at self+0x10C;
//   other weapon types use int32 at self+0x108;
//   selected range converts to float before the raycast/hit logic.
// No network or damage values are forged. This tests only the native
// client-side cast length in a closed, hidden room where we are local host.
static void hook_KnifeShoot29(void *self, Vector3 origin, Vector3 direction,
                              const void *method) {
    __atomic_fetch_add(&gKnife29Calls, 1u, __ATOMIC_RELAXED);
    uintptr_t slot = (uintptr_t)self + 0x10Cu;
    int32_t oldRange = 0;
    int32_t testRange = 0;
    bool changed = false;
    uint32_t mode = __atomic_load_n(&gKnife29Mode, __ATOMIC_ACQUIRE);
    if (self && mode != 0u) {
        uintptr_t room = 0, expectedRoom = 0, descriptor = 0;
        int32_t actor = 0, master = 0, expectedActor = 0, weaponType = 0;
        bool open = true, visible = true;
        os_unfair_lock_lock(&gStateLock);
        expectedRoom = gKnife29Room;
        expectedActor = gKnife29Actor;
        os_unfair_lock_unlock(&gStateLock);
        const bool privateOwned = expectedRoom != 0 && expectedActor > 0 &&
            OGSReadAutoRoom(&room, &actor, &master) &&
            room == expectedRoom && actor == expectedActor &&
            OGSReadRoomPrivacy(room, &open, &visible) && !open && !visible;
        if (!privateOwned) {
            // Automatically stop if room privacy, master or actor changes.
            __atomic_store_n(&gKnife29Mode, 0u, __ATOMIC_RELEASE);
            __atomic_fetch_add(&gKnife29RoomRejected, 1u, __ATOMIC_RELAXED);
        } else if (OGSReadMemory((uintptr_t)self + 0xA8u, &descriptor, sizeof(descriptor)) &&
                   descriptor >= 0x100000000ULL &&
                   OGSReadMemory(descriptor + 0x24u, &weaponType, sizeof(weaponType)) &&
                   weaponType == 4) {
            __atomic_fetch_add(&gKnife29KnifeCalls, 1u, __ATOMIC_RELAXED);
            if (OGSReadMemory(slot, &oldRange, sizeof(oldRange)) &&
                oldRange >= 1 && oldRange <= 200 &&
                OGSIsWritableMappedSlot((uintptr_t)self + 0x108u)) {
                int64_t candidate = (int64_t)oldRange * (mode == 1u ? 10 : 30);
                testRange = (int32_t)(candidate > 2000 ? 2000 : candidate);
                if (testRange > oldRange) {
                    int32_t expected = oldRange;
                    changed = __atomic_compare_exchange_n((int32_t *)slot,
                        &expected, testRange, false, __ATOMIC_ACQ_REL,
                        __ATOMIC_ACQUIRE);
                    if (changed) {
                        __atomic_store_n(&gKnife29LastBaseRange, oldRange,
                                         __ATOMIC_RELEASE);
                        __atomic_store_n(&gKnife29LastTrialRange, testRange,
                                         __ATOMIC_RELEASE);
                        __atomic_fetch_add(&gKnife29Changed, 1u,
                                           __ATOMIC_RELAXED);
                    }
                }
            } else {
                __atomic_fetch_add(&gKnife29InvalidRange, 1u, __ATOMIC_RELAXED);
            }
        }
    }
    KnifeShoot29Fn original = __atomic_load_n(&orig_KnifeShoot29, __ATOMIC_ACQUIRE);
    if (original) original(self, origin, direction, method);
    // Restore only if the game has not changed the test field meanwhile.
    if (changed && OGSIsWritableMappedSlot((uintptr_t)self + 0x108u)) {
        int32_t expected = testRange;
        if (__atomic_compare_exchange_n((int32_t *)slot,
            &expected, oldRange, false, __ATOMIC_ACQ_REL, __ATOMIC_ACQUIRE))
            __atomic_fetch_add(&gKnife29Restored, 1u, __ATOMIC_RELAXED);
    }
}
// OGS32: Fire2 entry is kept as PASSIVE diagnostic only.
// OGS31 measured three GrenadeShootm calls but zero Fire2 calls.
// Do not adjust ammunition in a callback that does not run in this game path.
static void hook_OGSGrenadeFire2(void *self, const void *method) {
    __atomic_fetch_add(&gOGSGrenade31Fire2Calls, 1u, __ATOMIC_RELAXED);
    OGSWeaponZeroFn original = __atomic_load_n(&orig_OGSGrenadeFire2,
                                               __ATOMIC_ACQUIRE);
    if (original) original(self, method);
}

// OGS32 local grenade restock test. The original throw is ALWAYS called.
// GrenadeShootm (MD30435/MI27848/RVA 0x01381160) is confirmed executing.
// FPSWeapon descriptor at +0xA8; weapon type at descriptor+0x24 (type=5);
// PlayerNetwork at +0xD8; local weapon bulletsLeft=int32 at +0x12C.
// Only touch verified local grenade weapon with sane ammo; no room gate.
// No fabricated damage, grenade spawns, Photon events or rapid-fire timers.
// Backing store at self+0x128 is pointer-aligned and covers the int32
// ammo field at +0x12C. OGSIsWritableMappedSlot rejects unaligned 0x12C.
static void hook_OGSGrenadeShoot(void *self, const void *method) {
    __atomic_fetch_add(&gOGSGrenade31ThrowCalls, 1u, __ATOMIC_RELAXED);
    bool eligible = false;
    bool localGrenadeObserved = false;
    bool beforeRead = false;
    uintptr_t ammoSlot = (uintptr_t)self + 0x12Cu;
    int32_t before = -1;
    int32_t inventorySlotsBefore = -1, selectedGrenadeBefore = -1;
    if (self && __atomic_load_n(&gOGSGrenade31Enabled, __ATOMIC_ACQUIRE)) {
        // Never turn off the user's toggle when joining/leaving rooms or
        // when the network/roster cache lags behind the Unity game loop.
        // Only the verified grenade instance and local ammo are touched.
        __atomic_fetch_add(&gOGSGrenade33ThrowsWhenArmed, 1u, __ATOMIC_RELAXED);
        uintptr_t descriptor = 0, owner = 0;
        int32_t type = -1;
        if (!OGSReadMemory((uintptr_t)self + 0xA8u, &descriptor,
                           sizeof(descriptor)) ||
            descriptor < 0x100000000ULL ||
            !OGSReadMemory(descriptor + 0x24u, &type, sizeof(type)) ||
            type != 5) {
            __atomic_fetch_add(&gOGSGrenade32NotType5, 1u, __ATOMIC_RELAXED);
        } else {
            __atomic_fetch_add(&gOGSGrenade31Type5Calls, 1u, __ATOMIC_RELAXED);
            bool verified = false;
            bool mine = OGSReadMemory((uintptr_t)self + 0xD8u, &owner,
                                       sizeof(owner)) &&
                owner >= 0x100000000ULL &&
                OGSIsDamageToLocalPlayer((void *)owner, &verified);
            if (!mine || !verified) {
                __atomic_fetch_add(&gOGSGrenade31LocalOwnerRejects, 1u,
                                   __ATOMIC_RELAXED);
            } else {
                localGrenadeObserved = true;
                if (OGSReadGrenadeSelectionProbe(self, &inventorySlotsBefore,
                                                 &selectedGrenadeBefore)) {
                    __atomic_fetch_add(&gOGSGrenade39InventoryReads, 1u,
                                       __ATOMIC_RELAXED);
                    __atomic_store_n(&gOGSGrenade39SlotsBefore,
                                     inventorySlotsBefore, __ATOMIC_RELAXED);
                    __atomic_store_n(&gOGSGrenade39SelectedBefore,
                                     selectedGrenadeBefore, __ATOMIC_RELAXED);
                } else {
                    __atomic_fetch_add(&gOGSGrenade39InventoryReadFailures,
                                       1u, __ATOMIC_RELAXED);
                }
                __atomic_fetch_add(&gOGSGrenade35LocalPhaseSamples, 1u,
                                   __ATOMIC_RELAXED);
                int32_t adjacent = INT32_MIN;
                if (OGSReadMemory((uintptr_t)self + 0x130u,
                                  &adjacent, sizeof(adjacent))) {
                    __atomic_store_n(&gOGSGrenade35BeforeAdjacent, adjacent,
                                     __ATOMIC_RELAXED);
                } else {
                    __atomic_fetch_add(&gOGSGrenade35AdjacentReadFail, 1u,
                                       __ATOMIC_RELAXED);
                }
                beforeRead = OGSReadMemory(ammoSlot, &before, sizeof(before));
                if (beforeRead) {
                    __atomic_store_n(&gOGSGrenade34LastRawAmmo, before,
                                     __ATOMIC_RELAXED);
                    if (before == -1)
                        __atomic_fetch_add(&gOGSGrenade34AmmoMinusOne, 1u,
                                           __ATOMIC_RELAXED);
                }
                bool rangeOk = beforeRead && before >= -1 && before <= 64;
                // Map probe uses aligned 8-byte backing word at +0x128;
                // actual 32-bit ammo is at +0x12C. No invalid-pointer writes.
                bool writable = rangeOk &&
                    OGSIsWritableMappedSlot((uintptr_t)self + 0x128u);
                if (!beforeRead) {
                    __atomic_fetch_add(&gOGSGrenade34AmmoReadFailed, 1u,
                                       __ATOMIC_RELAXED);
                } else if (!rangeOk) {
                    __atomic_fetch_add(&gOGSGrenade34AmmoOutOfRange, 1u,
                                       __ATOMIC_RELAXED);
                } else if (!writable) {
                    __atomic_fetch_add(&gOGSGrenade34AmmoNotWritable, 1u,
                                       __ATOMIC_RELAXED);
                } else {
                    eligible = true;
                    __atomic_fetch_add(&gOGSGrenade34Eligible, 1u,
                                       __ATOMIC_RELAXED);
                    __atomic_store_n(&gOGSGrenade31LastBefore, before,
                                     __ATOMIC_RELAXED);
                    __atomic_fetch_add(&gOGSGrenade32ThrowValidated, 1u,
                                       __ATOMIC_RELAXED);
                    // FireOneShot can decrement bulletsLeft before this
                    // callback; -1 is a plausible one-past-zero sentinel.
                    // Only restore a *small* local reserve when it is low.
                    if (before < 2) {
                        int32_t expected = before;
                        if (__atomic_compare_exchange_n((int32_t *)ammoSlot,
                             &expected, 2, false, __ATOMIC_ACQ_REL,
                             __ATOMIC_ACQUIRE)) {
                            __atomic_fetch_add(&gOGSGrenade32Preloaded, 1u,
                                               __ATOMIC_RELAXED);
                            __atomic_fetch_add(&gOGSGrenade31Replenished, 1u,
                                               __ATOMIC_RELAXED);
                        } else {
                            __atomic_fetch_add(&gOGSGrenade32PreWriteErrors, 1u,
                                               __ATOMIC_RELAXED);
                        }
                    }
                }
                if (!eligible) {
                    __atomic_fetch_add(&gOGSGrenade31InvalidCount, 1u,
                                       __ATOMIC_RELAXED);
                }
            }
        }
    }
    OGSWeaponZeroFn original = __atomic_load_n(&orig_OGSGrenadeShoot,
                                               __ATOMIC_ACQUIRE);
    if (original) original(self, method);
    else __atomic_fetch_add(&gOGSGrenade35MissingOriginal, 1u,
                            __ATOMIC_RELAXED);
    // The original may be the only code that reveals the true consumption
    // phase. Sample it even when the pre-call value was out of range.
    int32_t after = INT32_MIN;
    bool afterRead = false;
    if (localGrenadeObserved) {
        int32_t inventorySlotsAfter = -1, selectedGrenadeAfter = -1;
        if (OGSReadGrenadeSelectionProbe(self, &inventorySlotsAfter,
                                         &selectedGrenadeAfter)) {
            __atomic_store_n(&gOGSGrenade39SlotsAfter, inventorySlotsAfter,
                             __ATOMIC_RELAXED);
            __atomic_store_n(&gOGSGrenade39SelectedAfter,
                             selectedGrenadeAfter, __ATOMIC_RELAXED);
            if (selectedGrenadeBefore >= 0 &&
                selectedGrenadeBefore != selectedGrenadeAfter)
                __atomic_fetch_add(&gOGSGrenade39SelectionChanges,
                                   1u, __ATOMIC_RELAXED);
        } else {
            __atomic_fetch_add(&gOGSGrenade39InventoryReadFailures, 1u,
                               __ATOMIC_RELAXED);
        }
        afterRead = OGSReadMemory(ammoSlot, &after, sizeof(after));
        if (!afterRead) {
            __atomic_fetch_add(&gOGSGrenade34AfterReadFailed, 1u,
                               __ATOMIC_RELAXED);
        } else {
            __atomic_fetch_add(&gOGSGrenade35AfterReadOk, 1u,
                               __ATOMIC_RELAXED);
            __atomic_store_n(&gOGSGrenade34LastRawAfter, after,
                             __ATOMIC_RELAXED);
            if (beforeRead && before != after)
                __atomic_fetch_add(&gOGSGrenade35ChangedDuringOriginal, 1u,
                                   __ATOMIC_RELAXED);
        }
        int32_t adjacent = INT32_MIN;
        if (OGSReadMemory((uintptr_t)self + 0x130u,
                          &adjacent, sizeof(adjacent))) {
            __atomic_store_n(&gOGSGrenade35AfterAdjacent, adjacent,
                             __ATOMIC_RELAXED);
        } else {
            __atomic_fetch_add(&gOGSGrenade35AdjacentReadFail, 1u,
                               __ATOMIC_RELAXED);
        }
    }
    if (eligible && afterRead &&
        OGSIsWritableMappedSlot((uintptr_t)self + 0x128u)) {
            if (after >= -1 && after <= 64) {
                __atomic_store_n(&gOGSGrenade32LastAfterOriginal, after,
                                 __ATOMIC_RELAXED);
                __atomic_store_n(&gOGSGrenade31LastAfter, after,
                                 __ATOMIC_RELAXED);
                if (after <= 0) {
                    int32_t expected = after;
                    if (__atomic_compare_exchange_n((int32_t *)ammoSlot,
                        &expected, 1, false, __ATOMIC_RELEASE,
                        __ATOMIC_RELAXED)) {
                        __atomic_fetch_add(&gOGSGrenade32PostRestocked, 1u,
                                           __ATOMIC_RELAXED);
                        __atomic_fetch_add(&gOGSGrenade31Replenished, 1u,
                                           __ATOMIC_RELAXED);
                    }
                }
            } else {
                __atomic_fetch_add(&gOGSGrenade34AfterOutOfRange, 1u,
                                   __ATOMIC_RELAXED);
            }
    }
}

static void OGSBridgeIncomingDamage(void *self, void *values, int32_t killerID, const void *method) {
    __atomic_fetch_add(&gGodCallbacks, 1u, __ATOMIC_RELAXED);
    if (self && __atomic_load_n(&gOGS.godModeOn, __ATOMIC_ACQUIRE)) {
        bool verified = false;
        bool isLocalOwner = OGSIsDamageToLocalPlayer(self, &verified);
        if (verified && isLocalOwner && OGS46ShouldBlockSelfDamage(self)) {
            __atomic_fetch_add(&gGodLocalBypasses, 1u, __ATOMIC_RELAXED);
            return;
        }
        if (verified) __atomic_fetch_add(&gGodOtherPlayerPasses, 1u, __ATOMIC_RELAXED);
        else __atomic_fetch_add(&gGodUnverifiedPasses, 1u, __ATOMIC_RELAXED);
    }
    if (orig_DamageRemote) orig_DamageRemote(self, values, killerID, method);
}

static volatile uint64_t gOGSCashHookCalls = 0;
static volatile uint64_t gOGSChatHookCalls = 0;
static volatile uint64_t gOGSNetworkEvents = 0;
static volatile uint64_t gOGSMasterSwitchEvents = 0;
// Stage27: distinguish local LeaveRoom attempts, suppressed attempts,
// and separate Unity OnDisconnectedFromPhoton notifications.
static volatile uint32_t gOGSLeaveRoomHookEntries = 0;
static volatile uint32_t gOGSLeaveRoomBlocked = 0;
static volatile uint32_t gOGSLeaveRoomForwarded = 0;
static volatile uint32_t gOGSDemoLeaveEntries = 0;
static volatile uint32_t gOGSDemoLeaveBlocked = 0;
static volatile uint32_t gOGSDemoLeaveForwarded = 0;
static volatile uint32_t gOGSWorkerPhotonDisconnectNotices = 0;
static volatile uint32_t gOGSObservedRoomDisappearances = 0;
// Stage24: callback entries are NOT unique transfers. Index 5 = GameLogic.
static volatile uint64_t gOGSMasterReceiverEntries[6] = {0};
// Index 6=LeaveRoom, 7=disconnect, 8=ShootBullet, 9=FireOneShot.
static volatile uint32_t gOGSMasterCacheStatus[12] = {0};
static volatile uint32_t gOGSMasterCacheRounds = 0;
static volatile uint64_t gOGSMasterRepairFrameTicks = 0;
static volatile int32_t gOGSHostMonitorOn = 1;
// Photon network event diagnostics. Defined before hook_OnEvent uses them.
static volatile uint32_t gOGSEventCodes[256] = {0};
static volatile uint32_t gOGSEventCodeReadFailures = 0;
static volatile uint32_t gOGSLastEventCode = 0;
// Observations inside the already-active Photon event callback.
// These are not proof that an incoming packet requested the switch.
static volatile uint32_t gOGSInlineMasterObservations = 0;
static volatile uint32_t gOGSInlineMasterReadFailures = 0;
static volatile uint32_t gOGSInlineMasterTransitions = 0;
static volatile uint32_t gOGSInlineMasterChangeCode = 0;
static volatile int32_t gOGSInlineMasterFrom = 0;
static volatile int32_t gOGSInlineMasterTo = 0;
// Diagnostic-only bounded timeline of incoming codes (no packet payloads).
#define OGS_NET_TRAIL_CAPACITY 16
static uint8_t gOGSNetTrailCodes[OGS_NET_TRAIL_CAPACITY] = {0};
static double gOGSNetTrailTimes[OGS_NET_TRAIL_CAPACITY] = {0};
static uint64_t gOGSNetTrailWrites = 0;
static char gOGSLastTransitionEventTrail[192] = {0}; // guarded by gStateLock

// Stage 6: non-invasive pre/post callback snapshot. Pure Mach VM reads:
// no Photon methods, memory writes, or actor/room enumeration.
static int32_t OGSReadMasterForEventObservation(void) {
    uintptr_t typeSlot = OGSResolveRVA(RVA_PHOTON_NET_TYPEINFO);
    void *typeInfo = NULL, *fields = NULL, *netPeer = NULL;
    uintptr_t room = 0;
    int32_t actor = 0;
    if (!typeSlot ||
        !OGSReadPointer(typeSlot, &typeInfo) ||
        !OGSReadPointer((uintptr_t)typeInfo + 0xB8, &fields) ||
        !OGSReadPointer((uintptr_t)fields + 0x10, &netPeer) ||
        !OGSReadMemory((uintptr_t)netPeer + 0x158, &room, sizeof(room)) ||
        room < 0x100000000ULL ||
        !OGSReadMemory(room + 0x48, &actor, sizeof(actor)) ||
        actor <= 0 || actor >= 1000000) {
        return 0;
    }
    return actor;
}


/* Stage 13: one manual request, consumed on Photon callback.
 * Never reuse managed player pointers previously observed by UIKit. */
static void OGSProcessManualKickOnEvent(void) {
    if (!__atomic_load_n(&gOGSManualKickPending, __ATOMIC_ACQUIRE)) return;
    uintptr_t wantedRoom = 0;
    int32_t wantedActor = 0;
    double queuedAt = 0.;
    os_unfair_lock_lock(&gStateLock);
    if (__atomic_exchange_n(&gOGSManualKickPending, 0u, __ATOMIC_ACQ_REL)) {
        wantedRoom = gOGSManualKickRoom;
        wantedActor = gOGSManualKickActor;
        queuedAt = gOGSManualKickQueuedAt;
    }
    os_unfair_lock_unlock(&gStateLock);
    if (wantedRoom == 0 || wantedActor <= 0) return;
    if (CFAbsoluteTimeGetCurrent() - queuedAt > 12.) {
        __atomic_fetch_add(&gOGSManualKickExpired, 1u, __ATOMIC_RELAXED);
        return;
    }
    void *netPeer = OGSGetNetworkingPeerSafe();
    uintptr_t room = 0, others = 0, local = 0;
    int32_t me = 0, master = 0;
    if (!netPeer ||
        !OGSReadMemory((uintptr_t)netPeer + 0x158, &room, sizeof(room)) ||
        !OGSReadMemory((uintptr_t)netPeer + 0x160, &local, sizeof(local)) ||
        !OGSReadMemory((uintptr_t)netPeer + 0x1B0, &others, sizeof(others)) ||
        room != wantedRoom || others < 0x100000000ULL ||
        local < 0x100000000ULL ||
        !OGSReadMemory(local + 0x10, &me, sizeof(me)) ||
        !OGSReadMemory(room + 0x48, &master, sizeof(master)) ||
        master != me || me <= 0 || wantedActor == me) {
        __atomic_fetch_add(&gOGSManualKickRejected, 1u, __ATOMIC_RELAXED);
        return;
    }
    uintptr_t count = 0;
    if (!OGSReadMemory(others + 0x18, &count, sizeof(count)) ||
        count > OGS_MAX_PEERS) {
        __atomic_fetch_add(&gOGSManualKickRejected, 1u, __ATOMIC_RELAXED);
        return;
    }
    for (uintptr_t i = 0; i < count; ++i) {
        void *player = NULL;
        int32_t id = 0;
        if (!OGSReadPointer(others + 0x20 + i * sizeof(void *), &player) ||
            !OGSReadMemory((uintptr_t)player + 0x10, &id, sizeof(id)) ||
            id != wantedActor) continue;
        if (OGSKickPeerReal(player, false))
            __atomic_fetch_add(&gOGSManualKickSubmitted, 1u, __ATOMIC_RELAXED);
        else
            __atomic_fetch_add(&gOGSManualKickRejected, 1u, __ATOMIC_RELAXED);
        return;
    }
    __atomic_fetch_add(&gOGSManualKickRejected, 1u, __ATOMIC_RELAXED);
}

// Stage 19: reusable Unity/PUN-thread recovery state machine. A room read or
// local API result is NOT a confirmation of server-side MasterClient ownership.
// The existing shared token bucket remains the only authority for sending.
static void OGSProcessRecoveryOnPhotonCallback(uint32_t observedEventCode,
                                               int32_t masterBefore,
                                               int32_t masterAfter,
                                               bool viaUpdate) {
    // Sample BEFORE this dispatcher submits a new local recovery request.
    // This distinction is essential: the SDK may change local ownership
    // optimistically before the Photon server has accepted any transfer.
    uintptr_t observedRoom = 0;
    int32_t observedActor = 0, observedMaster = 0;
    bool snapshotOK = OGSReadAutoRoom(&observedRoom, &observedActor, &observedMaster);
    if (snapshotOK)
        OGSRecordHostLocalObservation(observedRoom, observedActor, observedMaster,
                                      observedEventCode, viaUpdate);
    // Auto recovery remains strictly opt-in, bound to the original room/actor.
    // Evaluate ownership with a fresh room-bound snapshot on every selected
    // Photon callback, including bounded Update probes during quiet periods.
    if (__atomic_load_n(&gOGSAutoEnabled, __ATOMIC_ACQUIRE)) {
        uintptr_t liveRoom = observedRoom;
        int32_t localID = observedActor, liveMaster = observedMaster;
        if (snapshotOK) {
            bool ready = false, wrongRoom = false;
            double currentTime = CFAbsoluteTimeGetCurrent();
            os_unfair_lock_lock(&gStateLock);
            if (__atomic_load_n(&gOGSAutoEnabled, __ATOMIC_ACQUIRE)) {
                wrongRoom = gOGSAutoRoom != liveRoom ||
                            gOGSAutoOwner != localID;
                if (!wrongRoom) {
                    // Verified ARM64 fps 3.4.0 NetworkingPeer.SetMasterClient
                    // invokes RaiseEvent(208) for master assignment. 253 is
                    // separately retained for room property update correlation.
                    bool masterChangeCode = observedEventCode == 208 ||
                                            observedEventCode == 253;
                    bool lostThisEvent = masterBefore == localID &&
                        masterAfter == liveMaster && masterAfter != localID &&
                        masterBefore != masterAfter && masterChangeCode;
                    // Stage 17: do not miss host loss if the exact 253
                    // transition fell outside our hooked callback. A later
                    // validated room-state read can still detect the loss.
                    bool lostSinceOwned = gOGSAutoSawOwnedMaster && liveMaster != localID;
                    if ((lostThisEvent || lostSinceOwned) &&
                        !__atomic_load_n(&gOGSAutoPendingLoss, __ATOMIC_RELAXED)) {
                        __atomic_store_n(&gOGSAutoPendingLoss, 1u, __ATOMIC_RELEASE);
                        gOGSAutoAttemptedPending = false;
                        if (gOGSAutoLastRequestAt > 0. &&
                            currentTime - gOGSAutoLastRequestAt < kOGSAutoCooldownSeconds) {
                            __atomic_fetch_add(&gOGSAutoCooldown, 1u, __ATOMIC_RELAXED);
                            __atomic_fetch_add(&gOGSAutoDeferredQueued, 1u, __ATOMIC_RELAXED);
                        }
                    }
                    if (liveMaster == localID) {
                        gOGSAutoSawOwnedMaster = true;
                        if (__atomic_exchange_n(&gOGSAutoPendingLoss, 0u, __ATOMIC_ACQ_REL))
                            __atomic_fetch_add(&gOGSAutoDeferredCancelled, 1u, __ATOMIC_RELAXED);
                        gOGSAutoAttemptedPending = false;
                    } else if (__atomic_load_n(&gOGSAutoPendingLoss, __ATOMIC_ACQUIRE)) {
                        // A confirmed local loss can trigger a response in
                        // this same Photon callback; only the shared bounded
                        // limiter decides when another request is permitted.
                        // The pending loss stays queued during token refill.
                        // An explicit manual request takes precedence on
                        // this callback, using the SAME bounded quota.
                        // Do not consume its slot and discard the tap.
                        if (!__atomic_load_n(&gOGSManualRecoveryPending, __ATOMIC_ACQUIRE) &&
                            OGSReserveMasterRequestLocked(liveRoom, localID, currentTime)) {
                            ready = true;
                            if (gOGSAutoAttemptedPending)
                                __atomic_fetch_add(&gOGSAutoRetriesWhileLost, 1u,
                                                   __ATOMIC_RELAXED);
                            gOGSAutoAttemptedPending = true;
                            if (!lostThisEvent)
                                __atomic_fetch_add(&gOGSAutoDeferredExecuted, 1u,
                                                   __ATOMIC_RELAXED);
                        }
                    }
                }
            }
            os_unfair_lock_unlock(&gStateLock);
            if (wrongRoom) OGSDisarmAutoRoom();
            if (ready && __atomic_load_n(&gOGSAutoEnabled, __ATOMIC_ACQUIRE)) {
                __atomic_fetch_add(&gOGSAutoAttempts, 1u, __ATOMIC_RELAXED);
                if (OGSRequestLocalMasterOnceOnEvent(liveRoom, localID))
                    __atomic_fetch_add(&gOGSAutoAccepted, 1u, __ATOMIC_RELAXED);
                else
                    __atomic_fetch_add(&gOGSAutoFailed, 1u, __ATOMIC_RELAXED);
            }
        } else {
            __atomic_fetch_add(&gOGSAutoGuarded, 1u, __ATOMIC_RELAXED);
        }
    }
    // One manual request uses the same bounded quota as auto.
    // A user tap takes precedence over auto in this callback, but cannot
    // override any cooldown, room validity check or request budget.
    if (__atomic_load_n(&gOGSManualRecoveryPending, __ATOMIC_ACQUIRE)) {
        uintptr_t liveRoom = observedRoom;
        int32_t localID = observedActor, liveMaster = observedMaster;
        bool readable = snapshotOK;
        bool permitted = false;
        double checkedAt = CFAbsoluteTimeGetCurrent();
        os_unfair_lock_lock(&gStateLock);
        if (__atomic_load_n(&gOGSManualRecoveryPending, __ATOMIC_ACQUIRE)) {
            double age = checkedAt - gOGSManualRecoveryQueuedAt;
            if (gOGSManualRecoveryQueuedAt <= 0. || age > 12.0) {
                __atomic_store_n(&gOGSManualRecoveryPending, 0u, __ATOMIC_RELEASE);
                __atomic_fetch_add(&gOGSManualRecoveryExpired, 1u, __ATOMIC_RELAXED);
            } else if (readable &&
                       (liveRoom != gOGSManualRecoveryRoom ||
                        localID != gOGSManualRecoveryActor ||
                        liveMaster == localID)) {
                // Do not reuse a tap after switching rooms or actor IDs.
                // Local ownership is only an observation, not server proof.
                __atomic_store_n(&gOGSManualRecoveryPending, 0u, __ATOMIC_RELEASE);
                __atomic_fetch_add(&gOGSManualRecoverySkipped, 1u, __ATOMIC_RELAXED);
            } else if (readable &&
                       OGSReserveMasterRequestLocked(liveRoom, localID, checkedAt)) {
                __atomic_store_n(&gOGSManualRecoveryPending, 0u, __ATOMIC_RELEASE);
                permitted = true;
            } else if (!gOGSManualRecoveryDeferredCounted) {
                gOGSManualRecoveryDeferredCounted = true;
                __atomic_fetch_add(&gOGSManualRecoveryDeferred, 1u, __ATOMIC_RELAXED);
            }
        }
        os_unfair_lock_unlock(&gStateLock);
        if (permitted) {
            __atomic_fetch_add(&gOGSManualRecoveryAttempts, 1u, __ATOMIC_RELAXED);
            if (OGSRequestLocalMasterOnceOnEvent(liveRoom, localID))
                __atomic_fetch_add(&gOGSManualRecoveryAccepted, 1u, __ATOMIC_RELAXED);
            else
                __atomic_fetch_add(&gOGSManualRecoveryFailed, 1u, __ATOMIC_RELAXED);
        }
    }
}

static void OGSRepairMasterReceiverCaches(void);
static void OGSRepairQuickChatCache(void);
static void OGS63RepairArchiveCache(void);
static bool OGSIsExecutableGameAddress(uintptr_t addr);

// PhotonPlayer.set_NickName (MD31598/MI28961, fps 3.4.0 RVA 0x13D753C).
// Never access other players, forge a Photon property event or call from UIKit.
static void OGSProcessSelfNicknameOnPhotonThread(void) {
    NSString *requested = nil;
    OGSNameAction action = OGSNameManual;
    uintptr_t boundRoom = 0;
    int32_t boundActor = 0;
    os_unfair_lock_lock(&gStateLock);
    if (gOGSSelfNicknamePending) {
        requested = gOGSSelfNicknamePending;
        gOGSSelfNicknamePending = nil;
        boundRoom = gOGSSelfNicknameRoom;
        boundActor = gOGSSelfNicknameActor;
        action = gOGSNamePendingAction;
        gOGSNamePendingAction = OGSNameManual;
    }
    os_unfair_lock_unlock(&gStateLock);
    if (!requested) return;

    uintptr_t room = 0;
    int32_t actor = 0, master = 0;
    if (!OGSReadAutoRoom(&room, &actor, &master) ||
        room != boundRoom || actor != boundActor || actor <= 0) {
        __atomic_fetch_add(&gOGSSelfNicknameRejected, 1u, __ATOMIC_RELAXED);
        return;
    }

    // Reject a mismatched game build or a callback slot modified by other
    // code. There is no speculative call to an unverified function pointer.
    const uintptr_t setter = OGSResolveRVA(0x013D753Cu);
    const uintptr_t setterSlot = OGSResolveRVA(0x02390D08u);
    uintptr_t observed = 0;
    const uintptr_t localGetter = OGSResolveRVA(gOffsets.rvaGetLocalPlayer);
    const uintptr_t nameGetter = OGSResolveRVA(gOffsets.rvaPlayerGetName);
    if (!setter || !setterSlot || !localGetter || !nameGetter ||
        !OGSReadMemory(setterSlot, &observed, sizeof(observed)) ||
        observed != setter || !OGSIsExecutableGameAddress(setter)) {
        __atomic_fetch_add(&gOGSSelfNicknameFailed, 1u, __ATOMIC_RELAXED);
        return;
    }

    void *localPlayer = ((Object0Fn)localGetter)(NULL);
    void *klass = NULL;
    int32_t confirmedActor = 0;
    if (!localPlayer ||
        !OGSReadPointer((uintptr_t)localPlayer, &klass) ||
        !OGSReadMemory((uintptr_t)localPlayer + 0x10u,
                       &confirmedActor, sizeof(confirmedActor)) ||
        confirmedActor != actor) {
        __atomic_fetch_add(&gOGSSelfNicknameRejected, 1u, __ATOMIC_RELAXED);
        return;
    }
    NSString *beforePair = nil;
    if (action == OGSNamePair) {
        beforePair = OGSReadIl2CppString(((PlayerGetNameFn)nameGetter)(localPlayer, NULL));
        if (!beforePair.length) {
            __atomic_fetch_add(&gOGSSelfNicknameFailed, 1u, __ATOMIC_RELAXED);
            return;
        }
    }
    void *managed = OGSManagedStringFromNSString(requested);
    if (!managed) {
        __atomic_fetch_add(&gOGSSelfNicknameFailed, 1u, __ATOMIC_RELAXED);
        return;
    }
    typedef void (*SetSelfNickFn)(void *, void *, const void *);
    ((SetSelfNickFn)setter)(localPlayer, managed, NULL);

    void *localName = ((PlayerGetNameFn)nameGetter)(localPlayer, NULL);
    NSString *readBack = OGSReadIl2CppString(localName);
    if (readBack && [readBack isEqualToString:requested]) {
        os_unfair_lock_lock(&gStateLock);
        if (action == OGSNamePair &&
            (!gOGSNameBeforePair || gOGSNameBeforePairRoom != room ||
             gOGSNameBeforePairActor != actor)) {
            gOGSNameBeforePair = [beforePair copy];
            gOGSNameBeforePairRoom = room;
            gOGSNameBeforePairActor = actor;
        } else if (action == OGSNameRestore &&
                   gOGSNameBeforePairRoom == room && gOGSNameBeforePairActor == actor) {
            gOGSNameBeforePair = nil;
            gOGSNameBeforePairRoom = 0;
            gOGSNameBeforePairActor = 0;
        }
        os_unfair_lock_unlock(&gStateLock);
        __atomic_fetch_add(&gOGSSelfNicknameLocalApplied, 1u, __ATOMIC_RELAXED);
    } else
        __atomic_fetch_add(&gOGSSelfNicknameFailed, 1u, __ATOMIC_RELAXED);
    // Read-back is local only; server acceptance is intentionally not claimed.
}

// Room.get_PlayerCount (MD31705, MI29299, RVA 0x013ED320) obtains the
// actual Photon player-list count; RoomInfo's backing cache at +0x50 does
// not. This may only be called from a Photon/Unity callback, not from UIKit.
static bool OGSReadLiveRoomPlayerCountOnPhotonThread(uintptr_t room,
                                                     int32_t *outCount) {
    if (!outCount || room < 0x100000000ULL) return false;
    uintptr_t getter = OGSResolveRVA(kOGSRoomGetPlayerCountEntry);
    uintptr_t slot = OGSResolveRVA(kOGSRoomGetPlayerCountSlot);
    uintptr_t observed = 0;
    if (!getter || !slot ||
        !OGSReadMemory(slot, &observed, sizeof(observed)) ||
        observed != getter || !OGSIsExecutableGameAddress(getter)) {
        __atomic_store_n(&gOGSRoomRosterGetterVerified, 0u, __ATOMIC_RELEASE);
        __atomic_fetch_add(&gOGSRoomRosterGetterFailures, 1u, __ATOMIC_RELAXED);
        return false;
    }
    __atomic_store_n(&gOGSRoomRosterGetterVerified, 1u, __ATOMIC_RELEASE);
    typedef int32_t (*RoomGetPlayerCountFn)(void *, const void *);
    int32_t actual = ((RoomGetPlayerCountFn)getter)((void *)room, NULL);
    if (actual < 1 || actual > 255) {
        __atomic_fetch_add(&gOGSRoomRosterGetterFailures, 1u, __ATOMIC_RELAXED);
        return false;
    }
    *outCount = actual;
    return true;
}

static void OGSObserveRoomRosterOnPhotonThread(void) {
    double now = CFAbsoluteTimeGetCurrent();
    if (gOGSRoomRosterLastPollAt > 0. &&
        now - gOGSRoomRosterLastPollAt < 0.5) return;
    gOGSRoomRosterLastPollAt = now;
    uintptr_t room = 0;
    int32_t actor = 0, master = 0, actualCount = 0;
    if (OGSReadAutoRoom(&room, &actor, &master) && actor > 0 &&
        OGSReadLiveRoomPlayerCountOnPhotonThread(room, &actualCount)) {
        __atomic_store_n(&gOGSRoomRosterObservedCount, actualCount,
                         __ATOMIC_RELEASE);
        __atomic_store_n(&gOGSRoomRosterObservedRoom, room,
                         __ATOMIC_RELEASE);
    } else {
        __atomic_store_n(&gOGSRoomRosterObservedRoom, (uintptr_t)0,
                         __ATOMIC_RELEASE);
        __atomic_store_n(&gOGSRoomRosterObservedCount, 0,
                         __ATOMIC_RELEASE);
    }
}

// Execute one explicitly requested room-capacity change on Photon Update.
// Never write room memory directly or mutate other players' state. This uses
// the game's own verified Room.set_MaxPlayers property setter.
static void OGSProcessRoomCapacityOnPhotonThread(void) {
    uint8_t target = 0;
    uint8_t expectedBefore = 0;
    uintptr_t boundRoom = 0;
    int32_t boundActor = 0;
    os_unfair_lock_lock(&gStateLock);
    if (__atomic_load_n(&gOGSRoomCapacityPending, __ATOMIC_ACQUIRE)) {
        target = gOGSRoomCapacityTarget;
        expectedBefore = gOGSRoomCapacityExpectedBefore;
        boundRoom = gOGSRoomCapacityBoundRoom;
        boundActor = gOGSRoomCapacityBoundActor;
        __atomic_store_n(&gOGSRoomCapacityPending, 0u, __ATOMIC_RELEASE);
    }
    os_unfair_lock_unlock(&gStateLock);
    if (!target) return;

    uintptr_t room = 0;
    int32_t actor = 0, master = 0, playerCount = 0;
    uint8_t current = 0;
    if (!OGSReadAutoRoom(&room, &actor, &master) ||
        room != boundRoom || actor != boundActor || actor != master ||
        !OGSReadMemory(room + 0x20u, &current, sizeof(current)) ||
        !OGSReadLiveRoomPlayerCountOnPhotonThread(room, &playerCount) ||
        current < 1 || current > 32 ||
        playerCount > current ||
        target < 2 || target > 32 || target == current ||
        current != expectedBefore) {
        __atomic_fetch_add(&gOGSRoomCapacityRejected, 1u, __ATOMIC_RELAXED);
        return;
    }
    __atomic_store_n(&gOGSRoomCapacityLastBefore, current, __ATOMIC_RELAXED);
    __atomic_store_n(&gOGSRoomCapacityLastTarget, target, __ATOMIC_RELAXED);
    __atomic_store_n(&gOGSRoomCapacityLastOccupancy, playerCount,
                     __ATOMIC_RELAXED);
    // A capacity below the number of occupants can leave existing clients in
    // a contradictory state. The setter is not called for such a request.
    if ((int32_t)target < playerCount) {
        __atomic_fetch_add(&gOGSRoomCapacityBelowOccupancy, 1u,
                           __ATOMIC_RELAXED);
        __atomic_fetch_add(&gOGSRoomCapacityRejected, 1u, __ATOMIC_RELAXED);
        return;
    }

    uintptr_t entry = OGSResolveRVA(kOGSRoomSetMaxPlayersEntry);
    uintptr_t slot = OGSResolveRVA(kOGSRoomSetMaxPlayersSlot);
    uintptr_t observed = 0;
    if (!entry || !slot || !OGSReadMemory(slot, &observed, sizeof(observed)) ||
        observed != entry || !OGSIsExecutableGameAddress(entry)) {
        __atomic_fetch_add(&gOGSRoomCapacityFailed, 1u, __ATOMIC_RELAXED);
        return;
    }
    typedef void (*RoomSetMaxPlayersFn)(void *, int32_t, const void *);
    __atomic_fetch_add(&gOGSRoomCapacityAttempted, 1u, __ATOMIC_RELAXED);
    // Track network replies near the call, without attributing unrelated
    // Op252 or Event253 responses to this request.
    os_unfair_lock_lock(&gStateLock);
    gOGSRoomCapacitySignalRoom = room;
    gOGSRoomCapacitySignalTime = CFAbsoluteTimeGetCurrent();
    os_unfair_lock_unlock(&gStateLock);
    ((RoomSetMaxPlayersFn)entry)((void *)room, (int32_t)target, NULL);

    uint8_t after = 0;
    if (!OGSReadMemory(room + 0x20u, &after, sizeof(after))) {
        __atomic_fetch_add(&gOGSRoomCapacityFailed, 1u, __ATOMIC_RELAXED);
        return;
    }
    __atomic_store_n(&gOGSRoomCapacityLastAfter, after, __ATOMIC_RELAXED);
    if (after == target)
        __atomic_fetch_add(&gOGSRoomCapacityLocalApplied, 1u, __ATOMIC_RELAXED);
    else
        __atomic_fetch_add(&gOGSRoomCapacityFailed, 1u, __ATOMIC_RELAXED);
    // Local room write-back is not server acknowledgement. Confirm with
    // a second account, a second player's reported MaxPlayers, and joins.
}

namespace ogs46 { static void originalClientTeamPhotonTick(); static void originalClientTeamObserveEvent(void *); static void training51PhotonTick(); }
static void OGSProcessHostHandoffOnPhotonThread(void);

// OGS67: extend only PUN Classic's existing BackgroundTimeout setting.
// fps 3.4.0 native constructor initializes this float to 60 seconds;
// OnApplicationPause and FallbackSendAckThread both read it.
// This does not defeat iOS suspension, create a background service,
// suppress disconnects, send extra packets, or change room/server TTL.
static volatile uint32_t gOGS67BackgroundTimeoutStatus = 0; // 0 pending, 1 applied, 2 already set, 3 different configuration, 4 signature mismatch
static volatile uint32_t gOGS67BackgroundTimeoutSeconds = 0;
static volatile uint32_t gOGS67BackgroundTrips = 0;
static volatile uint32_t gOGS67ResumeSameRoom = 0;
static volatile uint32_t gOGS67ResumeUnconfirmed = 0;
static uintptr_t gOGS67BackgroundRoom = 0; // UIKit main queue only
static int32_t gOGS67BackgroundActor = 0;

static void OGS67ConfigureBackgroundTimeoutOnPhotonThread(void) {
    if (__atomic_load_n(&gOGS67BackgroundTimeoutStatus, __ATOMIC_ACQUIRE)) return;
    uintptr_t room = 0;
    int32_t actor = 0, master = 0;
    if (!OGSReadAutoRoom(&room, &actor, &master)) return;

    // Validate the exact shipped instructions, not just a guessed field.
    const uint32_t expectedPause[] = {0xf9405c08u, 0xbd409100u};
    const uint32_t expectedFallback[] = {0xf9405c08u, 0xbd409100u};
    const uint32_t expectedCtor[] = {0x52a84e09u, 0xb9009109u};
    uint32_t pause[2] = {}, fallback[2] = {}, ctor[2] = {};
    if (!OGSReadMemory(OGSResolveRVA(0x013C8248u), pause, sizeof(pause)) ||
        !OGSReadMemory(OGSResolveRVA(0x013C8908u), fallback, sizeof(fallback)) ||
        !OGSReadMemory(OGSResolveRVA(0x013CD1ECu), ctor, sizeof(ctor))) return;
    if (memcmp(pause, expectedPause, sizeof(pause)) ||
        memcmp(fallback, expectedFallback, sizeof(fallback)) ||
        memcmp(ctor, expectedCtor, sizeof(ctor))) {
        __atomic_store_n(&gOGS67BackgroundTimeoutStatus, 4u, __ATOMIC_RELEASE);
        return;
    }
    void *type = nullptr, *fields = nullptr, *peer = nullptr;
    if (!OGSReadPointer(OGSResolveRVA(RVA_PHOTON_NET_TYPEINFO), &type) ||
        !OGSReadPointer((uintptr_t)type + 0xB8u, &fields) ||
        !OGSReadPointer((uintptr_t)fields + 0x10u, &peer) ||
        peer != OGSGetNetworkingPeerSafe()) return;
    uintptr_t address = (uintptr_t)fields + 0x90u;
    uint32_t observed = 0;
    if (!OGSReadMemory(address, &observed, sizeof(observed)) ||
        !OGSIsWritableMappedSlot(address)) return;
    const float defaultSeconds = 60.0f, requestedSeconds = 300.0f;
    uint32_t stock = 0, target = 0;
    memcpy(&stock, &defaultSeconds, sizeof(stock));
    memcpy(&target, &requestedSeconds, sizeof(target));
    if (observed == target) {
        __atomic_store_n(&gOGS67BackgroundTimeoutSeconds, 300u, __ATOMIC_RELAXED);
        __atomic_store_n(&gOGS67BackgroundTimeoutStatus, 2u, __ATOMIC_RELEASE);
        return;
    }
    // Respect an unknown or explicitly different configuration.
    if (observed != stock) {
        __atomic_store_n(&gOGS67BackgroundTimeoutStatus, 3u, __ATOMIC_RELEASE);
        return;
    }
    uintptr_t afterRoom = 0; int32_t afterActor = 0, afterMaster = 0;
    if (!OGSReadAutoRoom(&afterRoom, &afterActor, &afterMaster) ||
        afterRoom != room || afterActor != actor) return;
    uint32_t prior = stock;
    if (!__atomic_compare_exchange_n((uint32_t *)address, &prior, target, false,
                                     __ATOMIC_ACQ_REL, __ATOMIC_ACQUIRE)) return;
    uint32_t readBack = 0;
    if (OGSReadMemory(address, &readBack, sizeof(readBack)) && readBack == target) {
        __atomic_store_n(&gOGS67BackgroundTimeoutSeconds, 300u, __ATOMIC_RELAXED);
        __atomic_store_n(&gOGS67BackgroundTimeoutStatus, 1u, __ATOMIC_RELEASE);
    }
}

// Executed on the game's Unity/PUN Update thread, never from the UIKit
// menu timer. Makes standalone room privacy possible with zero other players.
static void hook_PhotonHandlerUpdate(void *self, void *method) {
    // Count entry before the original to distinguish hook reachability
    // from a non-returning/exceptional original managed call.
    __atomic_fetch_add(&gOGSPhotonHandlerUpdateCalls, 1ULL, __ATOMIC_RELAXED);
    if (orig_PhotonHandlerUpdate)
        orig_PhotonHandlerUpdate(self, method);
    __atomic_fetch_add(&gOGSPhotonHandlerUpdateExitCalls, 1ULL, __ATOMIC_RELAXED);
    // Late-loaded scene classes may not exist during the first installation.
    // Repair only once per ~120 reached Update frames, never on each frame.
    uint64_t repairFrame = __atomic_add_fetch(&gOGSMasterRepairFrameTicks,
                                               1ULL, __ATOMIC_RELAXED);
    if (repairFrame == 1ULL || repairFrame % 120ULL == 0ULL) {
        OGSRepairMasterReceiverCaches();
        OGSRepairQuickChatCache();
        OGS63RepairArchiveCache();
        OGS67ConfigureBackgroundTimeoutOnPhotonThread();
    }
    // Both callbacks may run on the same frame. Pending actions are atomically
    // consumed only once; kick executes before optional room close.
    if (__atomic_load_n(&gOGSManualKickPending, __ATOMIC_ACQUIRE))
        OGSProcessManualKickOnEvent();
    OGSProcessClosedGuardOnPhotonCallback();
    OGSObserveRoomRosterOnPhotonThread();
    if (__atomic_load_n(&gOGSPrivacyPending, __ATOMIC_ACQUIRE))
        OGSProcessRoomPrivacyOnEvent();
    OGSProcessSelfNicknameOnPhotonThread();
    OGSProcessRoomCapacityOnPhotonThread();
    OGS59DispatchQuickClockOnPhotonThread();
    OGS56ProcessRoundExtensionOnPhotonThread();
    OGS56ObserveRoundExtensionOnPhotonThread();
    OGS57RatePhotonTick();
    OGSProcessHostHandoffOnPhotonThread();
    // Original-client team changes are Photon player-property operations.
    // Do not strand queued requests behind an inactive RoomController.Update.
    ogs46::originalClientTeamPhotonTick();
    ogs46::training51PhotonTick();

    // Fast-path for verified MasterClient callback notifications and manual
    // recovery taps: sample fresh Photon state on this frame, not after the
    // normal 120ms fallback. Neither path bypasses the shared request quota.
    // Coalescing prevents six Unity callbacks for one transfer from causing
    // six property-change submissions.
    if (__atomic_load_n(&gOGSAutoEnabled, __ATOMIC_ACQUIRE) ||
        __atomic_load_n(&gOGSManualRecoveryPending, __ATOMIC_ACQUIRE)) {
        bool due = false;
        uint32_t wake = __atomic_exchange_n(&gOGSHostSwitchWakePending, 0u,
                                             __ATOMIC_ACQ_REL);
        double tick = CFAbsoluteTimeGetCurrent();
        os_unfair_lock_lock(&gStateLock);
        if (wake || gOGSRecoveryLastUpdateProbeAt <= 0. ||
            tick - gOGSRecoveryLastUpdateProbeAt >= 0.12) {
            gOGSRecoveryLastUpdateProbeAt = tick;
            due = true;
        }
        os_unfair_lock_unlock(&gStateLock);
        if (due) {
            if (wake)
                __atomic_fetch_add(&gOGSHostSwitchFastProbes, 1ULL,
                                   __ATOMIC_RELAXED);
            __atomic_fetch_add(&gOGSRecoveryUpdateProbes, 1u, __ATOMIC_RELAXED);
            OGSProcessRecoveryOnPhotonCallback(0u, 0, 0, true);
        }
    }
}

// Read-only response telemetry. OpCode 252 can represent MANY room-property
// updates; it must NOT be attributed to a SetMasterClient request on its own.
static void hook_OnOperationResponse(void *self, void *response, void *method) {
    __atomic_fetch_add(&gOGSResponseEntryCalls, 1ULL, __ATOMIC_RELAXED);
    if (response) {
        uint8_t opCode = 0;
        if (OGSReadMemory((uintptr_t)response + 0x10, &opCode, sizeof(opCode)) &&
            opCode == 252) {
            int16_t returnCode = 0;
            __atomic_fetch_add(&gOGSSetProps252Replies, 1ULL, __ATOMIC_RELAXED);
            if (OGSReadMemory((uintptr_t)response + 0x12, &returnCode, sizeof(returnCode))) {
                __atomic_store_n(&gOGSSetProps252LastReturnCode, (int32_t)returnCode,
                                 __ATOMIC_RELEASE);
                if (returnCode == 0)
                    __atomic_fetch_add(&gOGSSetProps252ZeroReturn, 1ULL, __ATOMIC_RELAXED);
                else
                    __atomic_fetch_add(&gOGSSetProps252NonzeroReturn, 1ULL, __ATOMIC_RELAXED);
                uintptr_t signalRoom = 0;
                double signalAt = 0.;
                os_unfair_lock_lock(&gStateLock);
                signalRoom = gOGSRoomCapacitySignalRoom;
                signalAt = gOGSRoomCapacitySignalTime;
                os_unfair_lock_unlock(&gStateLock);
                double elapsed = CFAbsoluteTimeGetCurrent() - signalAt;
                if (signalRoom && signalAt > 0. && elapsed >= 0. && elapsed < 8.) {
                    uintptr_t liveRoom = 0;
                    int32_t actor = 0, master = 0;
                    if (OGSReadAutoRoom(&liveRoom, &actor, &master) &&
                        liveRoom == signalRoom) {
                        __atomic_store_n(&gOGSRoomCapacityNearby252LastCode,
                                         (int32_t)returnCode, __ATOMIC_RELAXED);
                        if (returnCode == 0)
                            __atomic_fetch_add(&gOGSRoomCapacityNearby252Ok,
                                               1u, __ATOMIC_RELAXED);
                        else
                            __atomic_fetch_add(&gOGSRoomCapacityNearby252Error,
                                               1u, __ATOMIC_RELAXED);
                    }
                }
            } else {
                __atomic_fetch_add(&gOGSSetProps252ParseErrors, 1u, __ATOMIC_RELAXED);
            }
        }
    }
    OnEventFn original = __atomic_load_n(&orig_OnOperationResponse, __ATOMIC_ACQUIRE);
    if (original) original(self, response, method);
    __atomic_fetch_add(&gOGSResponseExitCalls, 1ULL, __ATOMIC_RELAXED);
}

static void hook_OnEvent(void *self, void *eventData, void *method) {
    __atomic_fetch_add(&gOGSNetworkEvents, 1ULL, __ATOMIC_RELAXED);
    double now = CFAbsoluteTimeGetCurrent();
    uint32_t observedEventCode = 0; // zero = unknown / unreadable
    // No original Unity/Photon calls from the UIKit timer.

    // Legacy local Event203 filter; not a guarantee of server membership or Master ownership.
    if (eventData && (uintptr_t)eventData >= 0x100000000ULL) {
        uint8_t eventCode = 0;
        if (OGSReadMemory((uintptr_t)eventData + 0x10, &eventCode, sizeof(uint8_t))) {
            // Diagnostics only: never mutate packets or call Unity from here.
            __atomic_fetch_add(&gOGSEventCodes[eventCode], 1u, __ATOMIC_RELAXED);
            __atomic_store_n(&gOGSLastEventCode, (uint32_t)eventCode, __ATOMIC_RELEASE);
            observedEventCode = (uint32_t)eventCode;
            os_unfair_lock_lock(&gStateLock);
            size_t ringSlot = (size_t)(gOGSNetTrailWrites % OGS_NET_TRAIL_CAPACITY);
            gOGSNetTrailCodes[ringSlot] = eventCode;
            gOGSNetTrailTimes[ringSlot] = now;
            ++gOGSNetTrailWrites;
            os_unfair_lock_unlock(&gStateLock);
            if (eventCode == 203) {
                double lastRecoveryAt = 0.0;
                os_unfair_lock_lock(&gStateLock);
                gOGS.lastThreatTime = now;
                lastRecoveryAt = gOGSLastRecoveryAttemptAt;
                os_unfair_lock_unlock(&gStateLock);
                __atomic_fetch_add(&gOGSFilteredEvent203, 1u, __ATOMIC_RELAXED);
                if (lastRecoveryAt > 0.0 && now >= lastRecoveryAt &&
                    now - lastRecoveryAt <= 5.0) {
                    __atomic_fetch_add(&gOGSEvent203NearRecovery, 1u, __ATOMIC_RELAXED);
                    __atomic_store_n(&gOGSLastEvent203ProximityMs,
                                     (uint32_t)((now - lastRecoveryAt) * 1000.0),
                                     __ATOMIC_RELEASE);
                }
                // Existing local filter retained, with explicit telemetry.
                // It cannot override Photon server-side removal.
                __atomic_fetch_add(&gOGS.blockedKicksCount, 1, __ATOMIC_RELAXED);
                return;
            }
            if (eventCode == 208 || eventCode == 253) {
                os_unfair_lock_lock(&gStateLock);
                gOGS.lastThreatTime = now;
                os_unfair_lock_unlock(&gStateLock);
            }
        } else {
            __atomic_fetch_add(&gOGSEventCodeReadFailures, 1u, __ATOMIC_RELAXED);
        }
    }

    // Compare room MasterClient only across original dispatch execution.
    // This never tries to restore master or suppress the event.
    int32_t masterBefore = OGSReadMasterForEventObservation();
    __atomic_fetch_add(&gOGS.insideNetworkEvent, 1, __ATOMIC_ACQ_REL);
    if (orig_OnEvent) {
        orig_OnEvent(self, eventData, method);
    }
    __atomic_fetch_sub(&gOGS.insideNetworkEvent, 1, __ATOMIC_ACQ_REL);
    if (observedEventCode == 253) {
        ogs46::originalClientTeamObserveEvent(eventData);
        uintptr_t signalRoom = 0;
        double signalAt = 0.;
        os_unfair_lock_lock(&gStateLock);
        signalRoom = gOGSRoomCapacitySignalRoom;
        signalAt = gOGSRoomCapacitySignalTime;
        os_unfair_lock_unlock(&gStateLock);
        double elapsed = now - signalAt;
        if (signalRoom && signalAt > 0. && elapsed >= 0. && elapsed < 8.) {
            uintptr_t liveRoom = 0;
            int32_t actor = 0, master = 0;
            uint8_t observedCapacity = 0;
            if (OGSReadAutoRoom(&liveRoom, &actor, &master) &&
                liveRoom == signalRoom &&
                OGSReadMemory(liveRoom + 0x20u, &observedCapacity,
                              sizeof(observedCapacity))) {
                __atomic_fetch_add(&gOGSRoomCapacityNearby253, 1u,
                                   __ATOMIC_RELAXED);
                __atomic_store_n(&gOGSRoomCapacityAfter253,
                                 observedCapacity, __ATOMIC_RELAXED);
            }
        }
    }
    int32_t masterAfter = OGSReadMasterForEventObservation();
    if (masterBefore > 0 && masterAfter > 0) {
        __atomic_fetch_add(&gOGSInlineMasterObservations, 1u, __ATOMIC_RELAXED);
        if (masterBefore != masterAfter) {
            __atomic_store_n(&gOGSInlineMasterFrom, masterBefore, __ATOMIC_RELEASE);
            __atomic_store_n(&gOGSInlineMasterTo, masterAfter, __ATOMIC_RELEASE);
            __atomic_store_n(&gOGSInlineMasterChangeCode, observedEventCode, __ATOMIC_RELEASE);
            __atomic_fetch_add(&gOGSInlineMasterTransitions, 1u, __ATOMIC_RELAXED);
        }
    } else {
        __atomic_fetch_add(&gOGSInlineMasterReadFailures, 1u, __ATOMIC_RELAXED);
    }

    // Stage 19: a single rate-limited recovery dispatcher for both Photon
    // event dispatch and PhotonHandler.Update (main-thread, non-UIKit).
    // This also survives locally filtered event 203 and quiet rooms.
    __atomic_fetch_add(&gOGSRecoveryEventProbes, 1u, __ATOMIC_RELAXED);
    OGSProcessRecoveryOnPhotonCallback(observedEventCode, masterBefore, masterAfter, false);

    // Execute queued room actions after the original Photon callback.
    OGSProcessManualKickOnEvent();
    OGSProcessRoomPrivacyOnEvent();
    if (__atomic_load_n(&gOGS.speedDirty, __ATOMIC_ACQUIRE))
        OGSProcessSpeed();


}

static bool hook_LeaveRoom(int32_t becomeInactive, void *method) {
    __atomic_fetch_add(&gOGSLeaveRoomHookEntries, 1u, __ATOMIC_RELAXED);
    double now = CFAbsoluteTimeGetCurrent();
    os_unfair_lock_lock(&gStateLock);
    double enterTime = gOGS.roomEnterTime;
    double threatTime = gOGS.lastThreatTime;
    os_unfair_lock_unlock(&gStateLock);

    bool inRoomNow = __atomic_load_n(&gOGS.inRoom, __ATOMIC_ACQUIRE);
    bool settled = (inRoomNow && enterTime > 0.0 && (now - enterTime) > 0.3);
    bool insideNet = (__atomic_load_n(&gOGS.insideNetworkEvent, __ATOMIC_ACQUIRE) > 0);
    bool recentThreat = (threatTime > 0.0 && (now - threatTime) < 3.5);

    if (inRoomNow && (gOGS.antiKickHardLock || insideNet || (settled && recentThreat))) {
        __atomic_fetch_add(&gOGS.blockedKicksCount, 1, __ATOMIC_RELAXED);
        __atomic_fetch_add(&gOGSLeaveRoomBlocked, 1u, __ATOMIC_RELAXED);
        return false;
    }
    __atomic_fetch_add(&gOGSLeaveRoomForwarded, 1u, __ATOMIC_RELAXED);
    return orig_LeaveRoom ? orig_LeaveRoom(becomeInactive, method) : false;
}

static void hook_Type4995LeaveRoom(void *self, void *method) {
    // Verified in fps 3.4.0: DemoAnimator.GameManager.LeaveRoom(), not
    // PhotonNetwork.LeaveRoom. Its entry count is only contextual.
    __atomic_fetch_add(&gOGSDemoLeaveEntries, 1u, __ATOMIC_RELAXED);
    double now = CFAbsoluteTimeGetCurrent();
    os_unfair_lock_lock(&gStateLock);
    double enterTime = gOGS.roomEnterTime;
    double threatTime = gOGS.lastThreatTime;
    os_unfair_lock_unlock(&gStateLock);

    bool inRoomNow = __atomic_load_n(&gOGS.inRoom, __ATOMIC_ACQUIRE);
    bool settled = (inRoomNow && enterTime > 0.0 && (now - enterTime) > 0.3);
    bool insideNet = (__atomic_load_n(&gOGS.insideNetworkEvent, __ATOMIC_ACQUIRE) > 0);
    bool recentThreat = (threatTime > 0.0 && (now - threatTime) < 3.5);

    // This is a game demo helper, not evidence of any Photon server kick.
    if (inRoomNow && (gOGS.antiKickHardLock || insideNet || (settled && recentThreat))) {
        __atomic_fetch_add(&gOGS.blockedKicksCount, 1, __ATOMIC_RELAXED);
        __atomic_fetch_add(&gOGSDemoLeaveBlocked, 1u, __ATOMIC_RELAXED);
        return;
    }
    __atomic_fetch_add(&gOGSDemoLeaveForwarded, 1u, __ATOMIC_RELAXED);
    if (orig_Type4995Leave) orig_Type4995Leave(self, method);
}

// Stage 1: do not dereference a peer after the original Photon callback.
// Its managed lifetime may end inside the original callback. The verified
// Unity update path already identifies current ownership from a fresh snapshot.
static void OGSHandleMasterSwitchIntercept(void *newMasterPlayer) {
    (void)newMasterPlayer;
    __atomic_fetch_add(&gOGSMasterSwitchEvents, 1ULL, __ATOMIC_RELAXED);
    double now = CFAbsoluteTimeGetCurrent();
    os_unfair_lock_lock(&gStateLock);
    gOGS.lastThreatTime = now;
    double entered = gOGS.roomEnterTime;
    os_unfair_lock_unlock(&gStateLock);
    bool active = __atomic_load_n(&gOGS.inRoom, __ATOMIC_ACQUIRE);
    if (active && entered > 0.0 && (now - entered) > 0.5) {
        // OnEvent dispatch already calls recovery after original returns.
        // Only external Unity SendMessage callbacks need a faster Update wake.
        bool insideEvent = __atomic_load_n(&gOGS.insideNetworkEvent,
                                           __ATOMIC_ACQUIRE) > 0;
        if (!insideEvent &&
            (__atomic_load_n(&gOGSAutoEnabled, __ATOMIC_ACQUIRE) ||
             __atomic_load_n(&gOGSManualRecoveryPending, __ATOMIC_ACQUIRE))) {
            __atomic_store_n(&gOGSHostSwitchWakePending, 1u,
                             __ATOMIC_RELEASE);
            __atomic_fetch_add(&gOGSHostSwitchWakeSignals, 1ULL,
                               __ATOMIC_RELAXED);
        }
        // Preserve the disabled legacy monitor behavior without issuing a
        // SetMasterClient request from the Unity callback itself.
        if (__atomic_load_n(&gOGS.autoHostOn, __ATOMIC_ACQUIRE))
            __atomic_store_n(&gOGS.forceHostReq, 1, __ATOMIC_RELEASE);
    }
}

// Count BEFORE the original method; Unity SendMessage receivers can be
// independent, and one property update can invoke multiple receivers.
static void hook_OnMasterSwitched1(void *self, void *p, void *m) {
    __atomic_fetch_add(&gOGSMasterReceiverEntries[0], 1ULL, __ATOMIC_RELAXED);
    auto original = __atomic_load_n(&orig_OnMasterSwitch1, __ATOMIC_ACQUIRE);
    if (original) original(self, p, m);
    OGSHandleMasterSwitchIntercept(p);
}
static void hook_OnMasterSwitched2(void *self, void *p, void *m) {
    __atomic_fetch_add(&gOGSMasterReceiverEntries[1], 1ULL, __ATOMIC_RELAXED);
    auto original = __atomic_load_n(&orig_OnMasterSwitch2, __ATOMIC_ACQUIRE);
    if (original) original(self, p, m);
    OGSHandleMasterSwitchIntercept(p);
}
static void hook_OnMasterSwitched3(void *self, void *p, void *m) {
    __atomic_fetch_add(&gOGSMasterReceiverEntries[2], 1ULL, __ATOMIC_RELAXED);
    auto original = __atomic_load_n(&orig_OnMasterSwitch3, __ATOMIC_ACQUIRE);
    if (original) original(self, p, m);
    OGSHandleMasterSwitchIntercept(p);
}
static void hook_OnMasterSwitched4(void *self, void *p, void *m) {
    __atomic_fetch_add(&gOGSMasterReceiverEntries[3], 1ULL, __ATOMIC_RELAXED);
    auto original = __atomic_load_n(&orig_OnMasterSwitch4, __ATOMIC_ACQUIRE);
    if (original) original(self, p, m);
    OGSHandleMasterSwitchIntercept(p);
}
static void hook_OnMasterSwitched5(void *self, void *p, void *m) {
    __atomic_fetch_add(&gOGSMasterReceiverEntries[4], 1ULL, __ATOMIC_RELAXED);
    auto original = __atomic_load_n(&orig_OnMasterSwitch5, __ATOMIC_ACQUIRE);
    if (original) original(self, p, m);
    OGSHandleMasterSwitchIntercept(p);
}
static void hook_GameLogicMasterSwitch(void *self, void *method) {
    __atomic_fetch_add(&gOGSMasterReceiverEntries[5], 1ULL, __ATOMIC_RELAXED);
    auto original = __atomic_load_n(&orig_GameLogicMasterSwitch, __ATOMIC_ACQUIRE);
    if (original) original(self, method);
    OGSHandleMasterSwitchIntercept(NULL);
}

static void hook_OnPhotonPlayerDisconnected(void *self, void *player, void *method) {
    // This slot is RoomController.OnPhotonPlayerDisconnected, i.e. a REMOTE
    // player's departure, not the local client's disconnected callback.
    if (orig_OnDisconnect) orig_OnDisconnect(self, player, method);
}
static void hook_WorkerInGameDisconnected(void *self, void *method) {
    // Unity notification that THIS client disconnected from Photon.
    // Observation only: forward to original before any room is destroyed.
    __atomic_fetch_add(&gOGSWorkerPhotonDisconnectNotices, 1u,
                       __ATOMIC_RELAXED);
    if (orig_WorkerInGameDisconnected)
        orig_WorkerInGameDisconnected(self, method);
}

static void hook_SendChatRemote(void *self, void *senderStr, void *msgStr, int32_t senderTeam, bool isTeamChat, const void *method) {
    int32_t mode = __atomic_load_n(&gOGS.chatMode, __ATOMIC_ACQUIRE);
    if (mode == 1) return;
    else if (mode == 2) {
        NSString *senderName = OGSReadIl2CppString(senderStr);
        if (senderName.length > 0) {
            NSString *normSender = OGSNormalizeKey(senderName);
            const char *utf8 = normSender.UTF8String;
            if (utf8) {
                os_unfair_lock_lock(&gStateLock);
                snprintf(gOGS.kickTargetName, sizeof(gOGS.kickTargetName), "%s", utf8);
                gOGS.kickTargetID = -1;
                gOGS.kickRetries = 8;
                os_unfair_lock_unlock(&gStateLock);
                __atomic_store_n(&gOGS.forceHostReq, 1, __ATOMIC_RELEASE);
            }
        }
        return;
    }
    if (orig_SendChatRemote) orig_SendChatRemote(self, senderStr, msgStr, senderTeam, isTeamChat, method);
}

static void hook_ChatUpdate(void *self, void *method) {
    __atomic_fetch_add(&gOGSChatHookCalls, 1ULL, __ATOMIC_RELAXED);
    if (orig_ChatUpdate) orig_ChatUpdate(self, method);
    OGSUnityThreadTick();
}

static void hook_CashUpdate(void *self, void *method) {
    __atomic_fetch_add(&gOGSCashHookCalls, 1ULL, __ATOMIC_RELAXED);
    if (orig_CashUpdate) orig_CashUpdate(self, method);
    OGSUnityThreadTick();
}

// PRE-SIGN bridge only. No DobbyHook, DobbyInstrument or vm_protect.
static bool gOGSDamageHookInstalled[2] = {false, false};
static bool OGSIsExecutableGameAddress(uintptr_t addr) {
    if (addr < 0x100000000ULL || (addr & 3)) return false;
    vm_address_t start = (vm_address_t)addr;
    vm_size_t size = 0;
    vm_region_basic_info_data_64_t info = {};
    mach_msg_type_number_t count = VM_REGION_BASIC_INFO_COUNT_64;
    mach_port_t object = MACH_PORT_NULL;
    kern_return_t kr = vm_region_64(mach_task_self(), &start, &size,
                                    VM_REGION_BASIC_INFO_64, (vm_region_info_t)&info,
                                    &count, &object);
    if (object != MACH_PORT_NULL) mach_port_deallocate(mach_task_self(), object);
    return kr == KERN_SUCCESS && start <= (vm_address_t)addr &&
           (uintptr_t)size >= sizeof(uint32_t) &&
           addr-(uintptr_t)start <= (uintptr_t)size-sizeof(uint32_t) &&
           (info.protection & (VM_PROT_READ | VM_PROT_EXECUTE)) ==
           (VM_PROT_READ | VM_PROT_EXECUTE);
}

static bool OGSInstallDamageHookOnDemand(bool godMode) {
    int index = godMode ? 1 : 0;
    if (gOGSDamageHookInstalled[index]) return true;
    uintptr_t base = OGSFindGameImage();
    if (!base) return false;
    uintptr_t entryRVA = godMode ? gOffsets.rvaDamageRemote : gOffsets.rvaApplyDamage;
    uintptr_t stubRVA = godMode ? OGS_GOD_STUB : OGS_MAGIC_STUB;
    uintptr_t slotRVA = godMode ? OGS_GOD_SLOT : OGS_MAGIC_SLOT;
    uintptr_t originalRVA = godMode ? OGS_GOD_ORIGINAL : OGS_MAGIC_ORIGINAL;
    uintptr_t entry = base + entryRVA, stub = base + stubRVA;
    uintptr_t slot = base + slotRVA, trampoline = base + originalRVA;
    if (!OGSIsExecutableGameAddress(entry) ||
        !OGSIsExecutableGameAddress(stub) ||
        !OGSIsWritableMappedSlot(slot)) return false;
    int64_t distance = (int64_t)stubRVA - (int64_t)entryRVA;
    if ((distance & 3) || distance <= -(1LL << 27) || distance >= (1LL << 27)) return false;
    uint32_t expectBranch = 0x14000000u | (uint32_t)((distance / 4) & 0x03ffffffu);
    uint32_t branch = 0, adrp = 0, ldr = 0, br = 0, prolog = 0;
    if (!OGSReadMemory(entry, &branch, 4) ||
        !OGSReadMemory(stub, &adrp, 4) ||
        !OGSReadMemory(stub + 8, &ldr, 4) ||
        !OGSReadMemory(stub + 16, &br, 4) ||
        !OGSReadMemory(trampoline, &prolog, 4) ||
        branch != expectBranch || adrp != 0x90014090u ||
        ldr != 0xF9400210u || br != 0xD61F0200u ||
        prolog != (godMode ? 0xD10183FFu : 0xD10103FFu)) {
        NSLog(@"[OGS] IPA not prepared with verified fps 3.4.0 bridge (%d)", index);
        return false;
    }
    uintptr_t old = 0;
    if (!OGSReadMemory(slot, &old, sizeof(old))) return false;
    uintptr_t callback = godMode ? (uintptr_t)&OGSBridgeIncomingDamage :
                                    (uintptr_t)&OGSBridgeOutgoingDamage;
    if (old && old != callback) return false;
    if (godMode) orig_DamageRemote = (DamageRemoteFn)trampoline;
    else orig_ApplyDamage = (ApplyDamageFn)trampoline;
    __atomic_store_n((uintptr_t *)slot, callback, __ATOMIC_RELEASE);
    gOGSDamageHookInstalled[index] = true;
    NSLog(@"[OGS] Offline-prepared bridge registered safely: %d", index);
    return true;
}

// OGS40: PlayerNetwork.KillPlayer() direct-call-safe pre-sign bridge.
// The absolute stub and slot encodings are computed and verified against the
// exact fps 3.4.0 binary before inserting the callback. No executable memory
// pages are modified at runtime; only a dedicated writable callback slot.
static bool gOGS40KillBridgeInstalled = false;
static bool OGSInstallKillBridgeOnDemand(void) {
    if (gOGS40KillBridgeInstalled) return true;
    uintptr_t base = OGSFindGameImage();
    if (!base) return false;
    uintptr_t entry = base + OGS_KILL_ENTRY;
    uintptr_t stub = base + OGS_KILL_STUB;
    uintptr_t slot = base + OGS_KILL_SLOT;
    uintptr_t trampoline = base + OGS_KILL_ORIGINAL;
    if (!OGSIsExecutableGameAddress(entry) ||
        !OGSIsExecutableGameAddress(stub) ||
        !OGSIsExecutableGameAddress(trampoline) ||
        !OGSIsWritableMappedSlot(slot)) {
        __atomic_store_n(&gOGS40KillBridgeStatus, 3u, __ATOMIC_RELEASE);
        return false;
    }
    int64_t distance = (int64_t)OGS_KILL_STUB - (int64_t)OGS_KILL_ENTRY;
    if ((distance & 3) || distance <= -(1LL << 27) ||
        distance >= (1LL << 27)) return false;
    uint32_t branchExpected = 0x14000000u |
        (uint32_t)((distance / 4) & 0x03ffffffu);
    uint32_t branch = 0, adrp = 0, add = 0, ldr = 0;
    uint32_t br = 0, originalProlog = 0;
    if (!OGSReadMemory(entry, &branch, sizeof(branch)) ||
        !OGSReadMemory(stub, &adrp, sizeof(adrp)) ||
        !OGSReadMemory(stub + 4u, &add, sizeof(add)) ||
        !OGSReadMemory(stub + 8u, &ldr, sizeof(ldr)) ||
        !OGSReadMemory(stub + 16u, &br, sizeof(br)) ||
        !OGSReadMemory(trampoline, &originalProlog, sizeof(originalProlog)) ||
        branch != branchExpected ||
        adrp != 0xB00154B0u || add != 0x91374210u ||
        ldr != 0xF9400210u || br != 0xD61F0200u ||
        originalProlog != 0xD101C3FFu) {
        __atomic_store_n(&gOGS40KillBridgeStatus, 2u, __ATOMIC_RELEASE);
        return false;
    }
    uintptr_t old = 0;
    uintptr_t callback = (uintptr_t)&OGSBridgeKillPlayer;
    if (!OGSReadMemory(slot, &old, sizeof(old)) ||
        (old && old != callback)) {
        __atomic_store_n(&gOGS40KillBridgeStatus, 3u, __ATOMIC_RELEASE);
        return false;
    }
    orig_OGSKillPlayer = (OGSKillPlayerFn)trampoline;
    __atomic_store_n((uintptr_t *)slot, callback, __ATOMIC_RELEASE);
    gOGS40KillBridgeInstalled = true;
    __atomic_store_n(&gOGS40KillBridgeStatus, 1u, __ATOMIC_RELEASE);
    return true;
}

// OGS45: local explosion protection only in a verified private room where the
// local actor is master and alive. All other targets/unknowns forward original.
// Empty callback slots fall through to the original relocated prologue.
typedef void (*OGSExplosionOneFn)(void *, int32_t, const void *);
typedef void (*OGSExplosionZeroFn)(void *, const void *);
static OGSExplosionOneFn gOGS44BombOriginal[2] = {NULL, NULL};
static OGSExplosionZeroFn gOGS44C4Original[2] = {NULL, NULL};
static volatile uint32_t gOGS44Status[4] = {};
static volatile uint32_t gOGS44Total[4] = {};
static volatile uint32_t gOGS44Local[4] = {};
static volatile uint32_t gOGS44Other[4] = {};
static volatile uint32_t gOGS44Unknown[4] = {};
static volatile uint32_t gOGS44LocalMaster[4] = {};
static volatile uint32_t gOGS44LocalNonMaster[4] = {};
static volatile uint32_t gOGS44LocalMasterUnknown[4] = {};
static volatile uint32_t gOGS44PreFlagZero[4] = {};
static volatile uint32_t gOGS44PreFlagOne[4] = {};
static volatile uint32_t gOGS44PreFlagUnknown[4] = {};
static volatile uint32_t gOGS45ExplosionBlocked[4] = {};

static bool OGS44ObserveExplosion(unsigned index, void *self) {
    __atomic_fetch_add(&gOGS44Total[index], 1u, __ATOMIC_RELAXED);
    bool verified = false; int32_t ownerContextActor = 0;
    bool mine = OGSIsDamageToLocalPlayerWithActor(self, &verified, &ownerContextActor);
    if (!verified) {
        __atomic_fetch_add(&gOGS44Unknown[index], 1u, __ATOMIC_RELAXED);
        return false;
    }
    if (!mine) {
        __atomic_fetch_add(&gOGS44Other[index], 1u, __ATOMIC_RELAXED);
        return false;
    }
    __atomic_fetch_add(&gOGS44Local[index], 1u, __ATOMIC_RELAXED);
    uintptr_t room = 0; int32_t actor = 0, master = 0;
    bool roomVerified = OGSReadAutoRoom(&room, &actor, &master);
    if (!roomVerified)
        __atomic_fetch_add(&gOGS44LocalMasterUnknown[index], 1u, __ATOMIC_RELAXED);
    else if (actor == master)
        __atomic_fetch_add(&gOGS44LocalMaster[index], 1u, __ATOMIC_RELAXED);
    else
        __atomic_fetch_add(&gOGS44LocalNonMaster[index], 1u, __ATOMIC_RELAXED);
    uint8_t flag = 255;
    bool deadFlagVerified = OGSReadMemory((uintptr_t)self + 0x12Cu, &flag, sizeof(flag)) && flag <= 1;
    if (!deadFlagVerified)
        __atomic_fetch_add(&gOGS44PreFlagUnknown[index], 1u, __ATOMIC_RELAXED);
    else if (flag == 0)
        __atomic_fetch_add(&gOGS44PreFlagZero[index], 1u, __ATOMIC_RELAXED);
    else
        __atomic_fetch_add(&gOGS44PreFlagOne[index], 1u, __ATOMIC_RELAXED);
    OGSExplosionFacts facts = {
        __atomic_load_n(&gOGS.godModeOn, __ATOMIC_ACQUIRE) != 0,
        verified, mine, roomVerified, ownerContextActor == actor,
        roomVerified && actor == master,
        deadFlagVerified, deadFlagVerified && flag == 0
    };
    bool blocked = OGSShouldBlockLocalExplosion(facts) && OGS46ShouldBlockSelfDamage(self);
    if (blocked) __atomic_fetch_add(&gOGS45ExplosionBlocked[index], 1u, __ATOMIC_RELAXED);
    return blocked;
}
static void OGS44BombNear(void *self, int32_t actor, const void *method) {
    if (OGS44ObserveExplosion(0, self)) return;
    OGSExplosionOneFn original = __atomic_load_n(&gOGS44BombOriginal[0], __ATOMIC_ACQUIRE);
    if (original) original(self, actor, method);
}
static void OGS44BombFar(void *self, int32_t actor, const void *method) {
    if (OGS44ObserveExplosion(1, self)) return;
    OGSExplosionOneFn original = __atomic_load_n(&gOGS44BombOriginal[1], __ATOMIC_ACQUIRE);
    if (original) original(self, actor, method);
}
static void OGS44C4Near(void *self, const void *method) {
    if (OGS44ObserveExplosion(2, self)) return;
    OGSExplosionZeroFn original = __atomic_load_n(&gOGS44C4Original[0], __ATOMIC_ACQUIRE);
    if (original) original(self, method);
}
static void OGS44C4Far(void *self, const void *method) {
    if (OGS44ObserveExplosion(3, self)) return;
    OGSExplosionZeroFn original = __atomic_load_n(&gOGS44C4Original[1], __ATOMIC_ACQUIRE);
    if (original) original(self, method);
}

// All constants match package_ogs44_diagnostics.py; reject incomplete stubs,
// occupied slots, wrong executable mapping and missing callback trampolines.
static void OGS44InstallExplosionDiagnostics(void) {
    static const uintptr_t entries[4] = {0x13E7DB0, 0x13E815C, 0x13E8508, 0x13E88A4};
    static const uintptr_t stubs[4] = {0x30C0, 0x3100, 0x3140, 0x3180};
    static const uintptr_t slots[4] = {0x2A98DD8, 0x2A98DE0, 0x2A98DE8, 0x2A98DF0};
    static const uint32_t prologs[4] = {0xD10183FF, 0xD10183FF, 0xD10143FF, 0xD10143FF};
    uintptr_t callbacks[4] = {(uintptr_t)&OGS44BombNear, (uintptr_t)&OGS44BombFar,
                              (uintptr_t)&OGS44C4Near, (uintptr_t)&OGS44C4Far};
    uintptr_t base = OGSFindGameImage();
    if (!base) return;
    for (unsigned i = 0; i < 4; ++i) {
        if (__atomic_load_n(&gOGS44Status[i], __ATOMIC_ACQUIRE) == 1) continue;
        uintptr_t entry = base + entries[i], stub = base + stubs[i], slot = base + slots[i];
        uint32_t words[7] = {}, first = 0;
        int64_t delta = (int64_t)stubs[i] - (int64_t)entries[i];
        uint32_t branch = 0x14000000u | ((uint32_t)(delta / 4) & 0x03ffffffu);
        int64_t pages = ((int64_t)(slots[i] & ~(uintptr_t)0xFFF) -
                         (int64_t)(stubs[i] & ~(uintptr_t)0xFFF)) / 4096;
        uint32_t adrp = 0x90000010u | (((uint32_t)pages & 3u) << 29) |
                        ((((uint32_t)pages >> 2) & 0x7ffffu) << 5);
        uint32_t add = 0x91000210u | ((uint32_t)(slots[i] & 0xfffu) << 10);
        int64_t back = (int64_t)(entries[i] + 4u) - (int64_t)(stubs[i] + 24u);
        uint32_t backBranch = 0x14000000u | ((uint32_t)(back / 4) & 0x03ffffffu);
        uintptr_t old = 0;
        if (!OGSIsExecutableGameAddress(entry) || !OGSIsExecutableGameAddress(stub) ||
            !OGSIsExecutableGameAddress(stub + 20u) || !OGSIsWritableMappedSlot(slot) ||
            !OGSReadMemory(entry, &first, 4) || !OGSReadMemory(stub, words, sizeof(words)) ||
            !OGSReadMemory(slot, &old, sizeof(old)) || first != branch ||
            words[0] != adrp || words[1] != add || words[2] != 0xF9400210u ||
            words[3] != 0xB4000050u || words[4] != 0xD61F0200u ||
            words[5] != prologs[i] || words[6] != backBranch ||
            (old && old != callbacks[i])) {
            __atomic_store_n(&gOGS44Status[i], 2u, __ATOMIC_RELEASE);
            continue;
        }
        if (i < 2)
            __atomic_store_n(&gOGS44BombOriginal[i], (OGSExplosionOneFn)(stub + 20u), __ATOMIC_RELEASE);
        else
            __atomic_store_n(&gOGS44C4Original[i - 2], (OGSExplosionZeroFn)(stub + 20u), __ATOMIC_RELEASE);
        __atomic_store_n((uintptr_t *)slot, callbacks[i], __ATOMIC_RELEASE);
        __atomic_store_n(&gOGS44Status[i], 1u, __ATOMIC_RELEASE);
    }
}

#include "OGSGameplayRuntime.h"

// A deliberate, one-shot MasterClient handoff. Queued by UIKit and executed
// only by PhotonHandler.Update; no IL2CPP call is made from the touch handler.
// The game server may refuse this request. "true" is submission, not an ACK.
struct OGSHostHandoff {
    uintptr_t room = 0;
    int32_t actor = 0;
    int32_t target = 0;
};
static os_unfair_lock gOGSHandoffLock = OS_UNFAIR_LOCK_INIT;
static OGSHostHandoff gOGSHandoffPending;
static double gOGSHandoffLastQueued = -100.;
static NSString *gOGSHandoffMessage = @"";
static uint64_t gOGSHandoffStatusVersion = 0;

static NSString *OGSHostHandoffStatus(void) {
    os_unfair_lock_lock(&gOGSHandoffLock);
    NSString *s = gOGSHandoffMessage;
    os_unfair_lock_unlock(&gOGSHandoffLock);
    return s;
}

static bool OGSQueueHostHandoff(int32_t target) {
    uintptr_t room = 0;
    int32_t actor = 0, master = 0;
    OGSRoomSnapshot peers = OGSCurrentSnapshot();
    bool valid = OGSReadAutoRoom(&room, &actor, &master) &&
        room && actor > 0 && master == actor && target > 0 && target != actor &&
        peers.inRoom && peers.roomAddress == room;
    int matches = 0;
    if (valid) for (uint32_t i=0; i<peers.count; ++i)
        if (peers.peers[i].actorID == target) ++matches;
    if (!valid || matches != 1) {
        os_unfair_lock_lock(&gOGSHandoffLock);
        gOGSHandoffMessage = @"تسليم الهوست يتطلب أن تكون المالك وتختار لاعبًا موجودًا";
        ++gOGSHandoffStatusVersion;
        os_unfair_lock_unlock(&gOGSHandoffLock);
        return false;
    }
    double t = CFAbsoluteTimeGetCurrent();
    os_unfair_lock_lock(&gOGSHandoffLock);
    bool ready = !gOGSHandoffPending.room && t-gOGSHandoffLastQueued >= 3.0;
    if (ready) {
        gOGSHandoffPending = {room,actor,target};
        gOGSHandoffLastQueued = t;
        gOGSHandoffMessage = @"تسليم الهوست في انتظار إطار Photon؛ لا يوجد تأكيد من السيرفر";
    } else gOGSHandoffMessage = @"طلب التسليم السابق قيد التنفيذ؛ انتظر قليلًا";
    ++gOGSHandoffStatusVersion;
    os_unfair_lock_unlock(&gOGSHandoffLock);
    if (ready) {
        // An explicit handoff must not race an armed automatic host recovery.
        OGSDisarmAutoRoom();
        __atomic_store_n(&gOGSManualRecoveryPending, 0u, __ATOMIC_RELEASE);
        __atomic_store_n(&gOGS.forceHostReq, 0, __ATOMIC_RELEASE);
    }
    return ready;
}

static void OGSProcessHostHandoffOnPhotonThread(void) {
    os_unfair_lock_lock(&gOGSHandoffLock);
    OGSHostHandoff request = gOGSHandoffPending;
    gOGSHandoffPending = {};
    os_unfair_lock_unlock(&gOGSHandoffLock);
    if (!request.room) return;
    uintptr_t room = 0;
    int32_t actor = 0, master = 0;
    bool valid = OGSReadAutoRoom(&room,&actor,&master) &&
        room == request.room && actor == request.actor && master == actor &&
        request.target != actor;
    OGSRoomSnapshot roster = OGSCurrentSnapshot();
    int matches = 0;
    if (valid && roster.inRoom && roster.roomAddress == room)
        for (uint32_t i=0; i<roster.count; ++i)
            if (roster.peers[i].actorID == request.target) ++matches;
    if (!valid || matches != 1) {
        os_unfair_lock_lock(&gOGSHandoffLock);
        gOGSHandoffMessage = @"أُلغي التسليم: تغير المالك أو اللاعب أو الجلسة";
        ++gOGSHandoffStatusVersion;
        os_unfair_lock_unlock(&gOGSHandoffLock);
        return;
    }
    void *target = ogs46::findActor(request.target);
    uintptr_t slot = OGSResolveRVA(gOffsets.tblSetMaster);
    void *setMaster = nullptr;
    if (!target || !slot || !OGSReadPointer(slot,&setMaster) ||
        !setMaster || !OGSIsExecutableGameAddress((uintptr_t)setMaster)) {
        os_unfair_lock_lock(&gOGSHandoffLock);
        gOGSHandoffMessage = @"تعذر تسليم الهوست: دالة Photon أو الهدف غير متاح";
        ++gOGSHandoffStatusVersion;
        os_unfair_lock_unlock(&gOGSHandoffLock);
        return;
    }
    bool submitted = ((PeerAction1Fn)setMaster)(target,NULL);
    os_unfair_lock_lock(&gOGSHandoffLock);
    gOGSHandoffMessage = submitted ?
        @"أُرسل طلب تسليم الهوست؛ تأكد من الحساب الآخر، ولا عودة تلقائية" :
        @"رفضت واجهة اللعبة طلب تسليم الهوست؛ لم يُثبت انتقاله";
    ++gOGSHandoffStatusVersion;
    os_unfair_lock_unlock(&gOGSHandoffLock);
}

static bool OGSIsWritableMappedSlot(uintptr_t address) {
    if (address < 0x100000000ULL || (address & (sizeof(void *) - 1))) return false;
    vm_address_t regionAddress = (vm_address_t)address;
    vm_size_t regionSize = 0;
    vm_region_basic_info_data_64_t info = {};
    mach_msg_type_number_t count = VM_REGION_BASIC_INFO_COUNT_64;
    mach_port_t objectName = MACH_PORT_NULL;
    kern_return_t kr = vm_region_64(mach_task_self(), &regionAddress, &regionSize,
                                    VM_REGION_BASIC_INFO_64,
                                    (vm_region_info_t)&info, &count, &objectName);
    if (objectName != MACH_PORT_NULL) mach_port_deallocate(mach_task_self(), objectName);
    if (kr != KERN_SUCCESS || regionAddress > (vm_address_t)address) return false;
    if ((uintptr_t)regionSize < sizeof(void *) ||
        address - (uintptr_t)regionAddress > (uintptr_t)regionSize - sizeof(void *)) return false;
    return (info.protection & (VM_PROT_READ | VM_PROT_WRITE)) ==
           (VM_PROT_READ | VM_PROT_WRITE);
}

static bool OGSInstallPointerSlotHook(uintptr_t rva, void *replacement, void **outOriginal) {
    // Synchronize re-entrant installer calls (UIKit retry and delayed setup).
    // Crucially publish the original callback BEFORE the replacement pointer
    // becomes callable by another thread.
    os_unfair_lock_lock(&gHookInstallLock);
    bool installed = false;
    do {
        uintptr_t addr = OGSResolveRVA(rva);
        if (!addr || !replacement || !outOriginal || !OGSIsWritableMappedSlot(addr))
            break;
        void *prior = NULL;
        if (!OGSReadPointer(addr, &prior)) break;
        void *storedOriginal = __atomic_load_n(outOriginal, __ATOMIC_ACQUIRE);
        if (prior == replacement) {
            installed = storedOriginal != NULL &&
                        OGSIsExecutableGameAddress((uintptr_t)storedOriginal);
            break;
        }
        if (!OGSIsExecutableGameAddress((uintptr_t)prior)) break;
        // Never overwrite a previously captured original with another hook
        // or an unrelated target; fail safely instead.
        if (storedOriginal && storedOriginal != prior) break;
        __atomic_store_n(outOriginal, prior, __ATOMIC_RELEASE);
        uintptr_t expected = (uintptr_t)prior;
        installed = __atomic_compare_exchange_n((uintptr_t *)addr, &expected,
            (uintptr_t)replacement, false, __ATOMIC_RELEASE, __ATOMIC_RELAXED);
    } while (false);
    os_unfair_lock_unlock(&gHookInstallLock);
    return installed;
}

// Stage23: repair only PhotonHandler.Update MethodInfo methodPointer after
// matching type, declaration address, token, ABI arity and expected original.
// Unity's cached MethodInfo may bypass edits to global methodPointers.
// Repeated calls are idempotent; no Unity methods are invoked from this helper.
static void OGSRepairPhotonHandlerUpdateCache(void) {
    __atomic_fetch_add(&gOGSCachedUpdateAttempts, 1u, __ATOMIC_RELAXED);
    static const uint32_t kTypeIndex = 4880u, kDefinitionIndex = 31414u;
    static const uint32_t kExpectedToken = 0x06000460u;
    static const uintptr_t kEntryRVA = 0x013C8400u;
    uintptr_t cache = 0, klass = 0, methods = 0, metadata = 0, header = 0;
    uint32_t methodsOffset = 0;
    uint16_t count = 0;
    if (!OGSReadMemory(OGSResolveRVA(0x02813CE8), &cache, sizeof(cache)) || !cache ||
        !OGSReadMemory(cache + (uintptr_t)kTypeIndex * sizeof(void *),
                       &klass, sizeof(klass)) || !klass ||
        !OGSReadMemory(klass + 0x98, &methods, sizeof(methods)) || !methods ||
        !OGSReadMemory(klass + 0x110, &count, sizeof(count)) ||
        count == 0 || count > 1024 ||
        !OGSReadMemory(OGSResolveRVA(0x02813CD0), &metadata, sizeof(metadata)) || !metadata ||
        !OGSReadMemory(OGSResolveRVA(0x02813CD8), &header, sizeof(header)) || !header ||
        !OGSReadMemory(header + 0x30, &methodsOffset, sizeof(methodsOffset))) {
        __atomic_store_n(&gOGSCachedUpdateStatus, 3u, __ATOMIC_RELEASE);
        return;
    }
    uintptr_t expectedDefinition = metadata + methodsOffset +
        (uintptr_t)kDefinitionIndex * 52u;
    uintptr_t expectedEntry = OGSResolveRVA(kEntryRVA);
    if (!expectedEntry) {
        __atomic_store_n(&gOGSCachedUpdateStatus, 5u, __ATOMIC_RELEASE);
        return;
    }
    for (uint16_t i = 0; i < count; ++i) {
        uintptr_t info = 0, owner = 0, definition = 0;
        uint32_t token = 0;
        uint8_t arity = 255;
        if (!OGSReadMemory(methods + (uintptr_t)i * sizeof(void *), &info, sizeof(info)) ||
            !info ||
            !OGSReadMemory(info + 0x18, &owner, sizeof(owner)) ||
            !OGSReadMemory(info + 0x30, &definition, sizeof(definition)) ||
            !OGSReadMemory(info + 0x40, &token, sizeof(token)) ||
            !OGSReadMemory(info + 0x4A, &arity, sizeof(arity)) ||
            owner != klass || definition != expectedDefinition ||
            token != kExpectedToken || arity != 0) continue;
        __atomic_fetch_add(&gOGSCachedUpdateEntryMatched, 1u, __ATOMIC_RELAXED);
        if (!OGSIsWritableMappedSlot(info)) {
            __atomic_store_n(&gOGSCachedUpdateStatus, 5u, __ATOMIC_RELEASE);
            return;
        }
        os_unfair_lock_lock(&gHookInstallLock);
        void *prior = __atomic_load_n((void **)info, __ATOMIC_ACQUIRE);
        __atomic_store_n(&gOGSCachedUpdateObservedEntry, (uintptr_t)prior,
                         __ATOMIC_RELEASE);
        void *original = __atomic_load_n((void **)&orig_PhotonHandlerUpdate,
                                         __ATOMIC_ACQUIRE);
        if (prior == (void *)&hook_PhotonHandlerUpdate &&
            original == (void *)expectedEntry) {
            __atomic_store_n(&gOGSCachedUpdateStatus, 1u, __ATOMIC_RELEASE);
        } else if (prior == (void *)expectedEntry &&
                   original == (void *)expectedEntry) {
            void *expected = prior;
            bool ok = __atomic_compare_exchange_n((void **)info, &expected,
                  (void *)&hook_PhotonHandlerUpdate, false,
                  __ATOMIC_RELEASE, __ATOMIC_RELAXED);
            __atomic_store_n(&gOGSCachedUpdateStatus,
                             ok ? 2u : 6u, __ATOMIC_RELEASE);
        } else {
            __atomic_store_n(&gOGSCachedUpdateStatus, 6u, __ATOMIC_RELEASE);
        }
        os_unfair_lock_unlock(&gHookInstallLock);
        return;
    }
    __atomic_store_n(&gOGSCachedUpdateStatus, 4u, __ATOMIC_RELEASE);
}

// Stage24: six verified OnMasterClientSwitched receivers; five have a
// PhotonPlayer argument, GameLogic has none. Class.methods may be lazily
// instantiated, so Update retries bounded scans. Never invoke a Unity API
// or change Room.MasterClient fields here.
static void OGSRepairMasterReceiverCacheOne(uint32_t index, uint32_t typeIndex,
        uint32_t definitionIndex, uint32_t token, uint8_t parameterCount,
        uintptr_t entryRVA, void *replacement, void **outOriginal) {
    uint32_t status = 3u; // cache unavailable / class not yet initialized
    uintptr_t cache = 0, klass = 0, methods = 0, metadata = 0, header = 0;
    uint16_t count = 0;
    uint32_t methodsOffset = 0;
    if (!OGSReadMemory(OGSResolveRVA(0x02813CE8), &cache, sizeof(cache)) ||
        !cache ||
        !OGSReadMemory(cache + (uintptr_t)typeIndex * sizeof(void *),
                       &klass, sizeof(klass)) || !klass ||
        !OGSReadMemory(klass + 0x98, &methods, sizeof(methods)) || !methods ||
        !OGSReadMemory(klass + 0x110, &count, sizeof(count)) ||
        count == 0 || count > 1024 ||
        !OGSReadMemory(OGSResolveRVA(0x02813CD0), &metadata, sizeof(metadata)) ||
        !metadata ||
        !OGSReadMemory(OGSResolveRVA(0x02813CD8), &header, sizeof(header)) ||
        !header ||
        !OGSReadMemory(header + 0x30, &methodsOffset, sizeof(methodsOffset))) {
        __atomic_store_n(&gOGSMasterCacheStatus[index], status, __ATOMIC_RELEASE);
        return;
    }
    uintptr_t expectedEntry = OGSResolveRVA(entryRVA);
    uintptr_t expectedDefinition = metadata + methodsOffset +
                                   (uintptr_t)definitionIndex * 52u;
    if (!expectedEntry) {
        status = 5u;
    } else {
        status = 4u; // initialized, matching MethodInfo not found
        for (uint16_t i = 0; i < count; ++i) {
            uintptr_t info = 0, owner = 0, definition = 0;
            uint32_t foundToken = 0;
            uint8_t foundCount = 255;
            if (!OGSReadMemory(methods + (uintptr_t)i * sizeof(void *),
                               &info, sizeof(info)) || !info ||
                !OGSReadMemory(info + 0x18, &owner, sizeof(owner)) ||
                !OGSReadMemory(info + 0x30, &definition, sizeof(definition)) ||
                !OGSReadMemory(info + 0x40, &foundToken, sizeof(foundToken)) ||
                !OGSReadMemory(info + 0x4A, &foundCount, sizeof(foundCount)) ||
                owner != klass || definition != expectedDefinition ||
                foundToken != token || foundCount != parameterCount) continue;
            status = 5u; // matched identity, check writable mapping
            if (!OGSIsWritableMappedSlot(info)) break;
            os_unfair_lock_lock(&gHookInstallLock);
            void *prior = __atomic_load_n((void **)info, __ATOMIC_ACQUIRE);
            void *original = __atomic_load_n(outOriginal, __ATOMIC_ACQUIRE);
            if (original == (void *)expectedEntry && prior == replacement) {
                status = 1u; // already hooked
            } else if (original == (void *)expectedEntry &&
                       prior == (void *)expectedEntry) {
                void *expected = prior;
                bool ok = __atomic_compare_exchange_n((void **)info, &expected,
                    replacement, false, __ATOMIC_RELEASE, __ATOMIC_RELAXED);
                status = ok ? 2u : 6u; // repaired or unsafe competing change
            } else {
                status = 6u; // foreign pointer / original mismatch
            }
            os_unfair_lock_unlock(&gHookInstallLock);
            break;
        }
    }
    __atomic_store_n(&gOGSMasterCacheStatus[index], status, __ATOMIC_RELEASE);
}

static void OGSRepairMasterReceiverCaches(void) {
    __atomic_fetch_add(&gOGSMasterCacheRounds, 1u, __ATOMIC_RELAXED);
    OGSRepairMasterReceiverCacheOne(0, 4821, 31022, 0x060002DAu, 1,
        0x0142800Cu, (void *)&hook_OnMasterSwitched1, (void **)&orig_OnMasterSwitch1);
    OGSRepairMasterReceiverCacheOne(1, 4894, 31665, 0x0600054Bu, 1,
        0x013DCE14u, (void *)&hook_OnMasterSwitched2, (void **)&orig_OnMasterSwitch2);
    OGSRepairMasterReceiverCacheOne(2, 4935, 31901, 0x06000623u, 1,
        0x0138E214u, (void *)&hook_OnMasterSwitched3, (void **)&orig_OnMasterSwitch3);
    OGSRepairMasterReceiverCacheOne(3, 4967, 32043, 0x060006ABu, 1,
        0x013C5ADCu, (void *)&hook_OnMasterSwitched4, (void **)&orig_OnMasterSwitch4);
    OGSRepairMasterReceiverCacheOne(4, 4968, 32078, 0x060006CEu, 1,
        0x013795F0u, (void *)&hook_OnMasterSwitched5, (void **)&orig_OnMasterSwitch5);
    OGSRepairMasterReceiverCacheOne(5, 4825, 31058, 0x060002FEu, 0,
        0x0138881Cu, (void *)&hook_GameLogicMasterSwitch,
        (void **)&orig_GameLogicMasterSwitch);
    // Metadata and native methodPointers verified from the actual fps IPA:
    // PhotonNetwork.LeaveRoom(bool) MD31543, MI28866, Type4884.
    OGSRepairMasterReceiverCacheOne(6, 4884, 31543, 0x060004D8u, 1,
        0x013D0604u, (void *)&hook_LeaveRoom, (void **)&orig_LeaveRoom);
    // WorkerInGame.OnDisconnectedFromPhoton() MD31024 MI29767 Type4821.
    OGSRepairMasterReceiverCacheOne(7, 4821, 31024, 0x060002DCu, 0,
        0x01428224u, (void *)&hook_WorkerInGameDisconnected,
        (void **)&orig_WorkerInGameDisconnected);
    // FPSWeapon.ShootBullet(Vector3,Vector3): MD30439 / MI27852 / Type4705.
    OGSRepairMasterReceiverCacheOne(8, 4705, 30439, 0x06000151u, 2,
        0x01381B50u, (void *)&hook_KnifeShoot29,
        (void **)&orig_KnifeShoot29);
    OGSRepairMasterReceiverCacheOne(9, 4705, 30438, 0x06000150u, 0,
        0x0137F584u, (void *)&hook_KnifeFire28,
        (void **)&orig_KnifeFire28);
    // FPSWeapon.Fire2 MD30430/MI27843, grenade type=5.
    OGSRepairMasterReceiverCacheOne(10, 4705, 30430, 0x06000148u, 0,
        0x01380B30u, (void *)&hook_OGSGrenadeFire2,
        (void **)&orig_OGSGrenadeFire2);
    // FPSWeapon.GrenadeShootm MD30435/MI27848.
    OGSRepairMasterReceiverCacheOne(11, 4705, 30435, 0x0600014Du, 0,
        0x01381160u, (void *)&hook_OGSGrenadeShoot,
        (void **)&orig_OGSGrenadeShoot);
}

// Stage 2: read-only Photon presence. No IL2CPP/Photon function calls
// from the UIKit timer. Verified fps 3.4.0 offsets:
// typeInfo->staticFields +0xB8 -> networkPeer +0x10;
// peer->currentRoom +0x158, peer->localPlayer +0x160;
// player->actorID +0x10. This is NOT proof of host authority.
static volatile uint32_t gOGSPresenceProbeCalls = 0;
static volatile uint32_t gOGSPresenceReadFailures = 0;
static volatile int32_t gOGSPresenceReadOnly = 0; // 0 unknown, 1 room seen, 2 room absent
static volatile int32_t gOGSPresenceActorID = 0;
// fps 3.4.0: currentRoom->masterActorID +0x48 (ARM64 game RVA 0x13F1FF4).
// Read-only Photon local state. Not confirmation of server-side authority.
static volatile int32_t gOGSLocalMasterActorID = 0; // zero means unknown
static volatile uint32_t gOGSLocalMasterSamples = 0;
static volatile uint32_t gOGSLocalMasterReadFailures = 0;
static volatile uint32_t gOGSLocalMasterChanges = 0;
// The last trustworthy room/master sample survives transient VM read errors;
// the displayed current MasterClient remains UNKNOWN during those errors.
static uintptr_t gOGSLastReliableRoomAddress = 0; // UIKit timer thread only
static int32_t gOGSLastReliableMasterActor = 0;    // UIKit timer thread only
static volatile int32_t gOGSLastMasterFromActor = 0;
static volatile int32_t gOGSLastMasterToActor = 0;
static uint32_t gOGSPresenceNoRoomStreak = 0;

/*
 * Stage 13: read-only roster for Photon PUN classic fps 3.4.0.
 * The following RVAs/offsets are confirmed from the actual iOS ARM64 fps:
 *   PhotonNetwork.get_otherPlayers RVA 0x13CAF78 loads peer + 0x1B0;
 *   PhotonPlayer.get_ID RVA 0x13CC384 reads + 0x10;
 *   PhotonPlayer.get_NickName RVA 0x13D7534 loads string + 0x18;
 *   room + 0x48 is the observed MasterClient actor.
 * This is strictly Mach VM reading. No managed/Unity call on UIKit timer.
 * Read failures publish an empty roster instead of reusing stale peer ptrs.
 */
static volatile uint32_t gOGSRosterReadOK = 0;
static volatile uint32_t gOGSRosterReadFail = 0;
static volatile uint32_t gOGSRosterLastCount = 0;
static uintptr_t gOGSRosterLastRoom = 0; // UIKit timer only
static void OGSRefreshReadOnlyRoster(void) {
    OGSRoomSnapshot roster = {};
    uintptr_t typeSlot = OGSResolveRVA(RVA_PHOTON_NET_TYPEINFO);
    void *typeInfo = NULL, *fields = NULL, *netPeer = NULL;
    uintptr_t room = 0, others = 0;
    int32_t master = 0;
    if (!typeSlot ||
        !OGSReadPointer(typeSlot, &typeInfo) ||
        !OGSReadPointer((uintptr_t)typeInfo + 0xB8, &fields) ||
        !OGSReadPointer((uintptr_t)fields + 0x10, &netPeer) ||
        !OGSReadMemory((uintptr_t)netPeer + 0x158, &room, sizeof(room)) ||
        room < 0x100000000ULL ||
        !OGSReadMemory(room + 0x48, &master, sizeof(master)) ||
        master <= 0 || master >= 1000000 ||
        !OGSReadMemory((uintptr_t)netPeer + 0x1B0, &others, sizeof(others))) {
        gOGSRosterLastRoom = 0;
        OGSPublishSnapshotValue(&roster);
        __atomic_fetch_add(&gOGSRosterReadFail, 1u, __ATOMIC_RELAXED);
        return;
    }
    roster.inRoom = true;
    roster.roomAddress = room;
    int32_t me = __atomic_load_n(&gOGSPresenceActorID, __ATOMIC_ACQUIRE);
    roster.isMaster = me > 0 && master == me;
    if (others == 0) {
        gOGSRosterLastRoom = room;
        OGSPublishSnapshotValue(&roster);
        __atomic_store_n(&gOGSRosterLastCount, 0u, __ATOMIC_RELEASE);
        __atomic_fetch_add(&gOGSRosterReadOK, 1u, __ATOMIC_RELAXED);
        return;
    }
    uintptr_t count = 0;
    if (others < 0x100000000ULL ||
        !OGSReadMemory(others + 0x18, &count, sizeof(count)) ||
        count > OGS_MAX_PEERS) {
        OGSPublishSnapshotValue(&roster);
        __atomic_fetch_add(&gOGSRosterReadFail, 1u, __ATOMIC_RELAXED);
        return;
    }
    for (uintptr_t i = 0; i < count; ++i) {
        void *player = NULL, *nameObject = NULL;
        int32_t id = 0;
        if (!OGSReadPointer(others + 0x20 + i * sizeof(void *), &player) ||
            !OGSReadMemory((uintptr_t)player + 0x10, &id, sizeof(id)) ||
            id <= 0 || id >= 1000000 || id == me ||
            !OGSReadPointer((uintptr_t)player + 0x18, &nameObject)) continue;
        NSString *name = OGSReadIl2CppString(nameObject);
        if (!name.length) continue;
        OGSPeerSnapshot *p = &roster.peers[roster.count++];
        p->actorID = id;
        p->isHost = id == master;
        p->playerObject = NULL; // no managed pointers survive into UI snapshot
        snprintf(p->name, sizeof(p->name), "%s", name.UTF8String ?: "");
        OGSReadCachedPeerUserId(player, id, p->userId);
    }
    uintptr_t roomAfter = 0;
    if (!OGSReadMemory((uintptr_t)netPeer + 0x158, &roomAfter, sizeof(roomAfter)) ||
        roomAfter != room) {
        OGSRoomSnapshot emptyRoster = {};
        OGSPublishSnapshotValue(&emptyRoster);
        __atomic_fetch_add(&gOGSRosterReadFail, 1u, __ATOMIC_RELAXED);
        return;
    }
    gOGSRosterLastRoom = room;
    __atomic_store_n(&gOGSRosterLastCount, roster.count, __ATOMIC_RELEASE);
    __atomic_fetch_add(&gOGSRosterReadOK, 1u, __ATOMIC_RELAXED);
    OGSPublishSnapshotValue(&roster);
}



static void OGSRefreshReadOnlyPresence(void) {
    __atomic_fetch_add(&gOGSPresenceProbeCalls, 1u, __ATOMIC_RELAXED);
    uintptr_t slot = OGSResolveRVA(RVA_PHOTON_NET_TYPEINFO);
    void *typeInfo = NULL, *fields = NULL, *netPeer = NULL;
    if (!slot || !OGSReadPointer(slot, &typeInfo) ||
        !OGSReadPointer((uintptr_t)typeInfo + 0xB8, &fields) ||
        !OGSReadPointer((uintptr_t)fields + 0x10, &netPeer)) {
        __atomic_store_n(&gOGSPresenceReadOnly, 0, __ATOMIC_RELEASE);
        __atomic_store_n(&gOGSLocalMasterActorID, 0, __ATOMIC_RELEASE);
        __atomic_fetch_add(&gOGSPresenceReadFailures, 1u, __ATOMIC_RELAXED);
        gOGSPresenceNoRoomStreak = 0;
        return;
    }
    uintptr_t room = 0, local = 0;
    if (!OGSReadMemory((uintptr_t)netPeer + 0x158, &room, sizeof(room)) ||
        !OGSReadMemory((uintptr_t)netPeer + 0x160, &local, sizeof(local))) {
        __atomic_store_n(&gOGSPresenceReadOnly, 0, __ATOMIC_RELEASE);
        __atomic_store_n(&gOGSLocalMasterActorID, 0, __ATOMIC_RELEASE);
        __atomic_fetch_add(&gOGSPresenceReadFailures, 1u, __ATOMIC_RELAXED);
        gOGSPresenceNoRoomStreak = 0;
        return;
    }
    int32_t actor = 0;
    bool localValid = local > 0x100000000ULL &&
        OGSReadMemory(local + 0x10, &actor, sizeof(actor)) &&
        actor > 0 && actor < 1000000;
    if (room > 0x100000000ULL && localValid) {
        __atomic_store_n(&gOGSPresenceReadOnly, 1, __ATOMIC_RELEASE);
        __atomic_store_n(&gOGSPresenceActorID, actor, __ATOMIC_RELEASE);
        if (__atomic_load_n(&gOGSAutoEnabled, __ATOMIC_ACQUIRE)) {
            bool mismatch = false;
            os_unfair_lock_lock(&gStateLock);
            mismatch = gOGSAutoRoom != room || gOGSAutoOwner != actor;
            os_unfair_lock_unlock(&gStateLock);
            if (mismatch) OGSDisarmAutoRoom();
        }
        // Pure VM read: safe even when Cash/Chat update callbacks do not run.
        // No invocation of a Photon getter or setter on the UIKit thread.
        int32_t observedMaster = 0;
        bool validMaster = OGSReadMemory(room + 0x48, &observedMaster, sizeof(observedMaster)) &&
            observedMaster > 0 && observedMaster < 1000000;
        if (gOGSLastReliableRoomAddress != room) {
            gOGSLastReliableRoomAddress = room;
            gOGSLastReliableMasterActor = 0;
        }
        if (validMaster) {
            int32_t previous = gOGSLastReliableMasterActor;
            gOGSLastReliableMasterActor = observedMaster;
            __atomic_store_n(&gOGSLocalMasterActorID, observedMaster, __ATOMIC_RELEASE);
            if (previous > 0 && previous != observedMaster) {
                __atomic_store_n(&gOGSLastMasterFromActor, previous, __ATOMIC_RELEASE);
                __atomic_store_n(&gOGSLastMasterToActor, observedMaster, __ATOMIC_RELEASE);
                // Events preceding detection are correlation clues, not
                // proof of which client or packet caused the transfer.
                double observedAt = CFAbsoluteTimeGetCurrent();
                os_unfair_lock_lock(&gStateLock);
                gOGSLastTransitionEventTrail[0] = '\0';
                for (uint64_t i = 0; i < 6 && i < gOGSNetTrailWrites; ++i) {
                    size_t slotIndex = (size_t)((gOGSNetTrailWrites - 1 - i) % OGS_NET_TRAIL_CAPACITY);
                    double millis = (observedAt - gOGSNetTrailTimes[slotIndex]) * 1000.0;
                    if (millis < 0.0 || millis > 5000.0) continue;
                    size_t used = strlen(gOGSLastTransitionEventTrail);
                    if (used + 24 >= sizeof(gOGSLastTransitionEventTrail)) break;
                    snprintf(gOGSLastTransitionEventTrail + used,
                             sizeof(gOGSLastTransitionEventTrail) - used,
                             "%s%u@%.0fms", used ? ", " : "",
                             (unsigned)gOGSNetTrailCodes[slotIndex], millis);
                }
                os_unfair_lock_unlock(&gStateLock);
                __atomic_fetch_add(&gOGSLocalMasterChanges, 1u, __ATOMIC_RELAXED);
            }
            __atomic_fetch_add(&gOGSLocalMasterSamples, 1u, __ATOMIC_RELAXED);
        } else {
            __atomic_store_n(&gOGSLocalMasterActorID, 0, __ATOMIC_RELEASE);
            __atomic_fetch_add(&gOGSLocalMasterReadFailures, 1u, __ATOMIC_RELAXED);
        }
        __atomic_store_n(&gOGS.inRoom, true, __ATOMIC_RELEASE);
        gOGSPresenceNoRoomStreak = 0;
        os_unfair_lock_lock(&gStateLock);
        if (gOGS.roomEnterTime <= 0.0)
            gOGS.roomEnterTime = CFAbsoluteTimeGetCurrent();
        os_unfair_lock_unlock(&gStateLock);
    } else if (room == 0 && ++gOGSPresenceNoRoomStreak >= 4) {
        if (__atomic_load_n(&gOGSPresenceReadOnly, __ATOMIC_ACQUIRE) == 1)
            __atomic_fetch_add(&gOGSObservedRoomDisappearances, 1u,
                               __ATOMIC_RELAXED);
        OGSDisarmAutoRoom();
        __atomic_store_n(&gOGSPresenceReadOnly, 2, __ATOMIC_RELEASE);
        gOGSLastReliableRoomAddress = 0;
        gOGSLastReliableMasterActor = 0;
        __atomic_store_n(&gOGSPresenceActorID, 0, __ATOMIC_RELEASE);
        __atomic_store_n(&gOGSLocalMasterActorID, 0, __ATOMIC_RELEASE);
        __atomic_store_n(&gOGS.inRoom, false, __ATOMIC_RELEASE);
        __atomic_store_n(&gOGS.isMaster, false, __ATOMIC_RELEASE);
        __atomic_store_n(&gOGS.heldMasterStably, false, __ATOMIC_RELEASE);
        os_unfair_lock_lock(&gStateLock);
        gOGS.roomEnterTime = 0.0;
        gOGS.masterAcquiredTime = 0.0;
        os_unfair_lock_unlock(&gStateLock);
    } else {
        __atomic_store_n(&gOGSPresenceReadOnly, 0, __ATOMIC_RELEASE);
        __atomic_store_n(&gOGSLocalMasterActorID, 0, __ATOMIC_RELEASE);
        if (room != 0) gOGSPresenceNoRoomStreak = 0;
    }
}

// OGS62: single-tap, single-message shortcut using the original chat sender.
static const uintptr_t kOGS62ChatUpdateSlot = 0x0238FCE8u;
static const uintptr_t kOGS62ChatUpdateEntry = 0x0139E334u;
static const uintptr_t kOGS62ChatSendSlot = 0x0238FCF8u;
static const uintptr_t kOGS62ChatSendEntry = 0x013A8C68u;
static const uintptr_t kOGS62NameSlot = 0x02390760u;
static const uintptr_t kOGS62NameEntry = 0x013CADC4u;
static const NSUInteger kOGS62MaxMessageUnits = 1024;
static Update0Fn gOGS62OriginalChatUpdate = nullptr;
static os_unfair_lock gOGS62ChatLock = OS_UNFAIR_LOCK_INIT;
static NSString *gOGS62PendingMessage = nil;
static uintptr_t gOGS62PendingRoom = 0, gOGS62ActiveRoom = 0;
static int32_t gOGS62PendingActor = 0, gOGS62ActiveActor = 0;
static double gOGS62QueuedAt = 0, gOGS62LastFrame = 0;
static bool gOGS64StockPanelVisible = false; // gOGS62ChatLock; visibility only
static bool gOGS64StockPanelKnown = false;

// OGS66: a bounded, volatile history of the last 50 messages delivered
// to this client in this room. Independent of persistent archive settings.
// Protected by gOGS62ChatLock. No network requests or file writes here.
static NSMutableArray<NSDictionary<NSString *, NSString *> *> *gOGS65RecentChat = nil;
static uintptr_t gOGS65RecentRoom = 0;
static int32_t gOGS65RecentActor = 0;
static const NSUInteger kOGS66HistoryLimit = 50;
static NSString * const kOGS66HistoryChanged = @"ogs66.recent-chat-changed";
static volatile uint32_t gOGS66HistoryViewer = 0;
static volatile uint32_t gOGS66HistoryNotificationPending = 0;

// Coalesce UI notifications. No work is scheduled unless the history is open.
static void OGS66SignalHistoryChanged(void) {
    if (!__atomic_load_n(&gOGS66HistoryViewer, __ATOMIC_ACQUIRE)) return;
    uint32_t expected = 0;
    if (!__atomic_compare_exchange_n(&gOGS66HistoryNotificationPending, &expected, 1u,
        false, __ATOMIC_ACQ_REL, __ATOMIC_RELAXED)) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        __atomic_store_n(&gOGS66HistoryNotificationPending, 0u, __ATOMIC_RELEASE);
        if (__atomic_load_n(&gOGS66HistoryViewer, __ATOMIC_ACQUIRE))
            [NSNotificationCenter.defaultCenter postNotificationName:kOGS66HistoryChanged object:nil];
    });
}

static void OGS65BindRecentRoomLocked(uintptr_t room, int32_t actor) {
    if (gOGS65RecentRoom != room || gOGS65RecentActor != actor) {
        gOGS65RecentChat = nil;
        gOGS65RecentRoom = room;
        gOGS65RecentActor = actor;
        OGS66SignalHistoryChanged();
    }
}
static void OGS65RememberDeliveredChat(uintptr_t room, int32_t actor, NSString *name, NSString *message) {
    if (!room || actor <= 0 || !message.length) return;
    NSDictionary *entry = @{@"name":name ?: @"", @"message":message};
    os_unfair_lock_lock(&gOGS62ChatLock);
    OGS65BindRecentRoomLocked(room, actor);
    if (!gOGS65RecentChat) gOGS65RecentChat = [NSMutableArray arrayWithCapacity:kOGS66HistoryLimit];
    if (gOGS65RecentChat.count >= kOGS66HistoryLimit) [gOGS65RecentChat removeObjectAtIndex:0];
    [gOGS65RecentChat addObject:entry];
    os_unfair_lock_unlock(&gOGS62ChatLock);
    OGS66SignalHistoryChanged();
}
static NSArray<NSDictionary<NSString *, NSString *> *> *OGS65RecentChatSnapshot(uintptr_t room, int32_t actor) {
    os_unfair_lock_lock(&gOGS62ChatLock);
    NSArray *snapshot = room && actor > 0 && room == gOGS65RecentRoom && actor == gOGS65RecentActor ?
        [gOGS65RecentChat copy] : nil;
    os_unfair_lock_unlock(&gOGS62ChatLock);
    return snapshot ?: @[];
}
// RoomController.ShowScoreboard toggles its byte at +0xF8 in fps 3.4.0.
// Sample the live chat component's RoomController reference, not a retained
// managed object. Check the class identity and boolean range before use.
static bool OGS64SampleStockPanel(void *chat, bool *shown) {
    uintptr_t controller = 0, cache = 0, expectedClass = 0, actualClass = 0;
    uint8_t scoreboard = 0, buy = 0, options = 0;
    if (!chat ||
        !OGSReadMemory((uintptr_t)chat + 0x128u, &controller, sizeof(controller)) ||
        controller < 0x100000000ULL ||
        !OGSReadMemory(OGSResolveRVA(0x02813CE8u), &cache, sizeof(cache)) || !cache ||
        !OGSReadMemory(cache + (uintptr_t)4640u * sizeof(void *), &expectedClass, sizeof(expectedClass)) ||
        !expectedClass || !OGSReadMemory(controller, &actualClass, sizeof(actualClass)) ||
        actualClass != expectedClass ||
        !OGSReadMemory(controller + 0xF8u, &scoreboard, sizeof(scoreboard)) ||
        !OGSReadMemory(controller + 0xFCu, &buy, sizeof(buy)) ||
        !OGSReadMemory(controller + 0xFDu, &options, sizeof(options)) ||
        scoreboard > 1 || buy > 1 || options > 1) return false;
    *shown = scoreboard || buy || options;
    return true;
}

static bool OGS64ShouldHideShortcuts(uintptr_t room, int32_t actor) {
    double now = CFAbsoluteTimeGetCurrent();
    os_unfair_lock_lock(&gOGS62ChatLock);
    bool hide = gOGS64StockPanelKnown && gOGS64StockPanelVisible &&
        gOGS62ActiveRoom == room && gOGS62ActiveActor == actor &&
        now >= gOGS62LastFrame && now - gOGS62LastFrame <= 2.0;
    os_unfair_lock_unlock(&gOGS62ChatLock);
    return hide;
}
static NSString *gOGS62Notice = nil;
static uint64_t gOGS62NoticeVersion = 0;

static void OGS62ChatNotice(NSString *notice) {
    os_unfair_lock_lock(&gOGS62ChatLock);
    gOGS62Notice = notice;
    ++gOGS62NoticeVersion;
    os_unfair_lock_unlock(&gOGS62ChatLock);
}

static bool OGS62CheckEntry(uintptr_t slotRVA, uintptr_t entryRVA) {
    uintptr_t slot = OGSResolveRVA(slotRVA), entry = OGSResolveRVA(entryRVA);
    void *actual = nullptr;
    return slot && entry && OGSReadPointer(slot, &actual) &&
           (uintptr_t)actual == entry && OGSIsExecutableGameAddress(entry);
}

static bool OGS62QueueChat(NSString *message, uintptr_t room, int32_t actor) {
    if (!message.length || message.length > kOGS62MaxMessageUnits ||
        ![[message stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] length]) {
        OGS62ChatNotice(@"اكتب رسالة غير فارغة، بحد أقصى 1024 وحدة نصية");
        return false;
    }
    double now = CFAbsoluteTimeGetCurrent();
    os_unfair_lock_lock(&gOGS62ChatLock);
    bool ready = room && actor > 0 && gOGS62ActiveRoom == room &&
                 gOGS62ActiveActor == actor && gOGS62LastFrame > 0 &&
                 now >= gOGS62LastFrame && now - gOGS62LastFrame <= 2.0 &&
                 !gOGS62PendingMessage;
    if (ready) {
        gOGS62PendingMessage = [message copy];
        gOGS62PendingRoom = room;
        gOGS62PendingActor = actor;
        gOGS62QueuedAt = now;
    }
    os_unfair_lock_unlock(&gOGS62ChatLock);
    if (!ready) OGS62ChatNotice(@"الشات غير جاهز أو توجد رسالة قيد المعالجة");
    return ready;
}

// The live chat instance is supplied by Unity itself, never retained across frames.
static void OGS62ChatUpdate(void *self, void *method) {
    Update0Fn original = __atomic_load_n(&gOGS62OriginalChatUpdate, __ATOMIC_ACQUIRE);
    if (!original) return;
    original(self, method);
    @autoreleasepool {
        uintptr_t room = 0;
        int32_t actor = 0, master = 0;
        bool active = self && OGSReadAutoRoom(&room, &actor, &master);
        bool panelVisible = false;
        bool panelKnown = active && OGS64SampleStockPanel(self, &panelVisible);
        double now = CFAbsoluteTimeGetCurrent();
        os_unfair_lock_lock(&gOGS62ChatLock);
        gOGS64StockPanelKnown = panelKnown;
        gOGS64StockPanelVisible = panelVisible;
        OGS65BindRecentRoomLocked(active ? room : 0, active ? actor : 0);
        gOGS62ActiveRoom = active ? room : 0;
        gOGS62ActiveActor = active ? actor : 0;
        gOGS62LastFrame = now;
        NSString *message = gOGS62PendingMessage;
        bool valid = message && active && room == gOGS62PendingRoom &&
            actor == gOGS62PendingActor && now >= gOGS62QueuedAt &&
            now - gOGS62QueuedAt <= 5.0;
        gOGS62PendingMessage = nil;
        gOGS62PendingRoom = 0;
        gOGS62PendingActor = 0;
        gOGS62QueuedAt = 0;
        os_unfair_lock_unlock(&gOGS62ChatLock);
        if (!message) return;
        if (!valid || !OGS62CheckEntry(kOGS62ChatSendSlot, kOGS62ChatSendEntry) ||
            !OGS62CheckEntry(kOGS62NameSlot, kOGS62NameEntry)) {
            OGS62ChatNotice(@"أُلغي الإرسال: تغيرت الجلسة أو لم يتطابق مسار الشات");
            return;
        }

        // These fields mirror the original OnGUI sender call in fps 3.4.0.
        uintptr_t localCharacter = 0;
        int32_t team = -1;
        if (!OGSReadMemory((uintptr_t)self + 0x128, &localCharacter, sizeof(localCharacter)) ||
            localCharacter < 0x100000000ULL ||
            !OGSReadMemory(localCharacter + 0x1B0, &team, sizeof(team)) ||
            team < 0 || team > 3) {
            OGS62ChatNotice(@"تعذر التحقق من لاعبك أو فريقك؛ لم تُرسل الرسالة");
            return;
        }
        typedef void *(*NameGetter)(const void *);
        typedef void (*OriginalSender)(void *, void *, void *, int32_t, bool, const void *);
        void *name = ((NameGetter)OGSResolveRVA(kOGS62NameEntry))(nullptr);
        if (!name || !OGSReadIl2CppString(name).length) {
            OGS62ChatNotice(@"تعذر قراءة اسمك الحالي؛ لم تُرسل الرسالة");
            return;
        }
        void *text = OGSManagedStringFromNSString(message);
        if (!text) {
            OGS62ChatNotice(@"تعذر تجهيز نص الرسالة؛ لم تُرسل");
            return;
        }
        // Recheck the same room immediately before submitting; no automatic retries.
        uintptr_t currentRoom = 0;
        int32_t currentActor = 0, currentMaster = 0;
        if (!OGSReadAutoRoom(&currentRoom, &currentActor, &currentMaster) ||
            currentRoom != room || currentActor != actor) {
            OGS62ChatNotice(@"تغير الروم؛ أُلغي الإرسال");
            return;
        }
        ((OriginalSender)OGSResolveRVA(kOGS62ChatSendEntry))(
            self, name, text, team, false, nullptr);
        // Routine send submissions are intentionally silent (OGS63).
    }
}

static void OGSRepairQuickChatCache(void) {
    // Match class, method definition, token, ABI arity and original entry.
    // Never use the obsolete Stage22 chat slots.
    uintptr_t cache = 0, klass = 0, methods = 0, metadata = 0, header = 0;
    uint16_t count = 0;
    uint32_t methodsOffset = 0;
    if (!OGSReadMemory(OGSResolveRVA(0x02813CE8u), &cache, sizeof(cache)) || !cache ||
        !OGSReadMemory(cache + (uintptr_t)4635u * sizeof(void *), &klass, sizeof(klass)) || !klass ||
        !OGSReadMemory(klass + 0x98, &methods, sizeof(methods)) || !methods ||
        !OGSReadMemory(klass + 0x110, &count, sizeof(count)) || !count || count > 1024 ||
        !OGSReadMemory(OGSResolveRVA(0x02813CD0u), &metadata, sizeof(metadata)) || !metadata ||
        !OGSReadMemory(OGSResolveRVA(0x02813CD8u), &header, sizeof(header)) || !header ||
        !OGSReadMemory(header + 0x30, &methodsOffset, sizeof(methodsOffset))) return;
    uintptr_t expected = OGSResolveRVA(kOGS62ChatUpdateEntry);
    uintptr_t definition = metadata + methodsOffset + (uintptr_t)30013u * 52u;
    if (!expected) return;
    for (uint16_t i = 0; i < count; ++i) {
        uintptr_t info = 0, owner = 0, def = 0;
        uint32_t token = 0;
        uint8_t arity = 255;
        if (!OGSReadMemory(methods + (uintptr_t)i * sizeof(void *), &info, sizeof(info)) ||
            !info || !OGSReadMemory(info + 0x18, &owner, sizeof(owner)) ||
            !OGSReadMemory(info + 0x30, &def, sizeof(def)) ||
            !OGSReadMemory(info + 0x40, &token, sizeof(token)) ||
            !OGSReadMemory(info + 0x4A, &arity, sizeof(arity)) ||
            owner != klass || def != definition || token != 0x06000080u || arity != 0) continue;
        if (!OGSIsWritableMappedSlot(info)) return;
        os_unfair_lock_lock(&gHookInstallLock);
        void *prior = __atomic_load_n((void **)info, __ATOMIC_ACQUIRE);
        Update0Fn original = __atomic_load_n(&gOGS62OriginalChatUpdate, __ATOMIC_ACQUIRE);
        if ((uintptr_t)prior == expected && (uintptr_t)original == expected) {
            void *old = prior;
            __atomic_compare_exchange_n((void **)info, &old, (void *)&OGS62ChatUpdate,
                                         false, __ATOMIC_RELEASE, __ATOMIC_RELAXED);
        }
        os_unfair_lock_unlock(&gHookInstallLock);
        return;
    }
}

static void OGS62InstallChatShortcut(void) {
    uintptr_t slot = OGSResolveRVA(kOGS62ChatUpdateSlot);
    uintptr_t entry = OGSResolveRVA(kOGS62ChatUpdateEntry);
    void *actual = nullptr;
    if (slot && entry && OGSReadPointer(slot, &actual) &&
        ((uintptr_t)actual == entry || actual == (void *)&OGS62ChatUpdate) &&
        OGS62CheckEntry(kOGS62ChatSendSlot, kOGS62ChatSendEntry) &&
        OGS62CheckEntry(kOGS62NameSlot, kOGS62NameEntry) &&
        OGSInstallPointerSlotHook(kOGS62ChatUpdateSlot, (void *)&OGS62ChatUpdate,
                                   (void **)&gOGS62OriginalChatUpdate)) {
        OGSRepairQuickChatCache();
    }
}

// OGS63: opt-in local archive of messages delivered to the stock chat display.
// fps 3.4.0 metadata MD30016, token 0x06000083, four parameters.
// Never alter, suppress, resend or capture other teams' private messages.
static const uintptr_t kOGS63ReceiveSlot = 0x0238FD00u;
static const uintptr_t kOGS63ReceiveEntry = 0x013A8EC0u;
static SendChatRemoteFn gOGS63OriginalReceive = nullptr;
static volatile uint32_t gOGS63ArchiveEnabled = 0;
static volatile uint32_t gOGS63ArchiveInstalled = 0;
static volatile uint32_t gOGS63ArchiveSeen = 0;
static volatile uint32_t gOGS63ArchiveError = 0;
static volatile uint32_t gOGS63ArchivePending = 0;
static volatile uint64_t gOGS63ArchiveGeneration = 0;
static NSString * const kOGS63ArchivePreference = @"ogs63.localChatArchive";
static NSString * const kOGS63OriginalChatPreference = @"ogs63.showOriginalChat";
static NSString * const kOGS63SavedNamesKey = @"ogs63.personalSavedNames";

static NSString *OGS63ReadText(void *object, int32_t maximum) {
    if ((uintptr_t)object < 0x100000000ULL) return nil;
    int32_t length = 0;
    if (!OGSReadMemory((uintptr_t)object + 0x10, &length, sizeof(length)) ||
        length <= 0 || length > maximum) return nil;
    NSMutableData *data = [NSMutableData dataWithLength:(NSUInteger)length * sizeof(unichar)];
    if (!OGSReadMemory((uintptr_t)object + 0x14, data.mutableBytes, data.length)) return nil;
    return [[NSString alloc] initWithCharacters:(const unichar *)data.bytes length:(NSUInteger)length];
}

static dispatch_queue_t OGS63ArchiveQueue(void) {
    static dispatch_queue_t queue;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ queue = dispatch_queue_create("ogs63.local-chat-text", DISPATCH_QUEUE_SERIAL); });
    return queue;
}
static NSURL *OGS63ArchiveDirectory(void) {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSURL *base = [[fm URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask] firstObject];
    return [base URLByAppendingPathComponent:@"OGSChatArchive" isDirectory:YES];
}
// RoomInfo.get_Name in fps 3.4.0 is a read of the room's string field.
static NSString *OGS63RoomDisplayName(uintptr_t room) {
    void *value = nullptr;
    if (room && OGSReadPointer(room + 0x40u, &value)) {
        NSString *name = OGS63ReadText(value, 4096);
        if (name.length) return name;
    }
    return @"روم غير معروف";
}

// Keep a bounded, Unicode-safe filename component. Do not interpret a room
// name as a path, and do not split a grapheme or an emoji sequence.
static NSString *OGS63ArchiveRoomLabel(NSString *name) {
    NSMutableCharacterSet *unsafe = [NSCharacterSet.controlCharacterSet mutableCopy];
    [unsafe addCharactersInString:@"/\\:*?\"<>|"];
    NSString *clean = [[name componentsSeparatedByCharactersInSet:unsafe]
        componentsJoinedByString:@" "];
    clean = [clean stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!clean.length) return @"روم غير معروف";
    NSMutableString *bounded = [NSMutableString string];
    __block NSUInteger bytes = 0;
    [clean enumerateSubstringsInRange:NSMakeRange(0, clean.length)
        options:NSStringEnumerationByComposedCharacterSequences
        usingBlock:^(NSString *part, __unused NSRange range, __unused NSRange enclosing, BOOL *stop) {
            NSUInteger count = [part lengthOfBytesUsingEncoding:NSUTF8StringEncoding];
            if (bytes + count > 120u) { *stop = YES; return; }
            [bounded appendString:part]; bytes += count;
        }];
    return bounded.length ? bounded : @"روم غير معروف";
}

static void OGS63ArchiveWrite(NSString *sender, NSString *message, NSDate *date,
                              NSString *roomName, uintptr_t room, int32_t actor) {
    uint64_t generation = __atomic_load_n(&gOGS63ArchiveGeneration, __ATOMIC_ACQUIRE);
    if (!sender.length || !message.length) return;
    uint32_t waiting = __atomic_add_fetch(&gOGS63ArchivePending, 1u, __ATOMIC_RELAXED);
    if (waiting > 128u) {
        __atomic_sub_fetch(&gOGS63ArchivePending, 1u, __ATOMIC_RELAXED);
        __atomic_store_n(&gOGS63ArchiveError, 1u, __ATOMIC_RELEASE);
        return;
    }
    dispatch_async(OGS63ArchiveQueue(), ^{
        @autoreleasepool {
            @try {
                NSFileManager *fm = NSFileManager.defaultManager;
                NSURL *dir = OGS63ArchiveDirectory();
                NSError *error = nil;
                if (!dir || ![fm createDirectoryAtURL:dir withIntermediateDirectories:YES
                    attributes:@{NSFileProtectionKey:NSFileProtectionCompleteUntilFirstUserAuthentication}
                    error:&error]) {
                    __atomic_store_n(&gOGS63ArchiveError, 1u, __ATOMIC_RELEASE);
                } else {
                    [dir setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];
                    NSDateFormatter *format = [[NSDateFormatter alloc] init];
                    format.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
                    format.calendar = [[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian];
                    format.timeZone = NSTimeZone.localTimeZone;
                    format.dateFormat = @"yyyy-MM-dd";
                    NSString *day = [format stringFromDate:date];
                    format.dateFormat = @"HH-mm-ss";
                    NSString *fileTime = [format stringFromDate:date];
                    format.dateFormat = @"HH:mm:ss";
                    NSString *stamp = [format stringFromDate:date];
                    // State belongs exclusively to the serial archive queue.
                    // New room, day, recording session or process gets a new file.
                    static NSString *activeDay = nil, *activeName = nil;
                    static NSURL *activeFile = nil;
                    static uintptr_t activeRoom = 0;
                    static int32_t activeActor = 0;
                    static uint64_t activeGeneration = 0;
                    NSString *label = OGS63ArchiveRoomLabel(roomName);
                    if (!activeFile || activeRoom != room || activeActor != actor ||
                        activeGeneration != generation || ![activeDay isEqualToString:day] ||
                        ![activeName isEqualToString:roomName]) {
                        NSString *base = [NSString stringWithFormat:@"%@ — %@ — %@", label, day, fileTime];
                        NSURL *candidate = [dir URLByAppendingPathComponent:[base stringByAppendingPathExtension:@"txt"]];
                        if ([fm fileExistsAtPath:candidate.path]) {
                            NSString *suffix = [NSUUID.UUID.UUIDString substringToIndex:8];
                            candidate = [dir URLByAppendingPathComponent:
                                [[base stringByAppendingFormat:@" — %@",suffix] stringByAppendingPathExtension:@"txt"]];
                        }
                        activeFile = candidate;
                        activeDay = [day copy]; activeName = [roomName copy];
                        activeRoom = room; activeActor = actor; activeGeneration = generation;
                    }
                    NSURL *url = activeFile;
                    BOOL newFile = ![fm fileExistsAtPath:url.path];
                    NSString *line = [NSString stringWithFormat:@"[%@] %@: %@\n", stamp, sender, message];
                    if (newFile) line = [NSString stringWithFormat:
                        @"الروم: %@\nبداية التسجيل: %@ %@\n\n%@", label, day, stamp, line];
                    NSData *bytes = [line dataUsingEncoding:NSUTF8StringEncoding];
                    if (!bytes) {
                        __atomic_store_n(&gOGS63ArchiveError, 1u, __ATOMIC_RELEASE);
                    } else {
                        if (![fm fileExistsAtPath:url.path])
                            [fm createFileAtPath:url.path contents:nil attributes:
                                @{NSFileProtectionKey:NSFileProtectionCompleteUntilFirstUserAuthentication}];
                        NSDictionary *attributes = [fm attributesOfItemAtPath:url.path error:nil];
                        unsigned long long size = [attributes[NSFileSize] unsignedLongLongValue];
                        if (size + bytes.length > 8ULL * 1024ULL * 1024ULL) {
                            __atomic_store_n(&gOGS63ArchiveError, 1u, __ATOMIC_RELEASE);
                        } else {
                            NSFileHandle *file = [NSFileHandle fileHandleForWritingAtPath:url.path];
                            if (!file) __atomic_store_n(&gOGS63ArchiveError, 1u, __ATOMIC_RELEASE);
                            else {
                                @try { [file seekToEndOfFile]; [file writeData:bytes]; }
                                @finally { [file closeFile]; }
                            }
                        }
                    }
                }
            } @catch (__unused NSException *exception) {
                __atomic_store_n(&gOGS63ArchiveError, 1u, __ATOMIC_RELEASE);
            } @finally {
                __atomic_sub_fetch(&gOGS63ArchivePending, 1u, __ATOMIC_RELAXED);
            }
        }
    });
}

static void OGS63ReceiveChat(void *self, void *sender, void *message, int32_t team, bool isTeamChat, const void *method) {
    SendChatRemoteFn original = __atomic_load_n(&gOGS63OriginalReceive, __ATOMIC_ACQUIRE);
    if (!original) return;
    __atomic_store_n(&gOGS63ArchiveSeen, 1u, __ATOMIC_RELEASE);
    // Last-50 history is volatile and independent of archive recording.
    // With recording off there is still no file work.
    @autoreleasepool {
        uintptr_t room = 0;
        int32_t actor = 0, master = 0;
        bool eligible = self && OGSReadAutoRoom(&room, &actor, &master);
        // Mirror the original receiver's own team-visibility check.
        if (eligible && isTeamChat) {
            uintptr_t character = 0;
            int32_t localTeam = -1;
            eligible = OGSReadMemory((uintptr_t)self + 0x128u, &character, sizeof(character)) &&
                character >= 0x100000000ULL &&
                OGSReadMemory(character + 0x1B0u, &localTeam, sizeof(localTeam)) && localTeam == team;
        }
        NSString *name = eligible ? OGS63ReadText(sender, 4096) : nil;
        NSString *text = eligible ? OGS63ReadText(message, 4096) : nil;
        BOOL recording = __atomic_load_n(&gOGS63ArchiveEnabled, __ATOMIC_ACQUIRE) != 0;
        NSString *roomName = eligible && recording ? OGS63RoomDisplayName(room) : nil;
        original(self, sender, message, team, isTeamChat, method);
        uintptr_t afterRoom = 0;
        int32_t afterActor = 0, afterMaster = 0;
        if (eligible && text.length &&
            OGSReadAutoRoom(&afterRoom, &afterActor, &afterMaster) &&
            afterRoom == room && afterActor == actor) {
            OGS65RememberDeliveredChat(room, actor, name, text);
            if (recording && name.length &&
                __atomic_load_n(&gOGS63ArchiveEnabled, __ATOMIC_ACQUIRE))
                OGS63ArchiveWrite(name, text, [NSDate date], roomName, room, actor);
        }
    }
}

static void OGS63RepairArchiveCache(void) {
    if (!__atomic_load_n(&gOGS63ArchiveInstalled, __ATOMIC_ACQUIRE)) return;
    uintptr_t cache = 0, klass = 0, methods = 0, metadata = 0, header = 0;
    uint16_t count = 0; uint32_t methodsOffset = 0;
    if (!OGSReadMemory(OGSResolveRVA(0x02813CE8u), &cache, sizeof(cache)) || !cache ||
        !OGSReadMemory(cache + (uintptr_t)4635u * sizeof(void *), &klass, sizeof(klass)) || !klass ||
        !OGSReadMemory(klass + 0x98, &methods, sizeof(methods)) || !methods ||
        !OGSReadMemory(klass + 0x110, &count, sizeof(count)) || !count || count > 1024 ||
        !OGSReadMemory(OGSResolveRVA(0x02813CD0u), &metadata, sizeof(metadata)) || !metadata ||
        !OGSReadMemory(OGSResolveRVA(0x02813CD8u), &header, sizeof(header)) || !header ||
        !OGSReadMemory(header + 0x30, &methodsOffset, sizeof(methodsOffset))) return;
    uintptr_t expected = OGSResolveRVA(kOGS63ReceiveEntry);
    uintptr_t definition = metadata + methodsOffset + (uintptr_t)30016u * 52u;
    if (!expected) return;
    for (uint16_t i = 0; i < count; ++i) {
        uintptr_t info = 0, owner = 0, def = 0; uint32_t token = 0; uint8_t arity = 255;
        if (!OGSReadMemory(methods + (uintptr_t)i * sizeof(void *), &info, sizeof(info)) ||
            !info || !OGSReadMemory(info + 0x18, &owner, sizeof(owner)) ||
            !OGSReadMemory(info + 0x30, &def, sizeof(def)) ||
            !OGSReadMemory(info + 0x40, &token, sizeof(token)) ||
            !OGSReadMemory(info + 0x4A, &arity, sizeof(arity)) ||
            owner != klass || def != definition || token != 0x06000083u || arity != 4) continue;
        if (!OGSIsWritableMappedSlot(info)) return;
        os_unfair_lock_lock(&gHookInstallLock);
        void *prior = __atomic_load_n((void **)info, __ATOMIC_ACQUIRE);
        SendChatRemoteFn original = __atomic_load_n(&gOGS63OriginalReceive, __ATOMIC_ACQUIRE);
        if ((uintptr_t)prior == expected && (uintptr_t)original == expected) {
            void *old = prior;
            __atomic_compare_exchange_n((void **)info, &old, (void *)&OGS63ReceiveChat,
                                        false, __ATOMIC_RELEASE, __ATOMIC_RELAXED);
        }
        os_unfair_lock_unlock(&gHookInstallLock);
        return;
    }
}
static void OGS63InstallArchive(void) {
    uintptr_t slot = OGSResolveRVA(kOGS63ReceiveSlot);
    uintptr_t entry = OGSResolveRVA(kOGS63ReceiveEntry);
    void *actual = nullptr;
    if (slot && entry && OGSReadPointer(slot, &actual) &&
        ((uintptr_t)actual == entry || actual == (void *)&OGS63ReceiveChat) &&
        OGSInstallPointerSlotHook(kOGS63ReceiveSlot, (void *)&OGS63ReceiveChat,
                                 (void **)&gOGS63OriginalReceive)) {
        __atomic_store_n(&gOGS63ArchiveInstalled, 1u, __ATOMIC_RELEASE);
        OGS63RepairArchiveCache();
    }
}

static NSString *OGS63CurrentPersonalName(void) {
    uintptr_t room = 0, local = 0, afterRoom = 0;
    int32_t actor = 0, master = 0, actualActor = 0, afterActor = 0, afterMaster = 0;
    void *object = nullptr;
    if (!OGSReadAutoRoom(&room, &actor, &master)) return nil;
    void *peer = OGSGetNetworkingPeerSafe();
    if (!peer || !OGSReadMemory((uintptr_t)peer + 0x160u, &local, sizeof(local)) ||
        local < 0x100000000ULL ||
        !OGSReadMemory(local + 0x10u, &actualActor, sizeof(actualActor)) || actualActor != actor ||
        !OGSReadPointer(local + 0x18u, &object)) return nil;
    NSString *name = OGS63ReadText(object, 4096);
    if (!OGSReadAutoRoom(&afterRoom, &afterActor, &afterMaster) ||
        afterRoom != room || afterActor != actor) return nil;
    return name;
}
static NSArray<NSString *> *OGS63SavedNames(void) {
    NSArray *raw = [NSUserDefaults.standardUserDefaults arrayForKey:kOGS63SavedNamesKey];
    NSMutableArray<NSString *> *result = [NSMutableArray array];
    for (id item in raw) if ([item isKindOfClass:NSString.class] && [item length]) [result addObject:item];
    return result;
}

static void OGSInstallHooks(void) {
    if (!OGSFindGameImage()) return;
    OGS62InstallChatShortcut();
    OGS63InstallArchive();
    ogs46::install();
    OGSInstallPointerSlotHook(gOffsets.tblCashUpdate, (void *)&hook_CashUpdate, (void **)&orig_CashUpdate);
    // Stage 22: DO NOT hook the former "chat" slots! For this exact iOS
    // executable they are NamePickGui..ctor() and NetworkCharacter..ctor(),
    // NOT Chat.Update / SendChatRemote. No unverified replacement offset.
    __atomic_store_n(&gOGS.chatMode, 0, __ATOMIC_RELEASE);
    OGSInstallPointerSlotHook(gOffsets.tblOnDisconnect, (void *)&hook_OnPhotonPlayerDisconnected, (void **)&orig_OnDisconnect);
    if (!OGSInstallPointerSlotHook(gOffsets.tblOnEvent, (void *)&hook_OnEvent,
                                    (void **)&orig_OnEvent))
        __atomic_fetch_add(&gOGSOnEventInstallFailures, 1u, __ATOMIC_RELAXED);
    // Exact fps 3.4.0 RoomController.FixedUpdate MI30041 slot:
    // read-only observation forwarded to the original method once.
    uintptr_t clockSlot = OGSResolveRVA(kOGS57FixedUpdateSlot);
    uintptr_t clockEntry = OGSResolveRVA(kOGS57FixedUpdateEntry);
    void *clockPointer = nullptr;
    if (clockSlot && clockEntry &&
        OGSReadPointer(clockSlot, &clockPointer) &&
        (clockPointer == (void *)clockEntry ||
         clockPointer == (void *)&hook_OGS57RoomFixedUpdate)) {
        bool ok = OGSInstallPointerSlotHook(kOGS57FixedUpdateSlot,
            (void *)&hook_OGS57RoomFixedUpdate,
            (void **)&gOGS57OriginalFixedUpdate);
        __atomic_store_n(&gOGS57ClockHookActive, ok ? 1u : 0u,
                         __ATOMIC_RELEASE);
    }
    if (!OGSInstallPointerSlotHook(kOGSPhotonHandlerUpdateSlot,
                                    (void *)&hook_PhotonHandlerUpdate,
                                    (void **)&orig_PhotonHandlerUpdate))
        __atomic_fetch_add(&gOGSPhotonUpdateInstallFailures, 1u, __ATOMIC_RELAXED);
    else
        OGSRepairPhotonHandlerUpdateCache();

    // Strictly identify the original method ENTRY before hooking its slot.
    // A mismatch must leave the game's dispatch table untouched.
    uintptr_t responseSlot = OGSResolveRVA(kOGSOnOperationResponseSlot);
    uintptr_t responseEntry = OGSResolveRVA(kOGSOnOperationResponseEntry);
    void *actual = NULL;
    if (responseSlot && responseEntry &&
        OGSReadPointer(responseSlot, &actual) &&
        (actual == (void *)responseEntry || actual == (void *)&hook_OnOperationResponse)) {
        bool ok = OGSInstallPointerSlotHook(kOGSOnOperationResponseSlot,
                                            (void *)&hook_OnOperationResponse,
                                            (void **)&orig_OnOperationResponse);
        __atomic_store_n(&gOGSResponseHookStatus, ok ? 1u : 3u, __ATOMIC_RELEASE);
    } else {
        __atomic_store_n(&gOGSResponseHookStatus,
                          actual ? 2u : 3u, __ATOMIC_RELEASE);
    }
    // OGS40 moves KillPlayer to an on-demand, pre-sign native bridge.
    // Do not install the OGS39 pointer-table hook (status=2 on the device).
    OGSInstallPointerSlotHook(gOffsets.tblLeaveRoom, (void *)&hook_LeaveRoom, (void **)&orig_LeaveRoom);
    // FPSWeapon.ShootBullet: MI27852, method pointer slot = 0x2358400 + MI*8.
    OGSInstallPointerSlotHook(0x0238EA60u, (void *)&hook_KnifeShoot29,
                              (void **)&orig_KnifeShoot29);
    OGSInstallPointerSlotHook(0x0238EA58u, (void *)&hook_KnifeFire28,
                              (void **)&orig_KnifeFire28);
    OGSInstallPointerSlotHook(0x0238EA18u, (void *)&hook_OGSGrenadeFire2,
                              (void **)&orig_OGSGrenadeFire2);
    OGSInstallPointerSlotHook(0x0238EA40u, (void *)&hook_OGSGrenadeShoot,
                              (void **)&orig_OGSGrenadeShoot);
    // Verified Unity callback entry: WorkerInGame.OnDisconnectedFromPhoton.
    // Never suppress or mutate network disconnect handling.
    OGSInstallPointerSlotHook(0x02392638u,
        (void *)&hook_WorkerInGameDisconnected,
        (void **)&orig_WorkerInGameDisconnected);
    OGSInstallPointerSlotHook(gOffsets.tblType4995LeaveRoom, (void *)&hook_Type4995LeaveRoom, (void **)&orig_Type4995Leave);
    OGSInstallPointerSlotHook(gOffsets.tblOnMasterSwitched1, (void *)&hook_OnMasterSwitched1, (void **)&orig_OnMasterSwitch1);
    OGSInstallPointerSlotHook(gOffsets.tblOnMasterSwitched2, (void *)&hook_OnMasterSwitched2, (void **)&orig_OnMasterSwitch2);
    OGSInstallPointerSlotHook(gOffsets.tblOnMasterSwitched3, (void *)&hook_OnMasterSwitched3, (void **)&orig_OnMasterSwitch3);
    OGSInstallPointerSlotHook(gOffsets.tblOnMasterSwitched4, (void *)&hook_OnMasterSwitched4, (void **)&orig_OnMasterSwitch4);
    OGSInstallPointerSlotHook(gOffsets.tblOnMasterSwitched5, (void *)&hook_OnMasterSwitched5, (void **)&orig_OnMasterSwitch5);
    // Sixth receiver has ABI (self, MethodInfo*), without PhotonPlayer*.
    OGSInstallPointerSlotHook(0x0238EEA8u, (void *)&hook_GameLogicMasterSwitch,
                              (void **)&orig_GameLogicMasterSwitch);
    // Stage23 already repaired cached PhotonHandler.Update. Repair only the
    // six MasterClient notification receivers without touching Event203.
    OGSRepairMasterReceiverCaches();
}

// ============================================================
// MARK: - ModMenu UI Implementation
// ============================================================
// OGS66: native, self-sizing chat history; long-press copies the exact text.
@interface OGS66ChatCell : UITableViewCell
@property (strong, nonatomic) UILabel *senderLabel;
@property (strong, nonatomic) UILabel *messageLabel;
@end
@implementation OGS66ChatCell
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    if ((self = [super initWithStyle:style reuseIdentifier:reuseIdentifier])) {
        self.backgroundColor = UIColor.clearColor;
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        self.senderLabel = [[UILabel alloc] init];
        self.senderLabel.font = [UIFont systemFontOfSize:10 weight:UIFontWeightSemibold];
        self.senderLabel.textColor = [UIColor colorWithWhite:0.67 alpha:1];
        self.senderLabel.numberOfLines = 0;
        self.senderLabel.textAlignment = NSTextAlignmentNatural;
        self.messageLabel = [[UILabel alloc] init];
        self.messageLabel.font = [UIFont systemFontOfSize:13];
        self.messageLabel.textColor = UIColor.whiteColor;
        self.messageLabel.numberOfLines = 0;
        self.messageLabel.lineBreakMode = NSLineBreakByCharWrapping;
        self.messageLabel.textAlignment = NSTextAlignmentNatural;
        UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[self.senderLabel,self.messageLabel]];
        stack.axis = UILayoutConstraintAxisHorizontal;
        stack.alignment = UIStackViewAlignmentTop;
        stack.spacing = 8;
        stack.semanticContentAttribute = UISemanticContentAttributeForceLeftToRight;
        self.senderLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightSemibold];
        self.senderLabel.numberOfLines = 1;
        self.senderLabel.adjustsFontSizeToFitWidth = YES;
        self.senderLabel.minimumScaleFactor = .7;
        [self.senderLabel setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
        NSLayoutConstraint *nameWidth = [self.senderLabel.widthAnchor constraintEqualToConstant:92];
        nameWidth.priority = UILayoutPriorityDefaultHigh;
        nameWidth.active = YES;
        stack.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:stack];
        [NSLayoutConstraint activateConstraints:@[
            [stack.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:10],
            [stack.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-10],
            [stack.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:4],
            [stack.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-4]]];
    }
    return self;
}
@end

@interface OGS66ChatController : UIViewController <UITableViewDataSource,UITableViewDelegate,UITextFieldDelegate>
@property (assign, nonatomic) uintptr_t room;
@property (assign, nonatomic) int32_t actor;
@property (strong, nonatomic) UITableView *history;
@property (strong, nonatomic) UITextField *composer;
@property (strong, nonatomic) UILabel *status;
@property (strong, nonatomic) UIView *panel;
@property (strong, nonatomic) UIView *writingBar;
@property (strong, nonatomic) NSLayoutConstraint *safeBottom;
@property (strong, nonatomic) NSLayoutConstraint *dockHeight;
@property (strong, nonatomic) UIButton *collapseHistoryButton;
@property (assign, nonatomic) BOOL historyCollapsed;
@property (copy, nonatomic) NSArray<NSDictionary<NSString *,NSString *> *> *entries;
@property (assign, nonatomic) BOOL deferredRefresh;
@property (assign, nonatomic) BOOL closing;
@property (assign, nonatomic) BOOL focusedOnce;
@end

@implementation OGS66ChatController
- (BOOL)roomIsCurrent {
    uintptr_t currentRoom = 0; int32_t currentActor = 0, master = 0;
    return OGSReadAutoRoom(&currentRoom,&currentActor,&master) &&
        currentRoom == self.room && currentActor == self.actor;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.clearColor;
    self.panel = [[UIView alloc] init];
    self.panel.translatesAutoresizingMaskIntoConstraints = NO;
    self.panel.backgroundColor = [UIColor colorWithRed:.09 green:.10 blue:.12 alpha:.94];
    self.panel.layer.cornerRadius = 9;
    self.panel.layer.borderWidth = .5;
    self.panel.layer.borderColor = [UIColor colorWithWhite:.7 alpha:.35].CGColor;
    self.panel.clipsToBounds = YES;
    [self.view addSubview:self.panel];

    UIButton *close = [UIButton buttonWithType:UIButtonTypeSystem];
    [close setTitle:@"إغلاق" forState:UIControlStateNormal];
    close.titleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
    [close addTarget:self action:@selector(closeChat) forControlEvents:UIControlEventTouchUpInside];
    UIButton *hideKeyboard = [UIButton buttonWithType:UIButtonTypeSystem];
    [hideKeyboard setTitle:@"⌄" forState:UIControlStateNormal];
    hideKeyboard.titleLabel.font = [UIFont boldSystemFontOfSize:20];
    hideKeyboard.accessibilityLabel = @"إخفاء لوحة المفاتيح";
    [hideKeyboard addTarget:self action:@selector(hideKeyboard) forControlEvents:UIControlEventTouchUpInside];
    self.status = [[UILabel alloc] init];
    self.status.font = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
    self.status.textColor = UIColor.whiteColor;
    self.status.textAlignment = NSTextAlignmentCenter;
    self.status.adjustsFontSizeToFitWidth = YES;
    self.status.minimumScaleFactor = .8;
    self.collapseHistoryButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.collapseHistoryButton setTitle:@"طي" forState:UIControlStateNormal];
    self.collapseHistoryButton.titleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
    self.collapseHistoryButton.accessibilityLabel = @"طي سجل الرسائل";
    [self.collapseHistoryButton addTarget:self action:@selector(toggleChatHistory) forControlEvents:UIControlEventTouchUpInside];
    UIStackView *header = [[UIStackView alloc] initWithArrangedSubviews:@[close,self.status,self.collapseHistoryButton,hideKeyboard]];
    header.axis = UILayoutConstraintAxisHorizontal;
    header.alignment = UIStackViewAlignmentCenter;
    header.spacing = 6;

    self.history = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.history.backgroundColor = UIColor.clearColor;
    self.history.separatorColor = [UIColor colorWithWhite:1 alpha:.10];
    self.history.rowHeight = UITableViewAutomaticDimension;
    self.history.estimatedRowHeight = 25;
    self.history.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    self.history.alwaysBounceVertical = YES;
    self.history.dataSource = self;
    self.history.delegate = self;
    [self.history registerClass:OGS66ChatCell.class forCellReuseIdentifier:@"chat"];
    self.history.tableFooterView = [[UIView alloc] initWithFrame:CGRectZero];

    self.composer = [[UITextField alloc] init];
    self.composer.borderStyle = UITextBorderStyleRoundedRect;
    self.composer.backgroundColor = UIColor.whiteColor;
    self.composer.textColor = UIColor.blackColor;
    self.composer.font = [UIFont systemFontOfSize:17];
    self.composer.attributedPlaceholder = [[NSAttributedString alloc] initWithString:@"اكتب رسالتك هنا"
        attributes:@{NSForegroundColorAttributeName:[UIColor colorWithWhite:.43 alpha:1]}];
    self.composer.textAlignment = NSTextAlignmentNatural;
    self.composer.autocorrectionType = UITextAutocorrectionTypeNo;
    self.composer.clearButtonMode = UITextFieldViewModeWhileEditing;
    self.composer.returnKeyType = UIReturnKeySend;
    self.composer.delegate = self;
    self.composer.keyboardAppearance = UIKeyboardAppearanceDark;
    [self.composer setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [self.composer setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    UIButton *send = [UIButton buttonWithType:UIButtonTypeSystem];
    [send setTitle:@"إرسال" forState:UIControlStateNormal];
    send.titleLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
    [send setTitleColor:[UIColor colorWithRed:0 green:.48 blue:1 alpha:1] forState:UIControlStateNormal];
    [send addTarget:self action:@selector(sendChat) forControlEvents:UIControlEventTouchUpInside];
    UIStackView *input = [[UIStackView alloc] initWithArrangedSubviews:@[self.composer,send]];
    input.axis = UILayoutConstraintAxisHorizontal;
    input.spacing = 6;
    input.alignment = UIStackViewAlignmentFill;
    // OGS68: one compact keyboard dock. History and writing bar share a
    // surface, width and edges. No floating second panel or background dim.
    self.writingBar = [[UIView alloc] init];
    self.writingBar.backgroundColor = UIColor.clearColor;
    input.translatesAutoresizingMaskIntoConstraints = NO;
    [self.writingBar addSubview:input];

    UIStackView *layout = [[UIStackView alloc] initWithArrangedSubviews:@[header,self.history,self.writingBar]];
    layout.translatesAutoresizingMaskIntoConstraints = NO;
    layout.axis = UILayoutConstraintAxisVertical;
    layout.spacing = 3;
    [self.panel addSubview:layout];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    self.safeBottom = [self.panel.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-2];
    self.safeBottom.priority = UILayoutPriorityDefaultHigh;
    self.dockHeight = [self.panel.heightAnchor constraintEqualToConstant:142];
    self.dockHeight.priority = UILayoutPriorityDefaultHigh - 1;
    [NSLayoutConstraint activateConstraints:@[
        [self.panel.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:4],
        [self.panel.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-4],
        [self.panel.topAnchor constraintGreaterThanOrEqualToAnchor:safe.topAnchor constant:3],
        self.safeBottom, self.dockHeight,
        [layout.leadingAnchor constraintEqualToAnchor:self.panel.leadingAnchor constant:6],
        [layout.trailingAnchor constraintEqualToAnchor:self.panel.trailingAnchor constant:-6],
        [layout.topAnchor constraintEqualToAnchor:self.panel.topAnchor constant:3],
        [layout.bottomAnchor constraintEqualToAnchor:self.panel.bottomAnchor constant:-3],
        [header.heightAnchor constraintEqualToConstant:23],
        [close.widthAnchor constraintEqualToConstant:46],
        [self.collapseHistoryButton.widthAnchor constraintEqualToConstant:40],
        [hideKeyboard.widthAnchor constraintEqualToConstant:30],
        [self.writingBar.heightAnchor constraintEqualToConstant:36],
        [input.leadingAnchor constraintEqualToAnchor:self.writingBar.leadingAnchor],
        [input.trailingAnchor constraintEqualToAnchor:self.writingBar.trailingAnchor],
        [input.topAnchor constraintEqualToAnchor:self.writingBar.topAnchor constant:2],
        [input.bottomAnchor constraintEqualToAnchor:self.writingBar.bottomAnchor constant:-2],
        [send.widthAnchor constraintEqualToConstant:58]]];
    if (@available(iOS 15.0, *)) {
        [self.panel.bottomAnchor constraintLessThanOrEqualToAnchor:self.view.keyboardLayoutGuide.topAnchor constant:-2].active = YES;
    }
    self.entries = @[];
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(historyChanged:)
        name:kOGS66HistoryChanged object:nil];
    if (@available(iOS 15.0, *)) {} else {
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(keyboardChanged:)
            name:UIKeyboardWillChangeFrameNotification object:nil];
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(keyboardChanged:)
            name:UIKeyboardWillHideNotification object:nil];
    }
    __atomic_store_n(&gOGS66HistoryViewer,1u,__ATOMIC_RELEASE);
    [self refreshHistory];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (!self.focusedOnce && !self.closing) {
        self.focusedOnce = YES;
        [self.composer becomeFirstResponder];
    }
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    __atomic_store_n(&gOGS66HistoryViewer,0u,__ATOMIC_RELEASE);
    [NSNotificationCenter.defaultCenter removeObserver:self];
}
- (void)keyboardChanged:(NSNotification *)note {
    CGRect screen = [note.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue];
    CGRect frame = [self.view convertRect:screen fromView:nil];
    CGFloat overlap = [note.name isEqualToString:UIKeyboardWillHideNotification] ? 0 :
        MAX(0,CGRectGetMaxY(self.view.bounds)-CGRectGetMinY(frame)-self.view.safeAreaInsets.bottom);
    self.safeBottom.constant = -2-overlap;
    [UIView animateWithDuration:[note.userInfo[UIKeyboardAnimationDurationUserInfoKey] doubleValue]
        animations:^{ [self.view layoutIfNeeded]; }];
}
- (void)historyChanged:(NSNotification *)note {
    (void)note;
    [self refreshHistory];
}
- (void)refreshHistory {
    if (self.closing) return;
    if (![self roomIsCurrent]) { self.entries = @[]; [self.history reloadData]; [self closeChat]; return; }
    if (self.history.dragging || self.history.decelerating) { self.deferredRefresh = YES; return; }
    self.deferredRefresh = NO;
    NSArray *newest = [[OGS65RecentChatSnapshot(self.room,self.actor) reverseObjectEnumerator] allObjects];
    if ([self.entries isEqualToArray:newest] && self.status.text.length) return;
    NSIndexPath *first = [self.history indexPathsForVisibleRows].firstObject;
    BOOL atTop = self.history.contentOffset.y <= 4;
    NSDictionary *anchor = first && first.row < (NSInteger)self.entries.count ? self.entries[first.row] : nil;
    CGFloat inset = first ? self.history.contentOffset.y-[self.history rectForRowAtIndexPath:first].origin.y : 0;
    self.entries = newest;
    self.status.text = newest.count ? [NSString stringWithFormat:@"آخر %lu رسالة",(unsigned long)newest.count] : @"لا توجد رسائل بعد";
    [self.history reloadData];
    [self.history layoutIfNeeded];
    if (atTop) [self.history setContentOffset:CGPointZero animated:NO];
    else if (anchor) {
        NSUInteger row = [newest indexOfObjectIdenticalTo:anchor];
        if (row != NSNotFound) {
            CGRect r = [self.history rectForRowAtIndexPath:[NSIndexPath indexPathForRow:row inSection:0]];
            CGFloat maximum = MAX(0,self.history.contentSize.height-CGRectGetHeight(self.history.bounds));
            [self.history setContentOffset:CGPointMake(0,MAX(0,MIN(maximum,r.origin.y+inset))) animated:NO];
        }
    }
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView; (void)section; return (NSInteger)self.entries.count;
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    OGS66ChatCell *cell = (OGS66ChatCell *)[tableView dequeueReusableCellWithIdentifier:@"chat" forIndexPath:indexPath];
    NSDictionary *entry = self.entries[indexPath.row];
    NSString *name = entry[@"name"] ?: @"";
    cell.senderLabel.text = name;
    cell.senderLabel.hidden = !name.length;
    cell.messageLabel.text = entry[@"message"] ?: @"";
    return cell;
}
- (UIContextMenuConfiguration *)tableView:(UITableView *)tableView
    contextMenuConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath point:(CGPoint)point API_AVAILABLE(ios(13.0)) {
    (void)tableView; (void)point;
    if (indexPath.row >= (NSInteger)self.entries.count) return nil;
    NSString *message = [self.entries[indexPath.row][@"message"] copy];
    __weak OGS66ChatController *weakSelf = self;
    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil
        actionProvider:^UIMenu *(__unused NSArray<UIMenuElement *> *suggested) {
            UIAction *copy = [UIAction actionWithTitle:@"نسخ الرسالة" image:nil identifier:nil
                handler:^(__unused UIAction *action) {
                    OGS66ChatController *strongSelf = weakSelf;
                    if (strongSelf && !strongSelf.closing && [strongSelf roomIsCurrent])
                        UIPasteboard.generalPasteboard.string = message;
                }];
            return [UIMenu menuWithTitle:@"" children:@[copy]];
        }];
}
- (void)scrollViewDidEndDragging:(UIScrollView *)scrollView willDecelerate:(BOOL)decelerate {
    (void)scrollView; if (!decelerate && self.deferredRefresh) [self refreshHistory];
}
- (void)scrollViewDidEndDecelerating:(UIScrollView *)scrollView {
    (void)scrollView; if (self.deferredRefresh) [self refreshHistory];
}
- (void)updateDockHeight {
    self.dockHeight.constant = self.historyCollapsed ? 68 : (self.composer.isFirstResponder ? 142 : 224);
    [UIView animateWithDuration:0.18 animations:^{ [self.view layoutIfNeeded]; }];
}
- (void)toggleChatHistory {
    self.historyCollapsed = !self.historyCollapsed;
    self.history.hidden = self.historyCollapsed;
    [self.collapseHistoryButton setTitle:self.historyCollapsed ? @"عرض" : @"طي" forState:UIControlStateNormal];
    self.collapseHistoryButton.accessibilityLabel = self.historyCollapsed ? @"عرض سجل الرسائل" : @"طي سجل الرسائل";
    [self updateDockHeight];
}
- (void)textFieldDidBeginEditing:(UITextField *)textField {
    (void)textField; [self updateDockHeight];
}
- (void)textFieldDidEndEditing:(UITextField *)textField {
    (void)textField; [self updateDockHeight];
}
- (void)hideKeyboard { [self.composer resignFirstResponder]; }
- (void)closeChat {
    if (self.closing) return;
    self.closing = YES;
    [self.view endEditing:YES];
    [self dismissViewControllerAnimated:YES completion:nil];
}
- (void)sendChat {
    if (self.closing) return;
    if (![self roomIsCurrent]) { [self closeChat]; return; }
    NSString *message = self.composer.text ?: @"";
    if (OGS62QueueChat(message, self.room, self.actor)) { [self closeChat]; }
    else self.status.text = @"تعذر الإرسال · أعد المحاولة";
}
- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    (void)textField; [self sendChat]; return NO;
}
@end

@implementation OGSModMenu
+ (instancetype)sharedInstance {
    static OGSModMenu *inst = nil;
    static dispatch_once_t t;
    dispatch_once(&t, ^{
        inst = [[OGSModMenu alloc] init];
        inst.bannedNames = [NSMutableSet set];
        inst.bannedActorIDs = [NSMutableSet set];
        inst.allowedNamesWhenLocked = [NSMutableSet set];
        inst.sessionNameHistory = [NSMutableDictionary dictionary];
        inst.sessionNameCandidates = [NSMutableDictionary dictionary];
        inst.sessionNameCandidateSamples = [NSMutableDictionary dictionary];
        inst.sessionNameLastActor = [NSMutableDictionary dictionary];
        NSArray *savedBans = [[NSUserDefaults standardUserDefaults] stringArrayForKey:@"OGS_SavedBannedNames"];
        if (savedBans) [inst.bannedNames addObjectsFromArray:savedBans];
    });
    return inst;
}

- (void)saveLocalBans {
    os_unfair_lock_lock(&gBanSetLock);
    NSArray *all = [self.bannedNames.allObjects copy];
    os_unfair_lock_unlock(&gBanSetLock);
    if (all) {
        [[NSUserDefaults standardUserDefaults] setObject:all forKey:@"OGS_SavedBannedNames"];
        [[NSUserDefaults standardUserDefaults] synchronize];
    }
}

- (NSUInteger)bannedCountSafe {
    os_unfair_lock_lock(&gBanSetLock);
    NSUInteger c = self.bannedNames.count;
    os_unfair_lock_unlock(&gBanSetLock);
    return c;
}

- (void)recordHijackerName:(NSString *)normName actorID:(int32_t)actID {
    os_unfair_lock_lock(&gBanSetLock);
    if (normName.length > 0) [self.bannedNames addObject:normName];
    if (actID > 0) [self.bannedActorIDs addObject:@(actID)];
    os_unfair_lock_unlock(&gBanSetLock);
    OGSResetTrackerForActor(actID);
    [self saveLocalBans];
}

- (BOOL)shouldAutoKickPeerWithName:(NSString *)normName actorID:(int32_t)actID {
    __atomic_fetch_add(&gOGSBanEvaluations, 1u, __ATOMIC_RELAXED);
    BOOL res = NO;
    os_unfair_lock_lock(&gBanSetLock);
    if (normName.length > 0 && [self.bannedNames containsObject:normName]) res = YES;
    else if (actID > 0 && [self.bannedActorIDs containsObject:@(actID)]) res = YES;
    else if (self.roomLockActive && normName.length > 0 && ![self.allowedNamesWhenLocked containsObject:normName]) res = YES;
    os_unfair_lock_unlock(&gBanSetLock);
    if (res) __atomic_fetch_add(&gOGSBanMatches, 1u, __ATOMIC_RELAXED);
    return res;
}

- (UIWindow *)gameMainWindow {
    UIWindow *bestWindow = nil;
    for (UIScene *s in [UIApplication sharedApplication].connectedScenes) {
        if ([s isKindOfClass:[UIWindowScene class]]) {
            for (UIWindow *w in ((UIWindowScene *)s).windows) {
                if (w.isKeyWindow) return w;
                if (!w.hidden && w.alpha > 0.01f) bestWindow = w;
            }
        }
    }
    if (bestWindow) return bestWindow;
    return [UIApplication sharedApplication].windows.firstObject;
}

- (UIButton *)makeBtn:(CGRect)f title:(NSString *)t bg:(UIColor *)bg action:(SEL)a {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    b.frame = f;
    b.backgroundColor = bg;
    [b setTitle:t forState:UIControlStateNormal];
    [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:10.7 weight:UIFontWeightSemibold];
    b.titleLabel.adjustsFontSizeToFitWidth = YES;
    b.titleLabel.minimumScaleFactor = 0.78;
    b.contentEdgeInsets = UIEdgeInsetsMake(0, 5, 0, 5);
    b.layer.cornerRadius = 6.0;
    b.layer.borderWidth = 0.5;
    b.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.10].CGColor;
    [b addTarget:self action:a forControlEvents:UIControlEventTouchUpInside];
    return b;
}

- (void)updateQuickChatShortcutInWindow:(UIWindow *)window {
    CGRect b = window.bounds;
    CGRect safe = UIEdgeInsetsInsetRect(b, window.safeAreaInsets);
    uintptr_t room = 0;
    int32_t actor = 0, master = 0;
    bool inRoom = OGSReadAutoRoom(&room, &actor, &master);
    if (!inRoom) {
        os_unfair_lock_lock(&gOGS62ChatLock);
        OGS65BindRecentRoomLocked(0, 0);
        os_unfair_lock_unlock(&gOGS62ChatLock);
    }
    if (!self.quickChatShortcut) {
        self.quickChatShortcut = [self makeBtn:CGRectZero title:@"رسالة"
            bg:[UIColor colorWithWhite:0.12 alpha:0.90] action:@selector(openQuickChatComposer:)];
        self.quickChatShortcut.titleLabel.font = [UIFont systemFontOfSize:10 weight:UIFontWeightMedium];
        self.quickChatShortcut.titleLabel.adjustsFontSizeToFitWidth = YES;
        self.quickChatShortcut.titleLabel.minimumScaleFactor = 0.70;
        self.quickChatShortcut.contentEdgeInsets = UIEdgeInsetsMake(0,2,0,2);
        self.quickChatGradient = [CAGradientLayer layer];
        self.quickChatGradient.colors = @[(id)[UIColor colorWithWhite:0.80 alpha:1].CGColor,
            (id)[UIColor colorWithWhite:0.54 alpha:1].CGColor,
            (id)[UIColor colorWithWhite:0.23 alpha:1].CGColor,
            (id)[UIColor colorWithWhite:0.06 alpha:1].CGColor];
        self.quickChatGradient.locations = @[@0, @0.14, @0.20, @1];
        [self.quickChatShortcut.layer insertSublayer:self.quickChatGradient atIndex:0];
        self.quickChatShortcut.layer.cornerRadius = 2.0;
        self.quickChatShortcut.layer.borderWidth = 0.7;
        self.quickChatShortcut.layer.borderColor = [UIColor colorWithWhite:0.65 alpha:0.8].CGColor;
        self.quickChatShortcut.accessibilityLabel = @"إرسال رسالة OGS";
    }
    if (self.quickChatShortcut.superview != window) {
        [self.quickChatShortcut removeFromSuperview];
        [window addSubview:self.quickChatShortcut];
    }
    // Leave the stock chat button fully available. The narrow HUD gap
    // between the score panel (0.726) and stock chat (0.769) is intentional.
    CGFloat hudWidth = CGRectGetWidth(b);
    CGFloat h = CGRectGetHeight(b) * 0.075;
    CGFloat stockLeft = CGRectGetMinX(b) + hudWidth * 0.769;
    CGFloat gap = hudWidth * 0.004;
    CGFloat x = MAX(CGRectGetMinX(safe), CGRectGetMinX(b) + hudWidth * 0.730);
    CGFloat right = MIN(CGRectGetMaxX(safe), stockLeft - gap);
    CGFloat w = MAX(0, right - x);
    CGFloat y = CGRectGetMinY(b) + CGRectGetHeight(b) * 0.014;
    y = MAX(CGRectGetMinY(safe), y);
    self.quickChatShortcut.frame = CGRectMake(x, y, w, h);
    self.quickChatGradient.frame = self.quickChatShortcut.bounds;
    self.quickChatShortcut.hidden = !inRoom || w < 20 || CGRectGetWidth(b) <= CGRectGetHeight(b) ||
        OGS64ShouldHideShortcuts(room, actor) ||
        window.rootViewController.presentedViewController != nil ||
        [NSUserDefaults.standardUserDefaults boolForKey:kOGS63OriginalChatPreference];
    if (!self.quickChatShortcut.hidden) [window bringSubviewToFront:self.quickChatShortcut];
}

- (void)openQuickChatComposer:(UIButton *)sender {
    (void)sender;
    uintptr_t room = 0;
    int32_t actor = 0, master = 0;
    UIViewController *root = [self gameMainWindow].rootViewController;
    if (!root || root.presentedViewController ||
        !OGSReadAutoRoom(&room, &actor, &master) ||
        OGS64ShouldHideShortcuts(room, actor)) {
        [self showQuickNotice:@"أغلق قائمة اللعبة أولًا"];
        return;
    }
    OGS66ChatController *chat = [[OGS66ChatController alloc] init];
    chat.room = room; chat.actor = actor;
    chat.modalPresentationStyle = UIModalPresentationOverFullScreen;
    [root presentViewController:chat animated:YES completion:nil];
}

- (void)updatePersonalShortcutsInWindow:(UIWindow *)window {
    CGRect bounds = window.bounds;
    CGRect safe = UIEdgeInsetsInsetRect(bounds, window.safeAreaInsets);
    if (!self.savedNamesShortcut) {
        self.savedNamesShortcut = [self makeBtn:CGRectZero title:@"أسماء"
            bg:[UIColor colorWithWhite:0.12 alpha:0.88] action:@selector(toggleSavedNames:)];
        self.savedNamesShortcut.titleLabel.font = [UIFont systemFontOfSize:9 weight:UIFontWeightMedium];
        self.savedNamesShortcut.layer.cornerRadius = 5;
        self.savedNamesShortcut.accessibilityLabel = @"أسمائي المحفوظة";
    }
    if (self.savedNamesShortcut.superview != window) {
        [self.savedNamesShortcut removeFromSuperview];
        [self.savedNamesPanel removeFromSuperview];
        self.savedNamesPanel = nil;
        [window addSubview:self.savedNamesShortcut];
    }
    CGFloat x = MAX(CGRectGetMinX(safe) + 3, CGRectGetWidth(bounds) * 0.185);
    CGFloat y = MAX(CGRectGetMinY(safe) + 2, CGRectGetHeight(bounds) * 0.014);
    self.savedNamesShortcut.frame = CGRectMake(x, y, 34, 20);
    uintptr_t room = 0; int32_t actor = 0, master = 0;
    BOOL visible = CGRectGetWidth(bounds) > CGRectGetHeight(bounds) &&
        OGSReadAutoRoom(&room, &actor, &master) &&
        !OGS64ShouldHideShortcuts(room, actor) &&
        !window.rootViewController.presentedViewController;
    self.savedNamesShortcut.hidden = !visible;
    if (!visible) { [self.savedNamesPanel removeFromSuperview]; self.savedNamesPanel = nil; }
    else {
        [window bringSubviewToFront:self.savedNamesShortcut];
        if (self.savedNamesPanel) {
            CGFloat width = MIN(144, CGRectGetWidth(safe)-8);
            CGFloat height = MIN(CGRectGetHeight(safe)-36, MIN(224, self.savedNamesContentHeight + 38));
            self.savedNamesPanel.frame = CGRectMake(CGRectGetMinX(safe)+4,
                CGRectGetMaxY(self.savedNamesShortcut.frame)+4, width, MAX(58,height));
            [window bringSubviewToFront:self.savedNamesPanel];
        }
    }
    BOOL enabled = __atomic_load_n(&gOGS63ArchiveEnabled, __ATOMIC_ACQUIRE) != 0;
    BOOL error = __atomic_load_n(&gOGS63ArchiveError, __ATOMIC_ACQUIRE) != 0;
    NSString *title = !enabled ? @"حفظ الشات" : (error ? @"حفظ الشات !" : @"حفظ الشات ●");
    [self.archiveButton setTitle:title forState:UIControlStateNormal];
    self.archiveButton.backgroundColor = enabled ? [UIColor colorWithRed:0.20 green:0.36 blue:0.27 alpha:1] :
        [UIColor colorWithRed:0.22 green:0.25 blue:0.30 alpha:1];
}

- (void)toggleSavedNames:(UIButton *)sender {
    (void)sender;
    if (self.savedNamesPanel) {
        [self.savedNamesPanel removeFromSuperview]; self.savedNamesPanel = nil;
        return;
    }
    [self rebuildSavedNamesPanel];
}

- (void)rebuildSavedNamesPanel {
    UIWindow *window = [self gameMainWindow];
    if (!window) return;
    [self.savedNamesPanel removeFromSuperview];
    self.displayedSavedNames = OGS63SavedNames();
    UIView *panel = [[UIView alloc] initWithFrame:CGRectMake(0,0,144,180)];
    panel.backgroundColor = [UIColor colorWithRed:.09 green:.10 blue:.12 alpha:.97];
    panel.layer.cornerRadius = 7; panel.layer.borderWidth = .5;
    panel.layer.borderColor = [UIColor colorWithWhite:1 alpha:.3].CGColor;
    panel.clipsToBounds = YES;
    self.savedNamesPanel = panel;
    UIButton *save = [self makeBtn:CGRectMake(4,4,111,24) title:@"+ حفظ اسمي"
        bg:[UIColor colorWithRed:.22 green:.32 blue:.40 alpha:1] action:@selector(saveCurrentPersonalName:)];
    [panel addSubview:save];
    UIButton *close = [self makeBtn:CGRectMake(119,4,21,24) title:@"×"
        bg:[UIColor colorWithWhite:.18 alpha:1] action:@selector(toggleSavedNames:)];
    [panel addSubview:close];
    UIScrollView *scroll = [[UIScrollView alloc] initWithFrame:CGRectMake(4,32,136,144)];
    scroll.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    scroll.alwaysBounceVertical = NO;
    [panel addSubview:scroll];
    if (!self.displayedSavedNames.count) {
        UILabel *empty = [[UILabel alloc] initWithFrame:CGRectMake(2,0,132,24)];
        empty.text = @"لا توجد أسماء محفوظة"; empty.textColor = UIColor.lightGrayColor;
        empty.font = [UIFont systemFontOfSize:9]; empty.textAlignment = NSTextAlignmentCenter;
        [scroll addSubview:empty];
    }
    CGFloat rowY = 0;
    for (NSUInteger i = 0; i < self.displayedSavedNames.count; ++i) {
        NSString *value = self.displayedSavedNames[i];
        const CGFloat nameWidth = 108, available = 100;
        CGFloat size = 11.0;
        UIFont *font = [UIFont systemFontOfSize:size weight:UIFontWeightMedium];
        CGFloat measured = [value sizeWithAttributes:@{NSFontAttributeName:font}].width;
        while (measured > available && size > 8.0) {
            size = MAX(8.0, size - 0.5);
            font = [UIFont systemFontOfSize:size weight:UIFontWeightMedium];
            measured = [value sizeWithAttributes:@{NSFontAttributeName:font}].width;
        }
        BOOL wrap = measured > available;
        CGFloat height = 24;
        if (wrap) {
            NSMutableParagraphStyle *paragraph = [[NSMutableParagraphStyle alloc] init];
            paragraph.lineBreakMode = NSLineBreakByCharWrapping;
            CGRect rect = [value boundingRectWithSize:CGSizeMake(available, CGFLOAT_MAX)
                options:NSStringDrawingUsesLineFragmentOrigin | NSStringDrawingUsesFontLeading
                attributes:@{NSFontAttributeName:font, NSParagraphStyleAttributeName:paragraph} context:nil];
            height = MAX(height, ceil(rect.size.height)+8);
        }
        UIButton *name = [self makeBtn:CGRectMake(0,rowY,nameWidth,height) title:value
            bg:[UIColor colorWithWhite:.19 alpha:1] action:@selector(applyPersonalSavedName:)];
        name.tag = (NSInteger)i;
        name.contentEdgeInsets = UIEdgeInsetsMake(3,4,3,4);
        name.titleLabel.font = font;
        name.titleLabel.textAlignment = NSTextAlignmentCenter;
        name.titleLabel.numberOfLines = wrap ? 0 : 1;
        name.titleLabel.adjustsFontSizeToFitWidth = !wrap;
        name.titleLabel.minimumScaleFactor = 8.0 / size;
        name.titleLabel.lineBreakMode = NSLineBreakByCharWrapping;
        name.accessibilityLabel = value;
        [scroll addSubview:name];
        UIButton *remove = [self makeBtn:CGRectMake(112,rowY,24,height) title:@"−"
            bg:[UIColor colorWithRed:.30 green:.18 blue:.18 alpha:1] action:@selector(removePersonalSavedName:)];
        remove.tag = (NSInteger)i; remove.accessibilityLabel = @"حذف الاسم المحفوظ";
        [scroll addSubview:remove];
        rowY += height + 3;
    }
    self.savedNamesContentHeight = MAX(24,rowY);
    scroll.contentSize = CGSizeMake(136,self.savedNamesContentHeight);
    [window addSubview:panel];
    [self updatePersonalShortcutsInWindow:window];
}

- (void)saveCurrentPersonalName:(UIButton *)sender {
    NSString *name = OGS63CurrentPersonalName();
    if (!name.length) { [sender setTitle:@"الاسم غير متاح" forState:UIControlStateNormal]; return; }
    NSMutableArray<NSString *> *names = [OGS63SavedNames() mutableCopy];
    [names removeObject:name]; [names insertObject:name atIndex:0];
    [NSUserDefaults.standardUserDefaults setObject:names forKey:kOGS63SavedNamesKey];
    [self rebuildSavedNamesPanel];
}

- (void)applyPersonalSavedName:(UIButton *)sender {
    NSInteger index = sender.tag;
    if (index < 0 || (NSUInteger)index >= self.displayedSavedNames.count) return;
    NSString *name = self.displayedSavedNames[(NSUInteger)index];
    uintptr_t room = 0; int32_t actor = 0, master = 0;
    if (!OGSReadAutoRoom(&room,&actor,&master)) return;
    if ([self queueSelfNickname:name room:room actor:actor]) {
        [self.savedNamesPanel removeFromSuperview]; self.savedNamesPanel = nil;
    } else [sender setTitle:@"تعذر التغيير؛ أعد المحاولة" forState:UIControlStateNormal];
}

- (void)removePersonalSavedName:(UIButton *)sender {
    NSInteger index = sender.tag;
    if (index < 0 || (NSUInteger)index >= self.displayedSavedNames.count) return;
    NSString *name = self.displayedSavedNames[(NSUInteger)index];
    NSMutableArray *names = [OGS63SavedNames() mutableCopy];
    [names removeObject:name];
    [NSUserDefaults.standardUserDefaults setObject:names forKey:kOGS63SavedNamesKey];
    [self rebuildSavedNamesPanel];
}

- (void)showArchiveFile:(NSURL *)url {
    dispatch_async(OGS63ArchiveQueue(), ^{
        NSError *error = nil;
        NSString *contents = [NSString stringWithContentsOfURL:url encoding:NSUTF8StringEncoding error:&error];
        dispatch_async(dispatch_get_main_queue(), ^{
            UIViewController *root = [self gameMainWindow].rootViewController;
            if (!root || root.presentedViewController) return;
            UIViewController *page = [[UIViewController alloc] init];
            page.title = url.lastPathComponent.stringByDeletingPathExtension;
            page.view.backgroundColor = UIColor.systemBackgroundColor;
            UITextView *text = [[UITextView alloc] initWithFrame:CGRectZero];
            text.translatesAutoresizingMaskIntoConstraints = NO;
            text.editable = NO; text.selectable = YES;
            text.font = [UIFont systemFontOfSize:13];
            text.text = contents ?: @"تعذر قراءة الأرشيف";
            [page.view addSubview:text];
            UILayoutGuide *safe = page.view.safeAreaLayoutGuide;
            [NSLayoutConstraint activateConstraints:@[
                [text.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:10],
                [text.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-10],
                [text.topAnchor constraintEqualToAnchor:safe.topAnchor],
                [text.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor]]];
            page.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc]
                initWithTitle:@"إغلاق" style:UIBarButtonItemStyleDone target:self action:@selector(closeArchiveViewer:)];
            page.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
                initWithBarButtonSystemItem:UIBarButtonSystemItemAction target:self action:@selector(shareArchiveFile:)];
            page.navigationItem.rightBarButtonItem.accessibilityLabel = @"مشاركة ملف TXT";
            self.openedArchiveURL = url;
            UINavigationController *navigation = [[UINavigationController alloc] initWithRootViewController:page];
            navigation.modalPresentationStyle = UIModalPresentationFullScreen;
            [root presentViewController:navigation animated:YES completion:nil];
        });
    });
}
- (void)shareArchiveFile:(UIBarButtonItem *)sender {
    NSURL *source = self.openedArchiveURL;
    if (!source) return;
    // Snapshot on the same serial queue as archive writes so sharing never
    // races a partially written line. Only the user's explicit tap shares.
    dispatch_async(OGS63ArchiveQueue(), ^{
        NSFileManager *fm = NSFileManager.defaultManager;
        NSURL *dir = [NSURL fileURLWithPath:[NSTemporaryDirectory()
            stringByAppendingPathComponent:NSUUID.UUID.UUIDString] isDirectory:YES];
        NSError *error = nil;
        BOOL made = [fm createDirectoryAtURL:dir withIntermediateDirectories:YES
            attributes:@{NSFileProtectionKey:NSFileProtectionCompleteUntilFirstUserAuthentication} error:&error];
        NSURL *copy = [dir URLByAppendingPathComponent:source.lastPathComponent];
        BOOL copied = made && [fm copyItemAtURL:source toURL:copy error:&error];
        dispatch_async(dispatch_get_main_queue(), ^{
            UIViewController *presenter = [self gameMainWindow].rootViewController.presentedViewController;
            if ([presenter isKindOfClass:UINavigationController.class])
                presenter = ((UINavigationController *)presenter).topViewController;
            if (!copied || !presenter || presenter.presentedViewController ||
                ![self.openedArchiveURL isEqual:source]) {
                dispatch_async(OGS63ArchiveQueue(), ^{ [fm removeItemAtURL:dir error:nil]; });
                if (!copied && presenter && !presenter.presentedViewController) {
                    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"تعذر تجهيز الملف"
                        message:@"حاول مشاركة الأرشيف مرة أخرى." preferredStyle:UIAlertControllerStyleAlert];
                    [alert addAction:[UIAlertAction actionWithTitle:@"إغلاق" style:UIAlertActionStyleCancel handler:nil]];
                    [presenter presentViewController:alert animated:YES completion:nil];
                }
                return;
            }
            UIActivityViewController *share = [[UIActivityViewController alloc]
                initWithActivityItems:@[copy] applicationActivities:nil];
            share.popoverPresentationController.barButtonItem = sender;
            share.completionWithItemsHandler = ^(__unused UIActivityType type, __unused BOOL completed,
                __unused NSArray *items, __unused NSError *shareError) {
                dispatch_async(OGS63ArchiveQueue(), ^{ [fm removeItemAtURL:dir error:nil]; });
            };
            [presenter presentViewController:share animated:YES completion:nil];
        });
    });
}

- (void)closeArchiveViewer:(id)sender {
    (void)sender;
    self.openedArchiveURL = nil;
    [[self gameMainWindow].rootViewController dismissViewControllerAnimated:YES completion:nil];
}

- (void)openChatArchive:(UIButton *)sender {
    (void)sender;
    UIViewController *root = [self gameMainWindow].rootViewController;
    if (!root || root.presentedViewController) return;
    dispatch_async(OGS63ArchiveQueue(), ^{
        NSURL *directory = OGS63ArchiveDirectory();
        NSArray<NSURL *> *files = directory ? [NSFileManager.defaultManager
            contentsOfDirectoryAtURL:directory includingPropertiesForKeys:@[NSURLContentModificationDateKey]
            options:NSDirectoryEnumerationSkipsHiddenFiles error:nil] : nil;
        NSMutableArray<NSURL *> *days = [NSMutableArray array];
        for (NSURL *url in files) if ([url.pathExtension isEqualToString:@"txt"]) [days addObject:url];
        [days sortUsingComparator:^NSComparisonResult(NSURL *a, NSURL *b) {
            NSDate *ad = nil, *bd = nil;
            [a getResourceValue:&ad forKey:NSURLContentModificationDateKey error:nil];
            [b getResourceValue:&bd forKey:NSURLContentModificationDateKey error:nil];
            NSComparisonResult order = [(bd ?: NSDate.distantPast) compare:(ad ?: NSDate.distantPast)];
            return order == NSOrderedSame ? [b.lastPathComponent compare:a.lastPathComponent] : order;
        }];
        dispatch_async(dispatch_get_main_queue(), ^{
            UIViewController *current = [self gameMainWindow].rootViewController;
            if (!current || current.presentedViewController) return;
            BOOL enabled = __atomic_load_n(&gOGS63ArchiveEnabled, __ATOMIC_ACQUIRE) != 0;
            BOOL installed = __atomic_load_n(&gOGS63ArchiveInstalled, __ATOMIC_ACQUIRE) != 0;
            BOOL seen = __atomic_load_n(&gOGS63ArchiveSeen, __ATOMIC_ACQUIRE) != 0;
            BOOL error = __atomic_load_n(&gOGS63ArchiveError, __ATOMIC_ACQUIRE) != 0;
            NSString *status = !enabled ? @"متوقف" : !installed ? @"مسار الاستقبال غير متاح" :
                error ? @"حدث خطأ حفظ أو امتلأ ملف اليوم" : seen ? @"مفعّل" : @"بانتظار أول رسالة";
            UIAlertController *dialog = [UIAlertController alertControllerWithTitle:@"أرشيف الشات"
                message:[NSString stringWithFormat:@"الحالة: %@\nحفظ محلي للرسائل الظاهرة لحسابك حسب اسم الروم والتاريخ والوقت. يستمر حتى إيقافه.",status]
                preferredStyle:UIAlertControllerStyleAlert];
            [dialog addAction:[UIAlertAction actionWithTitle:enabled ? @"إيقاف الحفظ" : @"بدء الحفظ"
                style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
                    __atomic_add_fetch(&gOGS63ArchiveGeneration,1u,__ATOMIC_ACQ_REL);
                    __atomic_store_n(&gOGS63ArchiveEnabled,enabled?0u:1u,__ATOMIC_RELEASE);
                    __atomic_store_n(&gOGS63ArchiveError,0u,__ATOMIC_RELEASE);
                    [NSUserDefaults.standardUserDefaults setBool:!enabled forKey:kOGS63ArchivePreference];
                }]];
            BOOL stock = [NSUserDefaults.standardUserDefaults boolForKey:kOGS63OriginalChatPreference];
            [dialog addAction:[UIAlertAction actionWithTitle:stock ? @"إظهار اختصار الرسائل" : @"إخفاء اختصار الرسائل"
                style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
                    [NSUserDefaults.standardUserDefaults setBool:!stock forKey:kOGS63OriginalChatPreference];
                }]];
            for (NSURL *url in days) {
                [dialog addAction:[UIAlertAction actionWithTitle:url.lastPathComponent.stringByDeletingPathExtension
                    style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
                        [self showArchiveFile:url];
                    }]];
            }
            [dialog addAction:[UIAlertAction actionWithTitle:@"إغلاق" style:UIAlertActionStyleCancel handler:nil]];
            [current presentViewController:dialog animated:YES completion:nil];
        });
    });
}

- (void)ensureMenuVisible {
    UIWindow *gw = [self gameMainWindow];
    if (!gw || !self.containerView) return;

    if (self.containerView.superview != gw) {
        [gw addSubview:self.containerView];
    }
    if (!CGRectEqualToRect(self.containerView.frame, gw.bounds)) {
        self.containerView.frame = gw.bounds;
    }
    // Keep a fixed logical canvas and fit the entire panel into the
    // window's safe area. Smaller screens scale the panel, never scroll it.
    if (self.menuPanel) {
        CGRect safe = UIEdgeInsetsInsetRect(gw.bounds, gw.safeAreaInsets);
        if (CGRectGetWidth(safe) <= 16.0 || CGRectGetHeight(safe) <= 16.0)
            safe = gw.bounds;
        const CGFloat scale = MIN(1.0, MIN(
            MAX(1.0, CGRectGetWidth(safe) - 16.0) / 290.0,
            MAX(1.0, CGRectGetHeight(safe) - 16.0) / 340.0));
        const CGFloat w = 290.0 * scale, h = 340.0 * scale;
        const CGFloat x = MIN(MAX(CGRectGetMinX(safe) + 8.0, 70.0),
                              CGRectGetMaxX(safe) - w - 8.0);
        const CGFloat y = CGRectGetMidY(safe) - h / 2.0;
        const CGRect bounds = CGRectMake(0, 0, 290, 340);
        const CGAffineTransform fit = CGAffineTransformMakeScale(scale, scale);
        const CGPoint center = CGPointMake(x + w / 2.0, y + h / 2.0);
        if (!CGRectEqualToRect(self.menuPanel.bounds, bounds))
            self.menuPanel.bounds = bounds;
        if (!CGAffineTransformEqualToTransform(self.menuPanel.transform, fit))
            self.menuPanel.transform = fit;
        if (!CGPointEqualToPoint(self.menuPanel.center, center))
            self.menuPanel.center = center;
    }
    BOOL nativeModal = gw.rootViewController.presentedViewController != nil;
    self.containerView.hidden = nativeModal;
    self.floatingButton.hidden = nativeModal;
    if (!nativeModal) [gw bringSubviewToFront:self.containerView];
    [self updateQuickChatShortcutInWindow:gw];
    [self updatePersonalShortcutsInWindow:gw];
}

- (void)setupMenu {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.containerView) {
            [self ensureMenuVisible];
            return;
        }
        UIWindow *gw = [self gameMainWindow];
        if (!gw) return;

        self.containerView = [[OGSPassthroughContainer alloc] initWithFrame:gw.bounds];
        self.containerView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;

        self.floatingButton = [UIButton buttonWithType:UIButtonTypeCustom];
        self.floatingButton.frame = CGRectMake(18, 95, 48, 48);
        self.floatingButton.backgroundColor = [UIColor colorWithRed:0.105 green:0.12 blue:0.145 alpha:1.0];
        self.floatingButton.opaque = NO;
        [self.floatingButton setTitle:@"OGS" forState:UIControlStateNormal];
        self.floatingButton.titleLabel.font = [UIFont boldSystemFontOfSize:13];
        self.floatingButton.layer.cornerRadius = 13.0;
        self.floatingButton.layer.borderWidth = 0.75f;
        self.floatingButton.layer.borderColor = [UIColor colorWithWhite:0.65 alpha:0.55].CGColor;
        self.floatingButton.layer.shadowColor = UIColor.blackColor.CGColor;
        self.floatingButton.layer.shadowOpacity = 0.17;
        self.floatingButton.layer.shadowRadius = 8;
        self.floatingButton.layer.shadowOffset = CGSizeMake(0, 3);
        [self.floatingButton addTarget:self action:@selector(toggleMenu) forControlEvents:UIControlEventTouchUpInside];
        [self.floatingButton addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)]];
        [self.containerView addSubview:self.floatingButton];

        CGFloat menuViewportHeight = 340.0;
        CGFloat menuX = MAX(8.0, MIN(70.0, CGRectGetWidth(gw.bounds) - 298.0));
        self.menuPanel = [[UIScrollView alloc] initWithFrame:CGRectMake(menuX, 12, 290, menuViewportHeight)];
        // Compact canvas: all controls stay visible without scrolling.
        self.menuPanel.contentSize = CGSizeMake(290, 340);
        self.menuPanel.scrollEnabled = NO;
        self.menuPanel.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
        self.menuPanel.alwaysBounceVertical = NO;
        self.menuPanel.showsVerticalScrollIndicator = NO;
        self.menuPanel.clipsToBounds = YES;
        self.menuPanel.backgroundColor = [UIColor colorWithRed:0.095 green:0.105 blue:0.125 alpha:0.985];
        self.menuPanel.layer.cornerRadius = 12.0;
        self.menuPanel.layer.borderWidth = 1.0f;
        self.menuPanel.layer.borderColor = [UIColor colorWithWhite:0.70 alpha:0.24].CGColor;
        self.menuPanel.hidden = YES;

        self.titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(42, 5, 96, 18)];
        self.titleLabel.text = @"OGS68";
        self.titleLabel.textColor = [UIColor whiteColor];
        self.titleLabel.textAlignment = NSTextAlignmentCenter;
        self.titleLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightSemibold];
        self.titleLabel.userInteractionEnabled = YES;
        [self.titleLabel addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(showHookDiagnostics:)]];
        [self.menuPanel addSubview:self.titleLabel];
        self.archiveButton = [self makeBtn:CGRectMake(143, 3, 105, 21)
            title:@"حفظ الشات" bg:[UIColor colorWithRed:0.22 green:0.25 blue:0.30 alpha:1.0]
            action:@selector(openChatArchive:)];
        [self.menuPanel addSubview:self.archiveButton];
        __atomic_store_n(&gOGS63ArchiveEnabled,
            [NSUserDefaults.standardUserDefaults boolForKey:kOGS63ArchivePreference] ? 1u : 0u,
            __ATOMIC_RELEASE);

        self.syncCloudButton = [self makeBtn:CGRectMake(255, 3, 27, 21)
                                       title:@"↻"
                                          bg:[UIColor colorWithRed:0.22 green:0.25 blue:0.30 alpha:1.0]
                                      action:@selector(syncCloudTapped:)];
        [self.menuPanel addSubview:self.syncCloudButton];
        UIButton *nameHistoryButton = [self makeBtn:CGRectMake(8, 3, 27, 21)
            title:@"≡" bg:[UIColor colorWithRed:0.22 green:0.25 blue:0.30 alpha:1.0]
            action:@selector(showSelectedNameHistory:)];
        nameHistoryButton.accessibilityLabel = @"سجل الأسماء";
        [self.menuPanel addSubview:nameHistoryButton];

        UIView *infoBox = [[UIView alloc] initWithFrame:CGRectMake(8, 23, 274, 31)];
        infoBox.backgroundColor = [UIColor colorWithRed:0.145 green:0.16 blue:0.19 alpha:1.0];
        infoBox.layer.borderWidth = 0.5;
        infoBox.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.08].CGColor;
        infoBox.layer.cornerRadius = 8.0;

        self.playerLabel = [[UILabel alloc] initWithFrame:CGRectMake(6, 0, 262, 16)];
        self.playerLabel.text = @"المحدد: لا يوجد لاعبين";
        self.playerLabel.textColor = [UIColor colorWithWhite:0.94 alpha:1.0];
        self.playerLabel.adjustsFontSizeToFitWidth = YES;
        self.playerLabel.minimumScaleFactor = 0.78;
        self.playerLabel.textAlignment = NSTextAlignmentCenter;
        self.playerLabel.font = [UIFont boldSystemFontOfSize:12.0];
        [infoBox addSubview:self.playerLabel];

        self.statusLabel = [[UILabel alloc] initWithFrame:CGRectMake(6, 16, 262, 15)];
        self.statusLabel.text = @"الغرفة: غير متصل";
        self.statusLabel.textColor = [UIColor colorWithRed:0.71 green:0.77 blue:0.82 alpha:1.0];
        self.statusLabel.adjustsFontSizeToFitWidth = YES;
        self.statusLabel.minimumScaleFactor = 0.72;
        self.statusLabel.textAlignment = NSTextAlignmentCenter;
        self.statusLabel.font = [UIFont systemFontOfSize:10.5];
        [infoBox addSubview:self.statusLabel];
        [self.menuPanel addSubview:infoBox];

        UIColor *darkGray   = [UIColor colorWithRed:0.185 green:0.205 blue:0.24 alpha:1.0];
        UIColor *kickOrange = [UIColor colorWithRed:0.35 green:0.23 blue:0.25 alpha:1.0];
        UIColor *hostBlue   = [UIColor colorWithRed:0.24 green:0.32 blue:0.42 alpha:1.0];

        NSArray *teams = @[@"المحدد: مشاهد", @"المحدد: شرطة", @"المحدد: لصوص"];
        for (NSInteger i = 0; i < 3; ++i) {
            UIButton *b = [self makeBtn:CGRectMake(8 + 93*i, 86, 88, 26)
                title:teams[i] bg:hostBlue action:@selector(changeSelectedTeam:)];
            b.tag = i; [self.menuPanel addSubview:b];
        }
        self.flightButton = [self makeBtn:CGRectMake(8, 114, 134, 26)
            title:@"الطيران: إيقاف" bg:darkGray action:@selector(toggleSelfFlight:)];
        [self.menuPanel addSubview:self.flightButton];
        // Verbose Team and gameplay status stays in tap-to-open diagnostics;
        // never occupy valuable landscape play space with status strips.
        // The experimental marker/debug button was visual noise; background
        // instrumentation stays intact without a 30 FPS HUD display link.
        // The stock game's aim/fire controls occupy the far-right edge (as
        // shown by the supplied landscape screenshot). Default this compact
        // pad well to their left; the grip lets the owner move it freely.
        const CGFloat padW = 36.0, padH = 86.0;
        CGFloat maxX = MAX(0.0, CGRectGetWidth(gw.bounds) - padW - 4.0);
        CGFloat maxY = MAX(0.0, CGRectGetHeight(gw.bounds) - padH - 4.0);
        CGFloat flightX = MIN(maxX, MAX(4.0, CGRectGetWidth(gw.bounds) - 202.0));
        CGFloat flightY = MIN(maxY, 30.0);
        NSUserDefaults *flightPrefs = NSUserDefaults.standardUserDefaults;
        NSNumber *savedX = [flightPrefs objectForKey:@"ogs53.flightPadX"];
        NSNumber *savedY = [flightPrefs objectForKey:@"ogs53.flightPadY"];
        if (savedX && savedY) {
            flightX = MIN(maxX, MAX(0.0, savedX.doubleValue * maxX));
            flightY = MIN(maxY, MAX(0.0, savedY.doubleValue * maxY));
        }
        self.flightPad = [[UIView alloc] initWithFrame:CGRectMake(flightX, flightY, padW, padH)];
        self.flightPad.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
        self.flightPad.hidden = YES;
        UIButton *flightGrip = [UIButton buttonWithType:UIButtonTypeCustom];
        flightGrip.frame = CGRectMake(2, 0, 32, 15);
        flightGrip.backgroundColor = [UIColor colorWithWhite:0.1 alpha:0.72];
        flightGrip.layer.cornerRadius = 6.0;
        [flightGrip setTitle:@"⋮⋮" forState:UIControlStateNormal];
        flightGrip.titleLabel.font = [UIFont boldSystemFontOfSize:10];
        flightGrip.accessibilityLabel = @"اسحب لتغيير مكان أزرار الطيران";
        [flightGrip addGestureRecognizer:[[UIPanGestureRecognizer alloc]
            initWithTarget:self action:@selector(moveFlightPad:)]];
        [self.flightPad addSubview:flightGrip];
        for (NSInteger i = 0; i < 2; ++i) {
            UIButton *b = [self makeBtn:CGRectMake(2, 17 + i*34, 32, 32)
                title:i == 0 ? @"▲" : @"▼" bg:hostBlue action:@selector(stopFlightAxis:)];
            b.layer.cornerRadius = 8.0;
            b.tag = i == 0 ? 1 : -1;
            [b addTarget:self action:@selector(startFlightAxis:) forControlEvents:UIControlEventTouchDown];
            [b addTarget:self action:@selector(stopFlightAxis:) forControlEvents:
                UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel | UIControlEventTouchDragExit];
            [self.flightPad addSubview:b];
        }
        [self.containerView addSubview:self.flightPad];
        self.containerView.flightPad = self.flightPad;
        self.nameChangeToast = [[UILabel alloc] initWithFrame:CGRectMake(
            MAX(8.0, (CGRectGetWidth(gw.bounds)-96.0)/2.0), 67, 96, 15)];
        self.nameChangeToast.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin |
            UIViewAutoresizingFlexibleRightMargin;
        self.nameChangeToast.backgroundColor = [UIColor colorWithRed:.13 green:.15 blue:.18 alpha:.98];
        self.nameChangeToast.textColor = UIColor.whiteColor;
        self.nameChangeToast.textAlignment = NSTextAlignmentCenter;
        self.nameChangeToast.font = [UIFont systemFontOfSize:8.5 weight:UIFontWeightMedium];
        self.nameChangeToast.numberOfLines = 1;
        self.nameChangeToast.lineBreakMode = NSLineBreakByTruncatingTail;
        self.nameChangeToast.layer.cornerRadius = 4.0;
        self.nameChangeToast.layer.masksToBounds = YES;
        self.nameChangeToast.userInteractionEnabled = NO;
        self.nameChangeToast.hidden = YES;
        [self.containerView addSubview:self.nameChangeToast];
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationWillResignActiveNotification
            object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
                ogs46::stopFlight();
                ogs46::stopRemote();
                ogs46::stop51();
            }];


        // Diagnostics only; no UIKit-to-IL2CPP calls, reconnect loops or forced
        // background execution. The original app lifecycle stays intact.
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidEnterBackgroundNotification
            object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
                uintptr_t room = 0; int32_t actor = 0, master = 0;
                gOGS67BackgroundRoom = 0; gOGS67BackgroundActor = 0;
                if (OGSReadAutoRoom(&room, &actor, &master)) {
                    gOGS67BackgroundRoom = room; gOGS67BackgroundActor = actor;
                    __atomic_fetch_add(&gOGS67BackgroundTrips, 1u, __ATOMIC_RELAXED);
                }
            }];
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification
            object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
                uintptr_t beforeRoom = gOGS67BackgroundRoom;
                int32_t beforeActor = gOGS67BackgroundActor;
                gOGS67BackgroundRoom = 0; gOGS67BackgroundActor = 0;
                if (!beforeRoom) return;
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)),
                    dispatch_get_main_queue(), ^{
                        uintptr_t room = 0; int32_t actor = 0, master = 0;
                        if (UIApplication.sharedApplication.applicationState == UIApplicationStateActive &&
                            OGSReadAutoRoom(&room, &actor, &master) &&
                            room == beforeRoom && actor == beforeActor)
                            __atomic_fetch_add(&gOGS67ResumeSameRoom,1u,__ATOMIC_RELAXED);
                        else
                            __atomic_fetch_add(&gOGS67ResumeUnconfirmed,1u,__ATOMIC_RELAXED);
                    });
            }];

        // One-hand workflow: choose player, then choose spectator/police/thief
        // without scrolling past irrelevant debugging or unused hook buttons.
        [self.menuPanel addSubview:[self makeBtn:CGRectMake(8, 58, 84, 26)
            title:@"◀ السابق" bg:darkGray action:@selector(prevPlayer:)]];
        [self.menuPanel addSubview:[self makeBtn:CGRectMake(98, 58, 94, 26)
            title:@"سحب الهوست 👑" bg:hostBlue action:@selector(claimHostNow:)]];
        [self.menuPanel addSubview:[self makeBtn:CGRectMake(198, 58, 84, 26)
            title:@"التالي ▶" bg:darkGray action:@selector(nextPlayer:)]];

        self.godModeButton = [self makeBtn:CGRectMake(148, 114, 134, 26)
            title:@"الدرع: إيقاف" bg:darkGray action:@selector(toggleGodMode:)];
        [self.menuPanel addSubview:self.godModeButton];
        [self.menuPanel addSubview:[self makeBtn:CGRectMake(8, 142, 52, 26)
            title:@"−" bg:darkGray action:@selector(speedDown:)]];
        self.speedSetButton = [self makeBtn:CGRectMake(65, 142, 160, 26)
            title:@"السرعة: 1.0x" bg:hostBlue action:@selector(promptCustomSpeed:)];
        [self.menuPanel addSubview:self.speedSetButton];
        [self.menuPanel addSubview:[self makeBtn:CGRectMake(230, 142, 52, 26)
            title:@"+" bg:darkGray action:@selector(speedUp:)]];
        [self.menuPanel addSubview:[self makeBtn:CGRectMake(8, 170, 134, 26)
            title:@"إعطاء الهوست للمحدد 👑" bg:hostBlue action:@selector(giveHostToSelected:)]];
        [self.menuPanel addSubview:[self makeBtn:CGRectMake(148, 170, 134, 26)
            title:@"طرد المحدد" bg:kickOrange action:@selector(kickSelected:)]];
        [self.menuPanel addSubview:[self makeBtn:CGRectMake(8, 198, 134, 26)
            title:@"نسخ الاسم" bg:darkGray action:@selector(copySelectedName:)]];
        [self.menuPanel addSubview:[self makeBtn:CGRectMake(148, 198, 134, 26)
            title:@"تغيير اسمي" bg:darkGray action:@selector(promptSelfNickname:)]];

        // Personal nickname shortcuts: visible, deliberate single-tap actions.
        // The second title stays legible even though its submitted value is a single mark.
        NSArray<NSString *> *presetLabels = @[@"²̶²̶ᴀᴅ̶ɴ̶ᴍᴏһᴀ", @"الاسم ٢", @"؟"];
        const CGRect presetFrames[] = {CGRectMake(8, 226, 134, 26),
            CGRectMake(148, 226, 64, 26), CGRectMake(218, 226, 64, 26)};
        for (NSInteger i = 0; i < 3; ++i) {
            UIButton *preset = [self makeBtn:presetFrames[i] title:presetLabels[i]
                bg:hostBlue action:@selector(applySelfNicknamePreset:)];
            preset.tag = i;
            preset.accessibilityLabel = [NSString stringWithFormat:@"الاسم الأساسي %ld", (long)i + 1];
            [self.menuPanel addSubview:preset];
        }
        UIView *sectionDivider = [[UIView alloc] initWithFrame:CGRectMake(8, 252, 274, 0.5)];
        sectionDivider.backgroundColor = [UIColor colorWithWhite:1 alpha:0.12];
        [self.menuPanel addSubview:sectionDivider];

        self.hostLockButton = [self makeBtn:CGRectMake(148, 254, 134, 26)
            title:@"استعادة تلقائية: إيقاف" bg:darkGray action:@selector(toggleAutoHost:)];
        [self.menuPanel addSubview:self.hostLockButton];
        self.antiKickLockButton = [self makeBtn:CGRectMake(8, 254, 134, 26)
            title:@"قفل البقاء: تلقائي" bg:darkGray action:@selector(toggleAntiKickHardLock:)];
        [self.menuPanel addSubview:self.antiKickLockButton];
        self.privacyHiddenButton = [self makeBtn:CGRectMake(8, 282, 134, 26)
            title:@"الروم: غير متاح" bg:darkGray action:@selector(toggleRoomEntryQuick:)];
        [self.menuPanel addSubview:self.privacyHiddenButton];
        UIColor *clockTeal = [UIColor colorWithRed:0.24 green:0.32 blue:0.42 alpha:1];
        self.roundClockButton = [self makeBtn:CGRectMake(148, 282, 134, 26)
            title:@"وقت الجولة" bg:clockTeal action:@selector(openInstantClock:)];
        self.roundClockButton.titleLabel.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightSemibold];
        self.roundClockButton.layer.cornerRadius = 9.0;
        self.roundClockButton.layer.borderWidth = 0.75;
        self.roundClockButton.layer.borderColor = [UIColor colorWithRed:0.59 green:0.68 blue:0.77 alpha:0.40].CGColor;
        [self.menuPanel addSubview:self.roundClockButton];
        // Nonfunctional grenade-restock button removed from the menu.
        [self.menuPanel addSubview:[self makeBtn:CGRectMake(8, 310, 80, 26)
            title:@"سعة الروم" bg:hostBlue action:@selector(promptRoomCapacity:)]];
        UIButton *pairName = [self makeBtn:CGRectMake(94, 310, 112, 26)
            title:@"مطابقة الاسم المحدد" bg:darkGray action:@selector(pairSelectedDisplayName:)];
        pairName.titleLabel.adjustsFontSizeToFitWidth = YES;
        pairName.titleLabel.minimumScaleFactor = 0.75;
        pairName.accessibilityHint = @"يستخدم الاسم الظاهر المحدد لحسابك فقط";
        [self.menuPanel addSubview:pairName];
        [self.menuPanel addSubview:[self makeBtn:CGRectMake(212, 310, 70, 26)
            title:@"استعادة اسمي" bg:darkGray action:@selector(restorePairedDisplayName:)]];
        // OGS60: compact rows keep every control on the same screen.
        // The stale knife-range, chat-hook and local-ban switches are omitted;
        // none has a verified working runtime effect in the supplied trace.

        [self.containerView addSubview:self.menuPanel];
        [self setupInstantClockPanel:gw];
        self.containerView.floatingButton = self.floatingButton;
        self.containerView.menuPanel = self.menuPanel;
        [gw addSubview:self.containerView];
        [gw bringSubviewToFront:self.containerView];
        [self ensureMenuVisible];

        self.masterTimer = [NSTimer scheduledTimerWithTimeInterval:0.18 target:self selector:@selector(onMasterTick) userInfo:nil repeats:YES];
        self.masterTimer.tolerance = 0.03;

        [self fetchGitHubCloudConfigWithFeedback:NO];
    });
}

- (void)showQuickNotice:(NSString *)message {
    if (!message.length || !self.nameChangeToast) return;
    NSUInteger token = ++self.toastSequence;
    self.nameChangeToast.alpha = 1.0f;
    self.nameChangeToast.text = message;
    self.nameChangeToast.hidden = NO;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.75 * NSEC_PER_SEC)),
        dispatch_get_main_queue(), ^{
            if (self.toastSequence != token) return;
            [UIView animateWithDuration:0.2 animations:^{ self.nameChangeToast.alpha = 0.0; }
                completion:^(BOOL finished) { if (finished && self.toastSequence == token) {
                    self.nameChangeToast.hidden = YES; self.nameChangeToast.alpha = 1.0;
                }}];
        });
}

- (void)giveHostToSelected:(UIButton *)sender {
    (void)sender;
    OGSRoomSnapshot peers = OGSCurrentSnapshot();
    uint32_t ix = __atomic_load_n(&gOGS.selectedPeer,__ATOMIC_ACQUIRE);
    int32_t target = peers.inRoom && ix < peers.count ? peers.peers[ix].actorID : 0;
    if (!target || target != self.selectionActor51 ||
        peers.roomAddress != self.selectionRoom51) {
        [self showQuickNotice:@"اختر لاعبًا وانتظر تحديث القائمة قبل تسليم الهوست"];
        return;
    }
    OGSQueueHostHandoff(target);
    [self showQuickNotice:OGSHostHandoffStatus()];
}

- (void)syncCloudTapped:(UIButton *)sender {
    [self fetchGitHubCloudConfigWithFeedback:YES];
}

- (void)tryFetchFromCandidateURLs:(NSArray<NSString *> *)candidates index:(NSUInteger)idx showFeedback:(BOOL)showFeedback {
    if (idx >= candidates.count) {
        if (showFeedback) self.statusLabel.text = @"تأكد أن المستودع Public وملف JSON موجود";
        return;
    }

    NSString *baseUrl = candidates[idx];
    NSString *sep = [baseUrl containsString:@"?"] ? @"&" : @"?";
    NSString *bustUrl = [NSString stringWithFormat:@"%@%@t=%lld", baseUrl, sep, (long long)([[NSDate date] timeIntervalSince1970] * 1000)];
    NSURL *url = [NSURL URLWithString:bustUrl];
    if (!url) {
        [self tryFetchFromCandidateURLs:candidates index:idx + 1 showFeedback:showFeedback];
        return;
    }

    NSURLRequest *req = [NSURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalAndRemoteCacheData timeoutInterval:6.0];
    [[[NSURLSession sharedSession] dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSHTTPURLResponse *httpResp = [response isKindOfClass:[NSHTTPURLResponse class]] ? (NSHTTPURLResponse *)response : nil;
        if (error || !data || (httpResp && httpResp.statusCode != 200)) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [self tryFetchFromCandidateURLs:candidates index:idx + 1 showFeedback:showFeedback];
            });
            return;
        }

        NSDictionary *json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        if (![json isKindOfClass:[NSDictionary class]]) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [self tryFetchFromCandidateURLs:candidates index:idx + 1 showFeedback:showFeedback];
            });
            return;
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            [self applyCloudConfigDictionary:json];
            if (showFeedback) self.statusLabel.text = @"تم التحديث من GitHub بنجاح ✅";
        });
    }] resume];
}

- (void)fetchGitHubCloudConfigWithFeedback:(BOOL)showFeedback {
    if (showFeedback) self.statusLabel.text = @"جاري التحديث من GitHub...";
    NSString *savedCustom = [[NSUserDefaults standardUserDefaults] stringForKey:@"OGS_GitHubConfigURL"];
    NSArray<NSString *> *candidates = OGSCandidateCloudURLs(savedCustom ?: kDefaultGitHubConfigURL);
    [self tryFetchFromCandidateURLs:candidates index:0 showFeedback:showFeedback];
}

- (void)applyCloudConfigDictionary:(NSDictionary *)json {
    if ([json[@"kick_message"] isKindOfClass:[NSString class]]) {
        const char *utf8 = [json[@"kick_message"] UTF8String];
        if (utf8) {
            os_unfair_lock_lock(&gStateLock);
            snprintf(gOGS.customKickPhrase, sizeof(gOGS.customKickPhrase), "%s", utf8);
            os_unfair_lock_unlock(&gStateLock);
        }
    }
    if ([json[@"default_speed"] isKindOfClass:[NSNumber class]]) {
        [self applySpeed:[json[@"default_speed"] floatValue]];
    }
    os_unfair_lock_lock(&gBanSetLock);
    if ([json[@"banned_names"] isKindOfClass:[NSArray class]]) {
        for (id item in (NSArray *)json[@"banned_names"]) {
            if ([item isKindOfClass:[NSString class]]) {
                NSString *norm = OGSNormalizeKey(item);
                if (norm.length > 0) [self.bannedNames addObject:norm];
            }
        }
    }
    if ([json[@"banned_ids"] isKindOfClass:[NSArray class]]) {
        for (id item in (NSArray *)json[@"banned_ids"]) {
            if ([item isKindOfClass:[NSNumber class]]) [self.bannedActorIDs addObject:item];
        }
    }
    os_unfair_lock_unlock(&gBanSetLock);
    [self saveLocalBans];
    [self refreshUI];
}

- (void)onMasterTick {
    [self refreshInstantClock];
    [self ensureMenuVisible];
    double now = CFAbsoluteTimeGetCurrent();
    os_unfair_lock_lock(&gStateLock);
    double lastUnity = gOGS.lastUnityFrameTick;
    os_unfair_lock_unlock(&gStateLock);

    // إذا كانت هوكات التحديث في اللعبة متوقفة، ننفذ التحديث من المؤقت الاحتياطي بأمان
    if ((now - lastUnity) > 0.35) {
        static double s_lastHookRetry = 0.0;
        if ((now - s_lastHookRetry) >= 2.0) {
            s_lastHookRetry = now;
            OGSInstallHooks();
        }
        // Crash 7567FE79: Calling OGSUpdateRoomSnapshot from this UIKit
        // NSTimer entered IL2CPP object/peer code on an unsupported call path.
        // Read-only Mach VM reads only. No managed calls from UIKit timer.
        OGSRefreshReadOnlyPresence();
        @autoreleasepool { OGSRefreshReadOnlyRoster(); }
    }
    [self updateSessionNameHistory];
    [self presentTeamConsentIfNeeded];
    NSString *chatNotice = nil;
    os_unfair_lock_lock(&gOGS62ChatLock);
    uint64_t chatVersion = gOGS62NoticeVersion;
    if (chatVersion != self.quickChatNoticeVersion) chatNotice = gOGS62Notice;
    // Expire an unprocessed request even if the chat component stops updating.
    if (gOGS62PendingMessage && (now < gOGS62QueuedAt || now - gOGS62QueuedAt > 5.0)) {
        gOGS62PendingMessage = nil;
        gOGS62PendingRoom = 0;
        gOGS62PendingActor = 0;
        gOGS62QueuedAt = 0;
        chatNotice = @"انتهت مهلة الشات؛ لم يثبت الإرسال";
        gOGS62Notice = chatNotice;
        chatVersion = ++gOGS62NoticeVersion;
    }
    os_unfair_lock_unlock(&gOGS62ChatLock);
    if (chatVersion != self.quickChatNoticeVersion) {
        self.quickChatNoticeVersion = chatVersion;
        if (chatNotice.length) self.statusLabel.text = chatNotice; // no floating chat toast
    }
    uint64_t version = 0;
    NSString *handoff = nil;
    os_unfair_lock_lock(&gOGSHandoffLock);
    version = gOGSHandoffStatusVersion;
    if (version != self.handoffNoticeVersion) handoff = gOGSHandoffMessage;
    os_unfair_lock_unlock(&gOGSHandoffLock);
    if (version != self.handoffNoticeVersion) {
        self.handoffNoticeVersion = version;
        [self showQuickNotice:handoff];
    }

    if (!self.menuPanel || self.menuPanel.hidden) return;
    [self refreshUI];
}

- (NSString *)sessionIdentityKey:(const OGSPeerSnapshot *)peer
                         roster:(const OGSRoomSnapshot *)roster {
    if (!peer || peer->actorID <= 0) return nil;
    NSString *uid = [NSString stringWithUTF8String:peer->userId];
    if (uid.length && roster) {
        int matches = 0;
        for (uint32_t i = 0; i < roster->count; ++i)
            if (strcmp(roster->peers[i].userId, peer->userId) == 0) ++matches;
        if (matches == 1) return [@"u:" stringByAppendingString:uid];
    }
    // The actor fallback cannot identify the same account after reconnect.
    return [NSString stringWithFormat:@"a:%d", peer->actorID];
}

- (void)updateSessionNameHistory {
    OGSRoomSnapshot snapshot = OGSCurrentSnapshot();
    // Use the actual published snapshot room: gOGSRosterLastRoom is populated
    // only by the read-only fallback and can remain zero when Unity Update
    // is healthy. That caused the previous tracker to appear permanently off.
    uintptr_t room = snapshot.inRoom ? snapshot.roomAddress : 0;
    int32_t localActor = snapshot.inRoom ?
        __atomic_load_n(&gOGSPresenceActorID,__ATOMIC_ACQUIRE) : 0;
    bool changedLocal = localActor > 0 && self.sessionNameLocalActor > 0 &&
        localActor != self.sessionNameLocalActor;
    if (room != self.sessionNameRoom || changedLocal) {
        self.sessionNameRoom = room;
        [self.sessionNameHistory removeAllObjects];
        [self.sessionNameCandidates removeAllObjects];
        [self.sessionNameCandidateSamples removeAllObjects];
        [self.sessionNameLastActor removeAllObjects];
        os_unfair_lock_lock(&gOGSUserIdCacheLock);
        for (auto &entry : gOGSUserIdCache) entry = {};
        gOGSUserIdCacheReplace = 0;
        os_unfair_lock_unlock(&gOGSUserIdCacheLock);
    }
    if (localActor > 0) self.sessionNameLocalActor = localActor;
    if (!room) {
        self.sessionNameLocalActor = 0;
        __atomic_store_n(&gOGSNameStableIdsAvailable,0u,__ATOMIC_RELEASE);
        return;
    }
    uint32_t stableIds = 0;
    for (uint32_t i = 0; i < snapshot.count; ++i) {
        const OGSPeerSnapshot *peer = &snapshot.peers[i];
        if (peer->actorID <= 0) continue;
        NSString *name = [NSString stringWithUTF8String:peer->name];
        if (!name.length) continue;
        NSString *key = [self sessionIdentityKey:peer roster:&snapshot];
        if (!key.length) continue;
        if ([key hasPrefix:@"u:"]) ++stableIds;
        NSMutableArray<NSString *> *names = self.sessionNameHistory[key];
        if (!names) {
            names = [NSMutableArray arrayWithObject:name];
            self.sessionNameHistory[key] = names;
            self.sessionNameLastActor[key] = @(peer->actorID);
        } else if ([names.lastObject isEqualToString:name]) {
            [self.sessionNameCandidates removeObjectForKey:key];
            [self.sessionNameCandidateSamples removeObjectForKey:key];
            self.sessionNameLastActor[key] = @(peer->actorID);
        } else {
            // Require two consecutive consistent snapshots: roster updates
            // can briefly show stale/uninitialized names during scene changes.
            NSString *candidate = self.sessionNameCandidates[key];
            NSUInteger samples = [candidate isEqualToString:name] ?
                [self.sessionNameCandidateSamples[key] unsignedIntegerValue]+1 : 1;
            self.sessionNameCandidates[key] = name;
            self.sessionNameCandidateSamples[key] = @(samples);
            if (samples < 2) continue;
            NSString *previous = names.lastObject;
            BOOL sameUserRejoined = [key hasPrefix:@"u:"] &&
                [self.sessionNameLastActor[key] intValue] != peer->actorID;
            if (names.count >= 8) [names removeObjectAtIndex:0];
            [names addObject:name];
            self.sessionNameLastActor[key] = @(peer->actorID);
            [self.sessionNameCandidates removeObjectForKey:key];
            [self.sessionNameCandidateSamples removeObjectForKey:key];
            // Keep local history but do not interrupt play with name notifications.
            (void)previous; (void)sameUserRejoined;
            __atomic_fetch_add(&gOGSNameNotifications,1u,__ATOMIC_RELAXED);
        }
    }
    __atomic_store_n(&gOGSNameStableIdsAvailable,stableIds,__ATOMIC_RELEASE);
}
- (void)copySelectedName:(UIButton *)sender {
    (void)sender;
    OGSRoomSnapshot snapshot = OGSCurrentSnapshot();
    uint32_t index = __atomic_load_n(&gOGS.selectedPeer, __ATOMIC_ACQUIRE);
    if (!snapshot.inRoom || index >= snapshot.count) {
        self.statusLabel.text = @"القائمة خالية أو غير متاحة؛ لا يوجد اسم للنسخ";
        return;
    }
    NSString *name = [NSString stringWithUTF8String:snapshot.peers[index].name];
    if (!name.length) return;
    [UIPasteboard generalPasteboard].string = name;
    self.statusLabel.text = [NSString stringWithFormat:@"نُسخ الاسم: %@", name];
}
- (void)showSelectedNameHistory:(UIButton *)sender {
    (void)sender;
    OGSRoomSnapshot snapshot = OGSCurrentSnapshot();
    uint32_t index = __atomic_load_n(&gOGS.selectedPeer, __ATOMIC_ACQUIRE);
    if (!snapshot.inRoom || index >= snapshot.count) {
        self.statusLabel.text = @"اختر لاعبًا من القائمة أولًا";
        return;
    }
    OGSPeerSnapshot peer = snapshot.peers[index];
    NSString *identityKey = [self sessionIdentityKey:&peer roster:&snapshot];
    NSArray<NSString *> *names = [self.sessionNameHistory[identityKey] copy];
    NSString *last = [NSString stringWithUTF8String:peer.name] ?: @"غير معروف";
    BOOL hasUserId = [identityKey hasPrefix:@"u:"];
    NSString *message = names.count > 1 ?
        [NSString stringWithFormat:@"أسماء رُصدت لهذا اللاعب أثناء الغرفة:\n%@\n\n%@",
             [names componentsJoinedByString:@" ← "],
             hasUserId ? @"المطابقة تستخدم UserId المنشور من Photon؛ ليست إثبات ملكية حساب." :
                 @"UserId غير متاح؛ المطابقة محصورة برقم Actor الحالي."] :
        [NSString stringWithFormat:@"Actor #%d: %@\nلم يُرصد تغيير بعد اكتمال قراءتين متتاليتين. %@",
             peer.actorID, last, hasUserId ? @"UserId متاح محليًا" : @"UserId غير متاح"];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"سجل الأسماء المحلي"
        message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"نسخ" style:UIAlertActionStyleDefault
        handler:^(UIAlertAction *action) {
            (void)action;
            [UIPasteboard generalPasteboard].string =
                names.count ? [names componentsJoinedByString:@" ← "] : last;
        }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"إغلاق"
        style:UIAlertActionStyleCancel handler:nil]];
    UIViewController *root = [self gameMainWindow].rootViewController;
    if (root && !root.presentedViewController)
        [root presentViewController:alert animated:YES completion:nil];
}
- (void)refreshUI {
    OGSRoomSnapshot snapshot = OGSCurrentSnapshot();
    uint32_t count = snapshot.count;
    double lastUpdate = 0.0;
    os_unfair_lock_lock(&gStateLock);
    lastUpdate = gOGS.lastUnityFrameTick;
    os_unfair_lock_unlock(&gStateLock);
    BOOL hookActive = lastUpdate > 0.0 && (CFAbsoluteTimeGetCurrent() - lastUpdate) <= 0.5;
    BOOL autoArmed = __atomic_load_n(&gOGSAutoEnabled, __ATOMIC_ACQUIRE) != 0;
    // Render privacy from fresh room memory, not a claimed local UI state.
    uintptr_t privacyRoom = 0;
    int32_t privacyLocal = 0, privacyMaster = 0;
    bool privacyOpen = true, privacyVisible = true;
    BOOL privacyReadable = OGSReadAutoRoom(&privacyRoom, &privacyLocal, &privacyMaster) &&
        OGSReadRoomPrivacy(privacyRoom, &privacyOpen, &privacyVisible);
    BOOL closedActive = privacyReadable && !privacyOpen;
    UIColor *privacyGray = [UIColor colorWithRed:0.185 green:0.205 blue:0.24 alpha:1.0];
    UIColor *privacyGreen = [UIColor colorWithRed:0.23 green:0.35 blue:0.33 alpha:1.0];
    if (self.privacyHiddenButton) {
        NSString *privacyTitle = !privacyReadable ? @"الروم: غير متاح" :
            privacyVisible ? (privacyOpen ? @"الروم: مفتوح" : @"الروم: ظاهر ومغلق") :
            (privacyOpen ? @"الروم: مخفي" : @"مخفي ومغلق");
        [self.privacyHiddenButton setTitle:privacyTitle forState:UIControlStateNormal];
        self.privacyHiddenButton.backgroundColor = !privacyReadable || !privacyOpen ? privacyGray :
            (privacyVisible ? privacyGreen : [UIColor colorWithRed:0.24 green:0.32 blue:0.42 alpha:1.0]);
    }
    if (self.privacyClosedButton) {
        [self.privacyClosedButton setTitle:closedActive ? @"فتح الدخول" :
             @"الدخول: مفتوح" forState:UIControlStateNormal];
        self.privacyClosedButton.backgroundColor = !closedActive && privacyReadable ?
             privacyGreen : privacyGray;
    }
    NSString *autoTitle = autoArmed ? @"استعادة تلقائية: مفعلة 👑" : @"استعادة تلقائية: إيقاف";
    if (self.hostLockButton && ![self.hostLockButton.currentTitle isEqualToString:autoTitle]) {
        [self.hostLockButton setTitle:autoTitle forState:UIControlStateNormal];
        self.hostLockButton.backgroundColor = autoArmed ?
            [UIColor colorWithRed:0.23 green:0.35 blue:0.33 alpha:1.0] :
            [UIColor colorWithRed:0.185 green:0.205 blue:0.24 alpha:1.0];
    }
    // Keep the release label exact and stable; live state belongs below it.
    int32_t readPresence = __atomic_load_n(&gOGSPresenceReadOnly, __ATOMIC_ACQUIRE);
    int32_t localActor = __atomic_load_n(&gOGSPresenceActorID, __ATOMIC_ACQUIRE);
    int32_t localMaster = __atomic_load_n(&gOGSLocalMasterActorID, __ATOMIC_ACQUIRE);
    self.titleLabel.text = @"OGS68";
    uint32_t selected = __atomic_load_n(&gOGS.selectedPeer, __ATOMIC_ACQUIRE);

    if (count == 0) {
        __atomic_store_n(&gOGS.selectedPeer, 0, __ATOMIC_RELEASE);
        self.selectionActor51=0;self.selectionRoom51=0;
        self.playerLabel.text = hookActive ? @"المحدد: لا يوجد لاعبين معك حالياً" :
            @"قائمة اللاعبين غير متاحة: تحديث اللعبة متوقف";
    } else {
        if (selected >= count) {
            selected = 0;
            __atomic_store_n(&gOGS.selectedPeer, 0, __ATOMIC_RELEASE);
        }
        OGSPeerSnapshot peer = snapshot.peers[selected];
        NSString *name = [NSString stringWithUTF8String:peer.name];
        if (!name.length) name = @"لاعب";
        self.selectionActor51=peer.actorID;self.selectionRoom51=snapshot.roomAddress;
        self.playerLabel.text = [NSString stringWithFormat:@"(%u/%u) %@ [#%d]%@",
                                 selected + 1, count, name, peer.actorID, peer.isHost ? @" 👑" : @""];
    }

    uint32_t blocked = __atomic_load_n(&gOGS.blockedKicksCount, __ATOMIC_RELAXED);
    int32_t retries = 0;
    char hjBuf[OGS_MAX_NAME_BYTES];
    memset(hjBuf, 0, sizeof(hjBuf));

    os_unfair_lock_lock(&gStateLock);
    retries = gOGS.kickRetries;
    memcpy(hjBuf, gOGS.lastHijackerName, sizeof(hjBuf));
    os_unfair_lock_unlock(&gStateLock);

    if (!OGSFindGameImage()) {
        self.statusLabel.text = @"تعذر العثور على صورة اللعبة fps؛ البيانات والهوست غير متاحين";
    } else if (__atomic_load_n(&gOGS.magicBulletOn, __ATOMIC_ACQUIRE)) {
        uint32_t calls = __atomic_load_n(&gMagicCallbacks, __ATOMIC_RELAXED);
        uint32_t reads = __atomic_load_n(&gMagicArrayReads, __ATOMIC_RELAXED);
        uint32_t edits = __atomic_load_n(&gMagicMutations, __ATOMIC_RELAXED);
        self.statusLabel.text = [NSString stringWithFormat:@"السحري: مرور %u | مصفوفة %u | تعديل %u", calls, reads, edits];
    } else if (__atomic_load_n(&gOGS.godModeOn, __ATOMIC_ACQUIRE)) {
        uint32_t calls = __atomic_load_n(&gGodCallbacks, __ATOMIC_RELAXED);
        uint32_t blocks = __atomic_load_n(&gGodLocalBypasses, __ATOMIC_RELAXED);
        uint32_t unknown = __atomic_load_n(&gGodUnverifiedPasses, __ATOMIC_RELAXED);
        self.statusLabel.text = [NSString stringWithFormat:@"الدرع: ورود %u | منع %u | مجهول %u", calls, blocks, unknown];
    } else if (retries > 0) {
        self.statusLabel.text = @"جاري إرسال حزمة الطرد للسيرفر...";
    } else if (hjBuf[0] != '\0') {
        NSString *hj = [NSString stringWithUTF8String:hjBuf];
        self.statusLabel.text = [NSString stringWithFormat:@"آخر سارق: %@ | صد طرد: %u 🛡️", hj ?: @"", blocked];
    } else {
        int32_t presence = __atomic_load_n(&gOGSPresenceReadOnly, __ATOMIC_ACQUIRE);
        NSString *roomLine = hookActive ?
            (snapshot.inRoom ? (snapshot.isMaster ? @"هوست: أنت 👑" : @"داخل الروم | الهوست لغيرك") : @"خارج الروم") :
            (presence == 1 && localMaster > 0 && localActor > 0 ?
                (localMaster == localActor ? @"داخل الروم | أنت الهوست محليًا" :
                 [NSString stringWithFormat:@"داخل الروم | الهوست محليًا #%d", localMaster]) :
             presence == 2 ? @"لا توجد غرفة في الذاكرة المحلية" : @"حالة الروم أو الهوست غير مؤكدة");
        self.statusLabel.text = [NSString stringWithFormat:@"%@ | صد طرد: %u 🛡️",
                                 roomLine, blocked];
    }
    os_unfair_lock_lock(&ogs46::lock);
    ogs46::Training51 lab = ogs46::training51;
    NSString *labMessage = ogs46::training51Message;
    os_unfair_lock_unlock(&ogs46::lock);
    self.training51Label.text = [NSString stringWithFormat:@"%@\nرمي:%llu | إطلاق:%llu | عينات:%llu", labMessage,
        (unsigned long long)lab.throws, (unsigned long long)lab.shots, (unsigned long long)lab.frames];
    [self.training51Button setTitle:lab.armed ? @"إيقاف المختبر الخاص" : @"مختبر المحدد: علامة + قياس قنابل" forState:UIControlStateNormal];
    os_unfair_lock_lock(&ogs46::lock); bool flightOn = ogs46::flightWanted; os_unfair_lock_unlock(&ogs46::lock);
    self.flightPad.hidden = !flightOn;
    [self.flightButton setTitle:flightOn ? @"الطيران: مفعّل — اضغط للإيقاف" : @"الطيران: إيقاف" forState:UIControlStateNormal];
    BOOL shieldOn = __atomic_load_n(&gOGS.godModeOn, __ATOMIC_ACQUIRE) != 0;
    uintptr_t shieldBound = __atomic_load_n(&gOGS46ShieldRoom, __ATOMIC_ACQUIRE);
    [self.godModeButton setTitle:shieldOn ?
        (shieldBound ? @"الدرع: مسلّح (هوست فقط)" : @"الدرع: انتظار تحقق الهوست") :
        @"درع الحماية: إيقاف" forState:UIControlStateNormal];
    [self.unbanButton setTitle:[NSString stringWithFormat:@"فك الحظر (%lu)", (unsigned long)[self bannedCountSafe]] forState:UIControlStateNormal];
}

- (void)showHookDiagnostics:(UITapGestureRecognizer *)gesture {
    (void)gesture;
    uintptr_t cashSlot = OGSResolveRVA(gOffsets.tblCashUpdate);
    uintptr_t chatSlot = OGSResolveRVA(gOffsets.tblChatUpdate);
    void *cashFn = NULL, *chatFn = NULL;
    BOOL cashReadable = cashSlot && OGSReadPointer(cashSlot, &cashFn);
    BOOL chatReadable = chatSlot && OGSReadPointer(chatSlot, &chatFn);
    BOOL cashHook = cashReadable && cashFn == (void *)&hook_CashUpdate;
    BOOL chatHook = chatReadable && chatFn == (void *)&hook_ChatUpdate;
    BOOL cashWritable = cashSlot && OGSIsWritableMappedSlot(cashSlot);
    BOOL chatWritable = chatSlot && OGSIsWritableMappedSlot(chatSlot);
    double lastTick = 0.0;
    os_unfair_lock_lock(&gStateLock);
    lastTick = gOGS.lastUnityFrameTick;
    os_unfair_lock_unlock(&gStateLock);
    double age = lastTick > 0.0 ? CFAbsoluteTimeGetCurrent() - lastTick : -1.0;
    OGSRoomSnapshot snap = OGSCurrentSnapshot();
    int32_t queued = __atomic_load_n(&gOGS.forceHostReq, __ATOMIC_ACQUIRE);
    NSString *details = [NSString stringWithFormat:
        @"غرفة: %@ | المالك حسب اللعبة: %@\n"
         "تحديث Cash/Chat القديم فقط: %@\n"
         "آخر تحديث منذ: %@\n"
         "Cash hook: %@ | خانة قابلة للكتابة: %@\n"
         "Chat hook: %@ | خانة قابلة للكتابة: %@\n"
         "طلب في الانتظار: %@\n"
         "تغير صلاحية المالك لا يثبت إلا من حالة Photon.",
        age >= 0.0 && age <= 0.5 ? (snap.inRoom ? @"داخل" : @"خارج") :
            (__atomic_load_n(&gOGSPresenceReadOnly, __ATOMIC_ACQUIRE) == 1 ? @"مرصودة من الذاكرة" :
             __atomic_load_n(&gOGSPresenceReadOnly, __ATOMIC_ACQUIRE) == 2 ? @"لا توجد غرفة محلياً" : @"غير مؤكدة"),
        age >= 0.0 && age <= 0.5 ? (snap.isMaster ? @"أنت" : @"لاعب آخر") :
            (__atomic_load_n(&gOGSPresenceReadOnly, __ATOMIC_ACQUIRE) == 1 &&
             __atomic_load_n(&gOGSLocalMasterActorID, __ATOMIC_ACQUIRE) > 0 &&
             __atomic_load_n(&gOGSPresenceActorID, __ATOMIC_ACQUIRE) > 0 ?
                (__atomic_load_n(&gOGSLocalMasterActorID, __ATOMIC_ACQUIRE) ==
                 __atomic_load_n(&gOGSPresenceActorID, __ATOMIC_ACQUIRE) ?
                 @"أنت (محليًا)" :
                 [NSString stringWithFormat:@"لاعب %d (محليًا)",
                    __atomic_load_n(&gOGSLocalMasterActorID, __ATOMIC_ACQUIRE)]) :
                @"غير مؤكد"),
        age >= 0.0 && age <= 0.5 ? @"نشط" : @"متوقف",
        age >= 0.0 ? [NSString stringWithFormat:@"%.1f ثانية", age] : @"لا يوجد",
        cashHook ? @"مركب" : (cashReadable ? @"غير مركب" : @"غير قابل للقراءة"),
        cashWritable ? @"نعم" : @"لا",
        chatHook ? @"مركب" : (chatReadable ? @"غير مركب" : @"غير قابل للقراءة"),
        chatWritable ? @"نعم" : @"لا",
        queued ? @"نعم" : @"لا"];
    details = [details stringByAppendingFormat:@"\nOGS51 bounded request trace:\n%@", ogs46::trace51Text()];
    details = [details stringByAppendingFormat:
        @"\nStage22: legacy chat hooks DISABLED (wrong constructor slots)"
         "\nOnEvent install failures=%u | Update install failures=%u"
         "\nPhoton responses hook status=%u (1=installed,2=bad slot,3=unavailable)"
         "\nOpResponse entry=%llu exit=%llu | Op252 replies=%llu"
         "\nOp252 return 0=%llu nonzero=%llu parsefail=%u lastReturn=%d"
         "\nOp252 includes ALL room properties; not proof of Master authority.",
        __atomic_load_n(&gOGSOnEventInstallFailures, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSPhotonUpdateInstallFailures, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSResponseHookStatus, __ATOMIC_ACQUIRE),
        (unsigned long long)__atomic_load_n(&gOGSResponseEntryCalls, __ATOMIC_RELAXED),
        (unsigned long long)__atomic_load_n(&gOGSResponseExitCalls, __ATOMIC_RELAXED),
        (unsigned long long)__atomic_load_n(&gOGSSetProps252Replies, __ATOMIC_RELAXED),
        (unsigned long long)__atomic_load_n(&gOGSSetProps252ZeroReturn, __ATOMIC_RELAXED),
        (unsigned long long)__atomic_load_n(&gOGSSetProps252NonzeroReturn, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSSetProps252ParseErrors, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSSetProps252LastReturnCode, __ATOMIC_ACQUIRE)];
    details = [details stringByAppendingFormat:
        @"\nStage23 cached Update: status=%u (1=already,2=repaired,3=not ready,4=identity,5=memory,6=mismatch)"
         "\nCache repair attempts=%u | matched=%u | last pointer=0x%llx"
         "\nDoes NOT change Event203, host rate limits, or other method caches.",
        __atomic_load_n(&gOGSCachedUpdateStatus, __ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGSCachedUpdateAttempts, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSCachedUpdateEntryMatched, __ATOMIC_RELAXED),
        (unsigned long long)__atomic_load_n(&gOGSCachedUpdateObservedEntry,
                                              __ATOMIC_ACQUIRE)];
    details = [details stringByAppendingFormat:
        @"\nStage24 Master receiver cache status W/P/T/PB/I/G=%u/%u/%u/%u/%u/%u"
         "\nStatus: 1=already,2=repaired,3=not ready,4=identity,5=memory,6=mismatch"
         "\nMaster receiver entries W/P/T/PB/I/G=%llu/%llu/%llu/%llu/%llu/%llu"
         "\nRepair scans=%u | receiver entries are NOT unique host transfers."
         "\nEvent203 and host request quotas are unchanged.",
        __atomic_load_n(&gOGSMasterCacheStatus[0], __ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGSMasterCacheStatus[1], __ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGSMasterCacheStatus[2], __ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGSMasterCacheStatus[3], __ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGSMasterCacheStatus[4], __ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGSMasterCacheStatus[5], __ATOMIC_ACQUIRE),
        (unsigned long long)__atomic_load_n(&gOGSMasterReceiverEntries[0], __ATOMIC_RELAXED),
        (unsigned long long)__atomic_load_n(&gOGSMasterReceiverEntries[1], __ATOMIC_RELAXED),
        (unsigned long long)__atomic_load_n(&gOGSMasterReceiverEntries[2], __ATOMIC_RELAXED),
        (unsigned long long)__atomic_load_n(&gOGSMasterReceiverEntries[3], __ATOMIC_RELAXED),
        (unsigned long long)__atomic_load_n(&gOGSMasterReceiverEntries[4], __ATOMIC_RELAXED),
        (unsigned long long)__atomic_load_n(&gOGSMasterReceiverEntries[5], __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSMasterCacheRounds, __ATOMIC_RELAXED)];
    details = [details stringByAppendingFormat:
        @"\nStage26 EntryGuard armed=%u | reclose queued=%u | local closed samples=%u"
         "\nEntryGuard no-master=%u | rate-limited=%u | changed-room disarms=%u"
         "\nRoom close only blocks NEW joins when server accepts it; not an anti-host takeover guarantee.",
        __atomic_load_n(&gOGSClosedGuardEnabled, __ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGSClosedGuardQueued, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSClosedGuardClosedObserved, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSClosedGuardNoAuthority, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSClosedGuardRateLimited, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSClosedGuardDisarmed, __ATOMIC_RELAXED)];
    details = [details stringByAppendingFormat:
        @"\nOGS31 MeleeLab mode=%u | ShootBullet cache=%u | FireOneShot cache=%u"
         "\nShootBullet=%u | FireOneShot=%u | knife type4=%u"
         "\nField changed=%u | restored=%u | private-room disarms=%u"
         "\nInvalid range=%u | range=%d -> %d"
         "\nNo local-host requirement; requires room open=0 visible=0."
         "\nThese are local probes, NOT server-confirmed hits.",
        __atomic_load_n(&gKnife29Mode, __ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGSMasterCacheStatus[8], __ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGSMasterCacheStatus[9], __ATOMIC_ACQUIRE),
        __atomic_load_n(&gKnife29Calls, __ATOMIC_RELAXED),
        __atomic_load_n(&gKnife28Calls, __ATOMIC_RELAXED),
        __atomic_load_n(&gKnife29KnifeCalls, __ATOMIC_RELAXED),
        __atomic_load_n(&gKnife29Changed, __ATOMIC_RELAXED),
        __atomic_load_n(&gKnife29Restored, __ATOMIC_RELAXED),
        __atomic_load_n(&gKnife29RoomRejected, __ATOMIC_RELAXED),
        __atomic_load_n(&gKnife29InvalidRange, __ATOMIC_RELAXED),
        __atomic_load_n(&gKnife29LastBaseRange, __ATOMIC_RELAXED),
        __atomic_load_n(&gKnife29LastTrialRange, __ATOMIC_RELAXED)];
    details = [details stringByAppendingFormat:
        @"\nOGS33 Grenades enabled=%u | UI taps=%u | armed times=%u"
         "\nFire2 cache=%u | GrenadeShootm cache=%u | Fire2 calls=%u"
         "\nThrow callbacks=%u | throws while armed=%u | type5=%u | other weapon=%u"
         "\nValid local grenade=%u | owner rejected=%u | invalid ammo=%u"
         "\nPreloaded=%u | post-restocked=%u | total writes=%u | conflicts=%u"
         "\nAmmo before=%d | after original=%d | after recorded=%d"
         "\nButton has NO room/player/master/visibility restrictions."
         "\nRuntime only touches verified local grenade ammo; server acceptance unconfirmed.",
        __atomic_load_n(&gOGSGrenade31Enabled, __ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGSGrenade33ToggleTaps, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade33ArmedCount, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSMasterCacheStatus[10], __ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGSMasterCacheStatus[11], __ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGSGrenade31Fire2Calls, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade31ThrowCalls, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade33ThrowsWhenArmed, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade31Type5Calls, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade32NotType5, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade32ThrowValidated, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade31LocalOwnerRejects, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade31InvalidCount, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade32Preloaded, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade32PostRestocked, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade31Replenished, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade32PreWriteErrors, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade31LastBefore, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade32LastAfterOriginal, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade31LastAfter, __ATOMIC_RELAXED)];
    details = [details stringByAppendingFormat:
        @"\nOGS34 Grenade ammo: read fail=%u | out-of-range=%u | not writable=%u"
         "\nRaw ammo before=%d | minus-one samples=%u | eligible=%u"
         "\nRaw ammo after=%d | after read fail=%u | after invalid=%u"
         "\nAllowed raw range -1..64. Local weapon type=5 and owner required."
         "\nNo room or host gating. Server acknowledgement not measured.",
        __atomic_load_n(&gOGSGrenade34AmmoReadFailed, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade34AmmoOutOfRange, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade34AmmoNotWritable, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade34LastRawAmmo, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade34AmmoMinusOne, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade34Eligible, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade34LastRawAfter, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade34AfterReadFailed, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade34AfterOutOfRange, __ATOMIC_RELAXED)];
    details = [details stringByAppendingFormat:
        @"\nOGS35 grenade phases: verified local=%u | post-original reads=%u"
         "\nRaw +0x12C changed during GrenadeShootm=%u | original missing=%u"
         "\nAdjacent +0x130 before=%d | after=%d | read failures=%u"
         "\nPOST samples now run even when the OGS34 range gate rejects."
         "\nAdjacent values are observations only; never modified.",
        __atomic_load_n(&gOGSGrenade35LocalPhaseSamples, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade35AfterReadOk, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade35ChangedDuringOriginal, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade35MissingOriginal, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade35BeforeAdjacent, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade35AfterAdjacent, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade35AdjacentReadFail, __ATOMIC_RELAXED)];
    details = [details stringByAppendingFormat:
        @"\nOGS36 self nickname: queued=%u | local applied=%u | rejected=%u | failed=%u"
         "\nOGS42 nickname: 1..100 graphemes; RLM/LRM/ZWJ/ZWNJ allowed."
         "\nOther format controls rejected; server nickname limit unknown."
         "\nName change is SELF-only; local readback is not server acknowledgement."
         "\nOGS36 shield: enabled=%u | damage callbacks=%u | local bypass=%u"
         "\nOther player passes=%u | unknown owner passes=%u"
         "\nToggle is unrestricted; protection requires verified local MasterClient + alive identity. Not non-host immunity.",
        __atomic_load_n(&gOGSSelfNicknameQueuedCount, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSSelfNicknameLocalApplied, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSSelfNicknameRejected, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSSelfNicknameFailed, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGS.godModeOn, __ATOMIC_ACQUIRE) ? 1u : 0u,
        __atomic_load_n(&gGodCallbacks, __ATOMIC_RELAXED),
        __atomic_load_n(&gGodLocalBypasses, __ATOMIC_RELAXED),
        __atomic_load_n(&gGodOtherPlayerPasses, __ATOMIC_RELAXED),
        __atomic_load_n(&gGodUnverifiedPasses, __ATOMIC_RELAXED)];
    details = [details stringByAppendingFormat:
        @"\nOGS42 grenade inventory probes: reads=%u | failures=%u | selection changes=%u"
         "\nGrenade array slots before=%d after=%d | selected index before=%d after=%d"
         "\nRead-only PlayerWeapons observation; not proof of restock.",
        __atomic_load_n(&gOGSGrenade39InventoryReads, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade39InventoryReadFailures, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade39SelectionChanges, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade39SlotsBefore, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade39SlotsAfter, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade39SelectedBefore, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSGrenade39SelectedAfter, __ATOMIC_RELAXED)];
    details = [details stringByAppendingFormat:
        @"\nOGS42 KillPlayer native bridge=%u | callbacks=%u | local=%u"
         " | other=%u | unknown=%u | local original forwarded=%u"
         "\nStatus 1=installed,2=wrong IPA stub,3=unavailable."
         "\nOGS42 local pre-kill playerKilled flag 0/1/unknown=%u/%u/%u"
         "\nKillPlayer always forwards to preserve PrepareRespawn;"
         " other death paths remain unverified.",
        __atomic_load_n(&gOGS40KillBridgeStatus, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGS40KillCallbacks, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGS40LocalKillCallbacks, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGS40OtherKillCallbacks, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGS40UnknownKillCallbacks, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGS42KillLocalOriginalForwarded, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGS42KillPreDeadFlagZero, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGS42KillPreDeadFlagOne, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGS42KillPreDeadFlagUnknown, __ATOMIC_RELAXED)];
    details = [details stringByAppendingFormat:
        @"\nOGS42 ApplyDamage native bridge: callbacks=%u | local bypass=%u"
         " | other passes=%u | unknown passes=%u"
         "\nHitBox and falling damage can call ApplyDamage directly; this"
         " bridge is independent from DamageRemote and KillPlayer."
         "\nReadout is local instrumentation, not server-authoritative immunity.",
        __atomic_load_n(&gGodApplyCallbacks, __ATOMIC_RELAXED),
        __atomic_load_n(&gGodApplyLocalBypasses, __ATOMIC_RELAXED),
        __atomic_load_n(&gGodApplyOtherPlayerPasses, __ATOMIC_RELAXED),
        __atomic_load_n(&gGodApplyUnknownPasses, __ATOMIC_RELAXED)];
    for (unsigned i = 0; i < 4; ++i) {
        NSString *name = @[@"Bomb near", @"Bomb far", @"C4 near", @"C4 far"][i];
        details = [details stringByAppendingFormat:
            @"\nOGS44 %@: bridge=%u | total=%u | local=%u | other=%u | unknown=%u"
             "\nLocal master/non-master/unknown=%u/%u/%u | pre-dead 0/1/unknown=%u/%u/%u",
            name, __atomic_load_n(&gOGS44Status[i], __ATOMIC_ACQUIRE),
            __atomic_load_n(&gOGS44Total[i], __ATOMIC_RELAXED),
            __atomic_load_n(&gOGS44Local[i], __ATOMIC_RELAXED),
            __atomic_load_n(&gOGS44Other[i], __ATOMIC_RELAXED),
            __atomic_load_n(&gOGS44Unknown[i], __ATOMIC_RELAXED),
            __atomic_load_n(&gOGS44LocalMaster[i], __ATOMIC_RELAXED),
            __atomic_load_n(&gOGS44LocalNonMaster[i], __ATOMIC_RELAXED),
            __atomic_load_n(&gOGS44LocalMasterUnknown[i], __ATOMIC_RELAXED),
            __atomic_load_n(&gOGS44PreFlagZero[i], __ATOMIC_RELAXED),
            __atomic_load_n(&gOGS44PreFlagOne[i], __ATOMIC_RELAXED),
            __atomic_load_n(&gOGS44PreFlagUnknown[i], __ATOMIC_RELAXED)];
    }
    details = [details stringByAppendingString:
        @"\nOGS45 explosion protection: verified local actor + master + alive; no privacy or crowd-size gate. "
         "Other and unknown calls forward. Remote authority and server response not verified."];
    details = [details stringByAppendingFormat:
        @"\nOGS45 local explosion blocks near/far/C4near/C4far=%u/%u/%u/%u",
        __atomic_load_n(&gOGS45ExplosionBlocked[0], __ATOMIC_RELAXED),
        __atomic_load_n(&gOGS45ExplosionBlocked[1], __ATOMIC_RELAXED),
        __atomic_load_n(&gOGS45ExplosionBlocked[2], __ATOMIC_RELAXED),
        __atomic_load_n(&gOGS45ExplosionBlocked[3], __ATOMIC_RELAXED)];
    details = [details stringByAppendingFormat:
        @"\nOGS42 room capacity: pending=%u | queued=%u | attempted=%u"
         " | local applied=%u | rejected=%u | failed=%u | below occupants=%u"
         "\nMaxPlayers before=%u | requested=%u | after=%u | occupants=%u"
         "\nReal roster getter verified=%u | failures=%u | cached players=%d"
         "\nNearby Op252 OK/error=%u/%u | last code=%d | Event253=%u | capacity after event=%u"
         "\nThese shared operations/events are NOT attributable ACKs."
         "\nLocal room update is NOT server proof; verify with another account.",
        __atomic_load_n(&gOGSRoomCapacityPending, __ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGSRoomCapacityQueued, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSRoomCapacityAttempted, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSRoomCapacityLocalApplied, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSRoomCapacityRejected, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSRoomCapacityFailed, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSRoomCapacityBelowOccupancy, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSRoomCapacityLastBefore, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSRoomCapacityLastTarget, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSRoomCapacityLastAfter, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSRoomCapacityLastOccupancy, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSRoomRosterGetterVerified, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSRoomRosterGetterFailures, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSRoomRosterObservedCount, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSRoomCapacityNearby252Ok, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSRoomCapacityNearby252Error, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSRoomCapacityNearby252LastCode, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSRoomCapacityNearby253, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSRoomCapacityAfter253, __ATOMIC_RELAXED)];
    details = [details stringByAppendingFormat:
        @"\nStage27 LeaveRoom cache=%u | local disconnect cache=%u | strict lock=%u"
         "\nLeaveRoom entry=%u blocked=%u forwarded=%u | DemoLeave entry=%u blocked=%u forwarded=%u"
         "\nLocal OnDisconnectedFromPhoton=%u | room vanished=%u"
         "\nNo Event203 + local disconnect means different Photon exit path, not confirmed attacker action.",
        __atomic_load_n(&gOGSMasterCacheStatus[6], __ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGSMasterCacheStatus[7], __ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGS.antiKickHardLock, __ATOMIC_ACQUIRE) ? 1u : 0u,
        __atomic_load_n(&gOGSLeaveRoomHookEntries, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSLeaveRoomBlocked, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSLeaveRoomForwarded, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSDemoLeaveEntries, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSDemoLeaveBlocked, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSDemoLeaveForwarded, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSWorkerPhotonDisconnectNotices, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSObservedRoomDisappearances, __ATOMIC_RELAXED)];
    details = [details stringByAppendingFormat:
        @"\nPhotonHandler.Update entry=%llu exit=%llu | privacy pending=%u | applied=%u | rejected=%u",
        (unsigned long long)__atomic_load_n(&gOGSPhotonHandlerUpdateCalls, __ATOMIC_RELAXED),
        (unsigned long long)__atomic_load_n(&gOGSPhotonHandlerUpdateExitCalls, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSPrivacyPending, __ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGSPrivacyApplied, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSPrivacyRejected, __ATOMIC_RELAXED)];
    details = [details stringByAppendingFormat:
        @"\nBackgroundTimeout local=%us status=%u | background trips=%u | same room locally=%u | unconfirmed=%u",
        __atomic_load_n(&gOGS67BackgroundTimeoutSeconds,__ATOMIC_RELAXED),
        __atomic_load_n(&gOGS67BackgroundTimeoutStatus,__ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGS67BackgroundTrips,__ATOMIC_RELAXED),
        __atomic_load_n(&gOGS67ResumeSameRoom,__ATOMIC_RELAXED),
        __atomic_load_n(&gOGS67ResumeUnconfirmed,__ATOMIC_RELAXED)];
    details = [details stringByAppendingFormat:@"\nCash calls: %llu | Chat calls: %llu\nNetwork events: %llu | Host switches: %llu",
        (unsigned long long)__atomic_load_n(&gOGSCashHookCalls, __ATOMIC_RELAXED),
        (unsigned long long)__atomic_load_n(&gOGSChatHookCalls, __ATOMIC_RELAXED),
        (unsigned long long)__atomic_load_n(&gOGSNetworkEvents, __ATOMIC_RELAXED),
        (unsigned long long)__atomic_load_n(&gOGSMasterSwitchEvents, __ATOMIC_RELAXED)];
    details = [details stringByAppendingFormat:
        @"\nManual kick: pending=%u | local API accepted=%u | rejected=%u | expired=%u"
         "\nStage25 kick UI denied=%u | wrong room/actor=%u"
         "\nSpeed setter: applied=%u | pending=%u | deferred=%u",
        __atomic_load_n(&gOGSManualKickPending, __ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGSManualKickSubmitted, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSManualKickRejected, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSManualKickExpired, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSManualKickPreflightDenied, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSRecoveryScopeRejected, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSSpeedApplied, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGS.speedDirty, __ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGSSpeedDeferred, __ATOMIC_RELAXED)];
    details = [details stringByAppendingFormat:
        @"\nRead-only roster: active=%u | list=%u | failures=%u | names tracked=%lu"
         " | UserId available=%u | rename notices=%u",
        __atomic_load_n(&gOGSRosterReadOK, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSRosterLastCount, __ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGSRosterReadFail, __ATOMIC_RELAXED),
        (unsigned long)self.sessionNameHistory.count,
        __atomic_load_n(&gOGSNameStableIdsAvailable,__ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGSNameNotifications,__ATOMIC_RELAXED)];
    details = [details stringByAppendingFormat:
        @"\nRead-only presence: %@ | polls: %u | read failures: %u | local actor: %d",
        __atomic_load_n(&gOGSPresenceReadOnly, __ATOMIC_ACQUIRE) == 1 ? @"IN" :
          (__atomic_load_n(&gOGSPresenceReadOnly, __ATOMIC_ACQUIRE) == 2 ? @"OUT" : @"UNKNOWN"),
        __atomic_load_n(&gOGSPresenceProbeCalls, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSPresenceReadFailures, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSPresenceActorID, __ATOMIC_ACQUIRE)];
    int32_t observedMaster = __atomic_load_n(&gOGSLocalMasterActorID, __ATOMIC_ACQUIRE);
    int32_t myActor = __atomic_load_n(&gOGSPresenceActorID, __ATOMIC_ACQUIRE);
    int32_t presence = __atomic_load_n(&gOGSPresenceReadOnly, __ATOMIC_ACQUIRE);
    NSString *matchText = presence == 1 && observedMaster > 0 && myActor > 0 ?
        (observedMaster == myActor ? @"YOU (local)" : @"OTHER (local)") : @"UNKNOWN";
    details = [details stringByAppendingFormat:
        @"\nPhoton local master actor: %d | local actor: %d | match: %@\nMaster reads: %u | failures: %u | changes: %u",
        observedMaster, myActor, matchText,
        __atomic_load_n(&gOGSLocalMasterSamples, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSLocalMasterReadFailures, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSLocalMasterChanges, __ATOMIC_RELAXED)];
    details = [details stringByAppendingFormat:
        @"\nLast local master transition: %d -> %d | changes: %u"
         "\nNetwork code samples: 203=%u, 208=%u, 253=%u, 254=%u, 255=%u | last=%u | unreadable=%u",
        __atomic_load_n(&gOGSLastMasterFromActor, __ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGSLastMasterToActor, __ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGSLocalMasterChanges, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSEventCodes[203], __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSEventCodes[208], __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSEventCodes[253], __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSEventCodes[254], __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSEventCodes[255], __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSLastEventCode, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSEventCodeReadFailures, __ATOMIC_RELAXED)];
    details = [details stringByAppendingFormat:
        @"\nEvent callback master observations: %u | incomplete: %u"
         "\nMaster changed during callback: %u | code: %u | %d -> %d"
         "\nCallback correlation is not proof of server-side authorization.",
        __atomic_load_n(&gOGSInlineMasterObservations, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSInlineMasterReadFailures, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSInlineMasterTransitions, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSInlineMasterChangeCode, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSInlineMasterFrom, __ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGSInlineMasterTo, __ATOMIC_ACQUIRE)];
    details = [details stringByAppendingFormat:
        @"\nManual host restore: queued=%u | attempts=%u | API accepted=%u | failed=%u | skipped=%u"
         "\nAPI returned true indicates local submission, NOT server confirmation.",
        __atomic_load_n(&gOGSManualRecoveryPending, __ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGSManualRecoveryAttempts, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSManualRecoveryAccepted, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSManualRecoveryFailed, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSManualRecoverySkipped, __ATOMIC_RELAXED)];
    details = [details stringByAppendingFormat:
        @"\nOGS27 Fast host wake: callback signals=%llu | fast Update probes=%llu | manual wake taps=%llu | pending=%u"
         "\nFast wake is ONE local ownership check on next Photon frame. It never bypasses request quotas.",
        (unsigned long long)__atomic_load_n(&gOGSHostSwitchWakeSignals, __ATOMIC_RELAXED),
        (unsigned long long)__atomic_load_n(&gOGSHostSwitchFastProbes, __ATOMIC_RELAXED),
        (unsigned long long)__atomic_load_n(&gOGSHostSwitchManualFastProbes, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSHostSwitchWakePending, __ATOMIC_ACQUIRE)];
    details = [details stringByAppendingFormat:
        @"\nRecovery probes: Photon Update=%u | OnEvent=%u"
         "\nRoutine fallback is at most ~8 times/s; event/manual fast wakes may be sooner."
         "\nServer-confirmed MasterClient: not measurable by these local-only counters.",
        __atomic_load_n(&gOGSRecoveryUpdateProbes, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSRecoveryEventProbes, __ATOMIC_RELAXED)];
    details = [details stringByAppendingFormat:
        @"\nObserved local host loss: event208=%u | event253=%u | update=%u"
         "\n208 is confirmed from fps ARM64 RaiseEvent; still not server proof.",
        __atomic_load_n(&gOGSHostLossEvent208, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSHostLossEvent253, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSHostLossUpdate, __ATOMIC_RELAXED)];
    OGSHostTimelineEntry trace[12] = {};
    uint32_t traceCount = 0;
    os_unfair_lock_lock(&gStateLock);
    traceCount = (uint32_t)fmin((double)gOGSHostTimelineWrites, 12.);
    for (uint32_t i = 0; i < traceCount; ++i)
        trace[i] = gOGSHostTimeline[(gOGSHostTimelineWrites - 1u - i) %
                                    OGS_MASTER_TIMELINE_CAPACITY];
    os_unfair_lock_unlock(&gStateLock);
    details = [details stringByAppendingString:@"\nRecent local master transitions (newest first):"];
    for (uint32_t i = 0; i < traceCount; ++i) {
        const OGSHostTimelineEntry *e = &trace[i];
        details = [details stringByAppendingFormat:
            @"\n- %.0fms ago | %d -> %d | %@%u | yours~%.1fms",
            fmax(0., (CFAbsoluteTimeGetCurrent() - e->observedAt) * 1000.),
            e->fromActor, e->toActor, e->viaUpdate ? @"Update" : @"Event",
            e->eventCode, e->locallyHeldMs];
    }
    details = [details stringByAppendingFormat:
        @"\nManual deferred=%u | expired=%u | room+actor bound | TTL=12s"
         "\nImmediate local read after API: mine=%u | other=%u | read fail=%u"
         "\nThese immediate samples are local, NOT server acknowledgments.",
        __atomic_load_n(&gOGSManualRecoveryDeferred, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSManualRecoveryExpired, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSImmediateLocalMaster, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSImmediateOtherMaster, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSImmediateMasterReadFail, __ATOMIC_RELAXED)];
    details = [details stringByAppendingFormat:
        @"\nAuto recovery: %@ | attempts=%u | API accepted=%u | failed=%u"
         "\nCooldown skips=%u | guard skips=%u | disarms=%u",
        __atomic_load_n(&gOGSAutoEnabled, __ATOMIC_ACQUIRE) ? @"ARMED" : @"OFF",
        __atomic_load_n(&gOGSAutoAttempts, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSAutoAccepted, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSAutoFailed, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSAutoCooldown, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSAutoGuarded, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSAutoDisarmed, __ATOMIC_RELAXED)];
    uint32_t budgetUsed = 0;
    double rateWindowLeft = 0.0;
    os_unfair_lock_lock(&gStateLock);
    budgetUsed = gOGSAutoWindowAttempts;
    if (gOGSAutoWindowStartedAt > 0.)
        rateWindowLeft = fmax(0.0, kOGSAutoWindowSeconds -
                             (CFAbsoluteTimeGetCurrent() - gOGSAutoWindowStartedAt));
    os_unfair_lock_unlock(&gStateLock);
    double availableTokens = 0.;
    os_unfair_lock_lock(&gStateLock);
    availableTokens = gOGSRecoveryTokens;
    os_unfair_lock_unlock(&gStateLock);
    details = [details stringByAppendingFormat:
        @"\nRecovery tokens=%.2f/3 | shared manual+auto | min interval=650ms",
        availableTokens];
    details = [details stringByAppendingFormat:
        @"\nAuto pending loss=%u | deferred queued=%u | deferred executed=%u | cancelled=%u"
         "\nRolling rate limit=%u/%u in 60s | window resets in %.1fs"
         "\nRate-limited windows=%u | retries while still not host=%u"
         "\nStay ARMED when limited; requests continue on the next Photon Update/Event after cooldown/window reset.",
        __atomic_load_n(&gOGSAutoPendingLoss, __ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGSAutoDeferredQueued, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSAutoDeferredExecuted, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSAutoDeferredCancelled, __ATOMIC_RELAXED),
        budgetUsed, kOGSAutoWindowAttemptLimit, rateWindowLeft,
        __atomic_load_n(&gOGSAutoRateLimitedWindows, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSAutoRetriesWhileLost, __ATOMIC_RELAXED)];
    details = [details stringByAppendingFormat:
        @"\nRejoin approvals=%u | local actor may differ from first entrant"
         "\nA rejoin request must be explicitly approved; it does not prove server ownership.",
        __atomic_load_n(&gOGSAutoRejoinApprovals, __ATOMIC_RELAXED)];
    details = [details stringByAppendingFormat:
        @"\nKick event 203: locally filtered=%u | within 5s of host request=%u | last proximity=%ums"
         "\nBan processing: evaluations=%u | matched=%u | local kick API accepted=%u"
         "\nBan enforcement engine tick: %@. Local filters cannot provide server-wide account bans.",
        __atomic_load_n(&gOGSFilteredEvent203, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSEvent203NearRecovery, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSLastEvent203ProximityMs, __ATOMIC_ACQUIRE),
        __atomic_load_n(&gOGSBanEvaluations, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSBanMatches, __ATOMIC_RELAXED),
        __atomic_load_n(&gOGSBanKickLocalAccepted, __ATOMIC_RELAXED),
        age >= 0.0 && age <= 0.5 ? @"ACTIVE" : @"INACTIVE"];
    char eventTrailCopy[sizeof(gOGSLastTransitionEventTrail)] = {0};
    os_unfair_lock_lock(&gStateLock);
    memcpy(eventTrailCopy, gOGSLastTransitionEventTrail, sizeof(eventTrailCopy));
    os_unfair_lock_unlock(&gStateLock);
    details = [details stringByAppendingFormat:
        @"\nNetwork event 201 count: %u"
         "\nEvents before observed master transfer (newest first): %s"
         "\nTiming indicates proximity only, not causation.",
        __atomic_load_n(&gOGSEventCodes[201], __ATOMIC_RELAXED),
        eventTrailCopy[0] ? eventTrailCopy : "none within 5s"];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"تشخيص تحديث OGS"
                             message:details preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"نسخ" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        (void)action;
        [UIPasteboard generalPasteboard].string = details;
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"إغلاق" style:UIAlertActionStyleCancel handler:nil]];
    UIViewController *root = [self gameMainWindow].rootViewController;
    if (root && !root.presentedViewController)
        [root presentViewController:alert animated:YES completion:nil];
}

- (void)toggleMenu {
    if (self.instantClockPanel && !self.instantClockPanel.hidden) self.instantClockPanel.hidden = YES;
    self.menuPanel.hidden = !self.menuPanel.hidden;
    if (!self.menuPanel.hidden) {
        // The first tap should always reveal the player picker and team row.
        [self.menuPanel setContentOffset:CGPointZero animated:NO];
        OGSInstallHooks();
        [self refreshUI];
    }
}

- (void)handlePan:(UIPanGestureRecognizer *)g {
    CGPoint t = [g translationInView:self.containerView];
    g.view.center = CGPointMake(g.view.center.x + t.x, g.view.center.y + t.y);
    [g setTranslation:CGPointZero inView:self.containerView];
}

- (void)nextPlayer:(UIButton *)sender {
    OGSRoomSnapshot snapshot = OGSCurrentSnapshot();
    if (!snapshot.count) return;
    uint32_t current = __atomic_load_n(&gOGS.selectedPeer, __ATOMIC_ACQUIRE);
    __atomic_store_n(&gOGS.selectedPeer, (current + 1) % snapshot.count, __ATOMIC_RELEASE);
    [self refreshUI];
}

- (void)prevPlayer:(UIButton *)sender {
    OGSRoomSnapshot snapshot = OGSCurrentSnapshot();
    if (!snapshot.count) return;
    uint32_t current = __atomic_load_n(&gOGS.selectedPeer, __ATOMIC_ACQUIRE);
    __atomic_store_n(&gOGS.selectedPeer, (current + snapshot.count - 1) % snapshot.count, __ATOMIC_RELEASE);
    [self refreshUI];
}

// OGS58: single explicit change in IsOpen only. Visibility remains as-is.
// Unlike legacy "خاص ومغلق", this never queues IsVisible or activates
// repeat-guard traffic. Friends must join before closing new entries.
- (void)queueRoomEntryOnly:(BOOL)wantOpen {
    uintptr_t room = 0;
    int32_t actor = 0, master = 0;
    bool isOpen = true, isVisible = true;
    if (!OGSReadAutoRoom(&room, &actor, &master) ||
        actor <= 0 || actor != master ||
        !OGSReadRoomPrivacy(room, &isOpen, &isVisible)) {
        [self showQuickNotice:@"تعديل دخول الروم يحتاج الهوست وغرفة مستقرة"];
        return;
    }
    if (isOpen == (bool)wantOpen) {
        [self showQuickNotice:wantOpen ? @"الروم مفتوح للدخول بالفعل" :
                                               @"الدخول مغلق بالفعل"];
        return;
    }
    os_unfair_lock_lock(&gStateLock);
    // Turn off legacy hidden-room retry loop, if previously armed.
    __atomic_store_n(&gOGSClosedGuardEnabled, 0u, __ATOMIC_RELEASE);
    bool busy = __atomic_load_n(&gOGSPrivacyPending, __ATOMIC_ACQUIRE) != 0u;
    if (!busy) {
        gOGSPrivacyRequestedRoom = room;
        gOGSPrivacyRequestedActor = actor;
        __atomic_store_n(&gOGSPrivacyPending, wantOpen ? 5u : 4u,
                         __ATOMIC_RELEASE);
    }
    os_unfair_lock_unlock(&gStateLock);
    [self showQuickNotice:busy ? @"انتظر اكتمال طلب الدخول السابق" :
        (wantOpen ? @"أُرسل طلب فتح الدخول دون تعديل الظهور" :
                    @"أُرسل طلب إغلاق الدخول دون إخفاء الروم")];
}
- (void)toggleRoomEntryQuick:(UIButton *)sender {
    (void)sender;
    uintptr_t room = 0;
    int32_t actor = 0, master = 0;
    bool open = false, visible = false;
    if (!OGSReadAutoRoom(&room, &actor, &master) || actor != master ||
        !OGSReadRoomPrivacy(room, &open, &visible)) {
        self.statusLabel.text = @"تعديل الدخول يحتاج هوست الغرفة"; return;
    }
    // One explicit host-authorized transition: visible/open -> hidden/open
    // -> hidden/closed -> visible/open. Never arm recurring enforcement.
    uint32_t nextMode = visible ? 1u : (open ? 2u : 3u);
    os_unfair_lock_lock(&gStateLock);
    bool busy = __atomic_load_n(&gOGSPrivacyPending, __ATOMIC_ACQUIRE) != 0u;
    if (!busy) {
        __atomic_store_n(&gOGSClosedGuardEnabled, 0u, __ATOMIC_RELEASE);
        gOGSPrivacyRequestedRoom = room;
        gOGSPrivacyRequestedActor = actor;
        __atomic_store_n(&gOGSPrivacyPending, nextMode, __ATOMIC_RELEASE);
    }
    os_unfair_lock_unlock(&gStateLock);
    [self showQuickNotice:busy ? @"انتظر اكتمال طلب الخصوصية السابق" :
        @"تم تجهيز طلب خصوصية الروم؛ بانتظار التحديث"];
}
- (void)closeRoomEntryOnly:(UIButton *)sender {
    (void)sender;
    [self queueRoomEntryOnly:NO];
}
- (void)openRoomEntryOnly:(UIButton *)sender {
    (void)sender;
    [self queueRoomEntryOnly:YES];
}

// UI only queues an intent. The managed Room setters execute on OnEvent.
- (void)requestPrivacyMode:(uint32_t)mode forced:(BOOL)forced {
    uintptr_t room = 0;
    int32_t actor = 0, master = 0;
    bool open = true, visible = true;
    if (!OGSReadAutoRoom(&room, &actor, &master) ||
        !OGSReadRoomPrivacy(room, &open, &visible)) {
        self.statusLabel.text = @"لا يمكن قراءة حالة الروم؛ ادخل رومًا مستقرًا";
        return;
    }
    if (actor != master) {
        self.statusLabel.text = @"تغيير خصوصية الروم متاح عندما تكون الهوست فقط";
        return;
    }
    bool alreadyActive = (mode == 1 && !visible && open) ||
                         (mode == 2 && !visible && !open);
    uint32_t targetMode = (!forced && alreadyActive) ? 3u : mode;
    os_unfair_lock_lock(&gStateLock);
    gOGSPrivacyRequestedRoom = room;
    gOGSPrivacyRequestedActor = actor;
    __atomic_store_n(&gOGSPrivacyPending, targetMode, __ATOMIC_RELEASE);
    os_unfair_lock_unlock(&gStateLock);
    self.statusLabel.text = targetMode == 3 ? @"طلب إظهار الروم وفتحه في انتظار تحديث اللعبة" :
        targetMode == 1 ? @"طلب إخفاء الروم مع السماح بالدخول باسمه" :
                          @"طلب إخفاء الروم وإغلاق الانضمام";
}
- (void)requestPrivacyMode:(uint32_t)mode {
    [self requestPrivacyMode:mode forced:NO];
}
- (void)togglePrivacyHidden:(UIButton *)sender {
    (void)sender;
    // Explicitly choosing hidden-but-open disables closed-room enforcement.
    os_unfair_lock_lock(&gStateLock);
    __atomic_store_n(&gOGSClosedGuardEnabled, 0u, __ATOMIC_RELEASE);
    os_unfair_lock_unlock(&gStateLock);
    [self requestPrivacyMode:1u];
}
- (void)togglePrivacyClosed:(UIButton *)sender {
    (void)sender;
    uintptr_t room = 0;
    int32_t actor = 0, master = 0;
    bool open = true, visible = true;
    bool valid = OGSReadAutoRoom(&room, &actor, &master) &&
                 OGSReadRoomPrivacy(room, &open, &visible);
    os_unfair_lock_lock(&gStateLock);
    bool sameArmed = __atomic_load_n(&gOGSClosedGuardEnabled, __ATOMIC_ACQUIRE) &&
                     (!valid ||
                      (gOGSClosedGuardRoom == room && gOGSClosedGuardActor == actor));
    if (sameArmed)
        __atomic_store_n(&gOGSClosedGuardEnabled, 0u, __ATOMIC_RELEASE);
    os_unfair_lock_unlock(&gStateLock);
    if (sameArmed) {
        // Never reopen another room or after losing local MasterClient.
        if (valid && actor == master)
            [self requestPrivacyMode:3u forced:YES];
        else
            self.statusLabel.text = @"توقفت الحراسة؛ لم يتم فتح الروم بسبب غياب صلاحية الهوست";
        return;
    }
    if (!valid || actor != master) {
        self.statusLabel.text = @"الحراسة تحتاج غرفة ثابتة وأن تكون أنت الهوست محليًا";
        return;
    }
    os_unfair_lock_lock(&gStateLock);
    gOGSClosedGuardRoom = room;
    gOGSClosedGuardActor = actor;
    gOGSClosedGuardLastScan = 0.;
    gOGSClosedGuardLastRequest = 0.;
    gOGSClosedGuardWindowStart = 0.;
    gOGSClosedGuardWindowRequests = 0;
    __atomic_store_n(&gOGSClosedGuardEnabled, 1u, __ATOMIC_RELEASE);
    os_unfair_lock_unlock(&gStateLock);
    [self requestPrivacyMode:2u forced:YES];
    self.statusLabel.text = @"حراسة الدخول مفعلة لهذه الغرفة؛ لا تمنع الموجودين من تبديل الهوست";
}

- (void)claimHostNow:(UIButton *)sender {
    (void)sender;
    int32_t presence = __atomic_load_n(&gOGSPresenceReadOnly, __ATOMIC_ACQUIRE);
    int32_t localActor = __atomic_load_n(&gOGSPresenceActorID, __ATOMIC_ACQUIRE);
    int32_t masterActor = __atomic_load_n(&gOGSLocalMasterActorID, __ATOMIC_ACQUIRE);
    if (presence != 1 || localActor <= 0 || masterActor <= 0) {
        self.statusLabel.text = @"حالة الغرفة أو الهوست غير مؤكدة؛ افتح التشخيص أولًا";
        return;
    }
    if (localActor == masterActor) {
        self.statusLabel.text = @"أنت الهوست بالفعل بحسب بيانات Photon المحلية";
        return;
    }
    static double lastManualClick = 0.0; // UIKit thread only
    double now = CFAbsoluteTimeGetCurrent();
    if (now - lastManualClick < kOGSAutoCooldownSeconds) {
        self.statusLabel.text = @"انتظر قليلًا قبل الطلب التالي؛ السحب اليدوي والتلقائي يشتركان في الحماية";
        return;
    }
    uintptr_t requestedRoom = 0;
    int32_t verifiedActor = 0, verifiedMaster = 0;
    if (!OGSReadAutoRoom(&requestedRoom, &verifiedActor, &verifiedMaster) ||
        verifiedActor != localActor || verifiedMaster == verifiedActor) {
        self.statusLabel.text = @"تغيرت حالة الغرفة أثناء الضغط؛ أعد المحاولة";
        return;
    }
    lastManualClick = now;
    os_unfair_lock_lock(&gStateLock);
    gOGSManualRecoveryRoom = requestedRoom;
    gOGSManualRecoveryActor = verifiedActor;
    gOGSManualRecoveryQueuedAt = now;
    gOGSManualRecoveryDeferredCounted = false;
    __atomic_store_n(&gOGSManualRecoveryPending, 1u, __ATOMIC_RELEASE);
    // Wake the next Photon frame immediately instead of awaiting up to 120ms.
    __atomic_store_n(&gOGSHostSwitchWakePending, 1u, __ATOMIC_RELEASE);
    __atomic_fetch_add(&gOGSHostSwitchManualFastProbes, 1ULL,
                       __ATOMIC_RELAXED);
    os_unfair_lock_unlock(&gStateLock);
    self.statusLabel.text = @"طلب استعادة جاهز لأول إطار Photon؛ نجاحه يعتمد على الخادم وحدود المحاولات";
}

- (void)toggleAutoHost:(UIButton *)s {
    // Disable the legacy path (Unity update hooks never fire in this build).
    __atomic_store_n(&gOGS.autoHostOn, 0, __ATOMIC_RELEASE);
    __atomic_store_n(&gOGSHostMonitorOn, 0, __ATOMIC_RELEASE);
    if (__atomic_load_n(&gOGSAutoEnabled, __ATOMIC_ACQUIRE)) {
        OGSDisarmAutoRoom();
        [s setTitle:@"استعادة تلقائية: إيقاف" forState:UIControlStateNormal];
        s.backgroundColor = [UIColor colorWithRed:0.185 green:0.205 blue:0.24 alpha:1.0];
        self.statusLabel.text = @"تم إيقاف الاستعادة التلقائية";
        return;
    }
    uintptr_t room = 0;
    int32_t localActor = 0, master = 0;
    if (!OGSReadAutoRoom(&room, &localActor, &master)) {
        self.statusLabel.text = @"ادخل رومًا مستقرًا أولًا؛ لا توجد بيانات موثوقة لتفعيل الاستعادة";
        return;
    }
    // No actor==1 requirement: a returning creator may be actor 3, 4, ...
    // If MasterClient is someone else, get an explicit affirmative choice
    // before allowing the first recovery request. This prevents accidentally
    // arming auto-claim while browsing unrelated rooms.
    if (master != localActor) {
        int32_t proposedActor = localActor;
        uintptr_t proposedRoom = room;
        UIAlertController *confirm = [UIAlertController
            alertControllerWithTitle:@"استعادة هوست رومك بعد العودة"
            message:@"رقمك تغير أو الهوست مع لاعب آخر. لا يمكن للعميل إثبات أنك منشئ هذه الغرفة بعد إعادة الدخول. استخدم هذا الخيار فقط في رومك الذي أنشأته. هل تريد تفعيل محاولة استعادة للروم الحالي؟"
            preferredStyle:UIAlertControllerStyleAlert];
        [confirm addAction:[UIAlertAction actionWithTitle:@"إلغاء"
            style:UIAlertActionStyleCancel handler:nil]];
        [confirm addAction:[UIAlertAction actionWithTitle:@"نعم، هذا رومي"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
                (void)action;
                uintptr_t verifiedRoom = 0;
                int32_t verifiedLocal = 0, verifiedMaster = 0;
                if (!OGSReadAutoRoom(&verifiedRoom, &verifiedLocal, &verifiedMaster) ||
                    verifiedRoom != proposedRoom || verifiedLocal != proposedActor) {
                    self.statusLabel.text = @"تغيرت الغرفة أو هويتك أثناء التأكيد؛ أعد التفعيل";
                    return;
                }
                OGSArmAutoRoomBounded(verifiedRoom, verifiedLocal, verifiedMaster);
                __atomic_fetch_add(&gOGSAutoRejoinApprovals, 1u, __ATOMIC_RELAXED);
                [s setTitle:@"استعادة تلقائية: مفعلة 👑" forState:UIControlStateNormal];
                s.backgroundColor = [UIColor colorWithRed:0.23 green:0.35 blue:0.33 alpha:1.0];
                self.statusLabel.text = verifiedLocal == verifiedMaster ?
                    @"أنت الهوست محليًا؛ مراقبة الفقدان مفعلة" :
                    @"الاستعادة التفاعلية مفعلة؛ 3 طلبات سريعة كحد أقصى، و6 بكل دقيقة";
            }]];
        UIViewController *root = [self gameMainWindow].rootViewController;
        if (root && !root.presentedViewController) {
            [root presentViewController:confirm animated:YES completion:nil];
        } else {
            self.statusLabel.text = @"أغلق أي نافذة أخرى وحاول تفعيل الاستعادة من جديد";
        }
        return;
    }
    // Re-arming the same room does not reset cooldown or its 60s quota.
    OGSArmAutoRoomBounded(room, localActor, master);
    [s setTitle:@"استعادة تلقائية: مفعلة 👑" forState:UIControlStateNormal];
    s.backgroundColor = [UIColor colorWithRed:0.23 green:0.35 blue:0.33 alpha:1.0];
    self.statusLabel.text = master != localActor ?
        @"الاستعادة التفاعلية تنتظر حدث Photon؛ 3 طلبات سريعة، و6 بكل دقيقة" :
        @"الاستعادة التفاعلية مستمرة؛ تشترك اليدوية والتلقائية في الحد";
}

- (BOOL)queueSelfNickname:(NSString *)entry room:(uintptr_t)room actor:(int32_t)actor {
    return [self queueSelfNickname:entry room:room actor:actor action:OGSNameManual];
}

- (BOOL)queueSelfNickname:(NSString *)entry room:(uintptr_t)room actor:(int32_t)actor action:(OGSNameAction)action {
    // Count user-perceived characters (grapheme clusters) so Arabic
    // diacritics and joined emoji do not consume multiple character slots.
    __block NSUInteger characterCount = 0;
    [entry enumerateSubstringsInRange:NSMakeRange(0, entry.length)
                              options:NSStringEnumerationByComposedCharacterSequences
                           usingBlock:^(__unused NSString *part,
                                        __unused NSRange partRange,
                                        __unused NSRange enclosingRange,
                                        BOOL *stop) {
        ++characterCount;
        if (characterCount > 100) *stop = YES;
    }];
    if (characterCount < 1 || characterCount > 100 ||
        OGSHasForbiddenNicknameControls(entry)) {
        self.statusLabel.text = @"الاسم من 1 إلى 100 حرف؛ يدعم الزخرفة واتجاه العربية، ويرفض رموز التحكم الخطرة";
        return NO;
    }
    uintptr_t currentRoom = 0;
    int32_t currentActor = 0, currentMaster = 0;
    if (!OGSReadAutoRoom(&currentRoom, &currentActor, &currentMaster) ||
        currentRoom != room || currentActor != actor) {
        self.statusLabel.text = @"تغيرت الغرفة أو هويتك؛ افتح الخيار من جديد";
        return NO;
    }
    double now = CFAbsoluteTimeGetCurrent();
    bool busy = false, limited = false;
    os_unfair_lock_lock(&gStateLock);
    busy = gOGSSelfNicknamePending != nil;
    limited = gOGSSelfNicknameLastQueuedAt > 0. &&
              now - gOGSSelfNicknameLastQueuedAt < 1.0;
    if (!busy && !limited) {
        gOGSSelfNicknamePending = [entry copy];
        gOGSSelfNicknameRoom = room;
        gOGSSelfNicknameActor = actor;
        gOGSSelfNicknameLastQueuedAt = now;
        gOGSNamePendingAction = action;
    }
    os_unfair_lock_unlock(&gStateLock);
    if (busy || limited) {
        self.statusLabel.text = busy ? @"انتظر تنفيذ طلب الاسم السابق" :
                                       @"انتظر ثانية واحدة بين تغييرات الاسم";
        return NO;
    }
    __atomic_fetch_add(&gOGSSelfNicknameQueuedCount, 1u, __ATOMIC_RELAXED);
    self.statusLabel.text = @"الاسم في انتظار إطار Photon؛ راجع التشخيص للتأكيد المحلي";
    return YES;
}

- (void)pairSelectedDisplayName:(UIButton *)sender {
    (void)sender;
    uintptr_t room = 0;
    int32_t actor = 0, master = 0;
    OGSRoomSnapshot snapshot = OGSCurrentSnapshot();
    uint32_t index = __atomic_load_n(&gOGS.selectedPeer, __ATOMIC_ACQUIRE);
    if (!OGSReadAutoRoom(&room, &actor, &master) || actor <= 0 ||
        !snapshot.inRoom || snapshot.roomAddress != room || index >= snapshot.count ||
        self.selectionRoom51 != room || snapshot.peers[index].actorID != self.selectionActor51 ||
        snapshot.peers[index].actorID == actor) {
        [self showQuickNotice:@"اختر لاعبًا متاحًا في الروم الحالي"];
        return;
    }
    NSString *visible = [NSString stringWithUTF8String:snapshot.peers[index].name];
    if (!visible.length) {
        [self showQuickNotice:@"الاسم المحدد غير متاح"];
        return;
    }
    // Match the visible display name without modifying account identity.
    NSString *paired = visible;
    BOOL queued = [self queueSelfNickname:paired room:room actor:actor action:OGSNamePair];
    if (!queued) [self showQuickNotice:self.statusLabel.text];
}

- (void)restorePairedDisplayName:(UIButton *)sender {
    (void)sender;
    uintptr_t room = 0;
    int32_t actor = 0, master = 0;
    if (!OGSReadAutoRoom(&room, &actor, &master) || actor <= 0) {
        [self showQuickNotice:@"استعادة الاسم تحتاج الروم الحالي"];
        return;
    }
    NSString *previous = nil;
    os_unfair_lock_lock(&gStateLock);
    if (gOGSNameBeforePairRoom == room && gOGSNameBeforePairActor == actor)
        previous = gOGSNameBeforePair;
    os_unfair_lock_unlock(&gStateLock);
    if (!previous.length) {
        [self showQuickNotice:@"لا يوجد اسم محفوظ من المطابقة في هذا الروم"];
        return;
    }
    BOOL queued = [self queueSelfNickname:previous room:room actor:actor action:OGSNameRestore];
    if (!queued) [self showQuickNotice:self.statusLabel.text];
}

- (void)applySelfNicknamePreset:(UIButton *)button {
    NSArray<NSString *> *presets = @[@"²̶²̶ᴀᴅ̶ɴ̶ᴍᴏһᴀ", @"ً", @"؟"];
    if (button.tag < 0 || button.tag >= (NSInteger)presets.count) return;
    uintptr_t room = 0;
    int32_t actor = 0, master = 0;
    if (!OGSReadAutoRoom(&room, &actor, &master) || actor <= 0) {
        [self showQuickNotice:@"تغيير الاسم يحتاج دخول روم فعلي أولًا"];
        return;
    }
    BOOL queued = [self queueSelfNickname:presets[button.tag] room:room actor:actor];
    if (!queued) [self showQuickNotice:self.statusLabel.text];
}

- (void)promptSelfNickname:(UIButton *)button {
    (void)button;
    uintptr_t room = 0;
    int32_t actor = 0, master = 0;
    if (!OGSReadAutoRoom(&room, &actor, &master) || actor <= 0) {
        self.statusLabel.text = @"تغيير الاسم يحتاج دخول روم فعلي أولًا";
        return;
    }
    UIAlertController *dialog = [UIAlertController
        alertControllerWithTitle:@"تغيير اسمك داخل الروم"
        message:@"اسمك أنت فقط؛ ينتظر تنفيذ Photon ولا يغيّر أسماء الآخرين."
        preferredStyle:UIAlertControllerStyleAlert];
    [dialog addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"اسم جديد (1–100 حرف)";
        field.autocorrectionType = UITextAutocorrectionTypeNo;
    }];
    __weak UITextField *weakInput = dialog.textFields.firstObject;
    [dialog addAction:[UIAlertAction actionWithTitle:@"إلغاء"
        style:UIAlertActionStyleCancel handler:nil]];
    [dialog addAction:[UIAlertAction actionWithTitle:@"تطبيق"
        style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        NSString *entry = [weakInput.text ?: @""
            stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        [self queueSelfNickname:entry room:room actor:actor];
    }]];
    UIViewController *root = [self gameMainWindow].rootViewController;
    if (root && !root.presentedViewController)
        [root presentViewController:dialog animated:YES completion:nil];
    else self.statusLabel.text = @"أغلق النوافذ المفتوحة ثم أعد المحاولة";
}

- (void)promptRoomCapacity:(UIButton *)button {
    (void)button;
    uintptr_t room = 0;
    int32_t actor = 0, master = 0, playerCount = 0;
    uint8_t current = 0;
    if (!OGSReadAutoRoom(&room, &actor, &master) ||
        !OGSReadMemory(room + 0x20u, &current, sizeof(current)) ||
        __atomic_load_n(&gOGSRoomRosterObservedRoom, __ATOMIC_ACQUIRE) != room ||
        (playerCount = __atomic_load_n(&gOGSRoomRosterObservedCount,
                                        __ATOMIC_ACQUIRE)) < 1 ||
        current < 1 || current > 32 ||
        playerCount > current) {
        self.statusLabel.text = @"تعذر قراءة العدد الفعلي للاعبين؛ انتظر ثانية ثم أعد فتح السعة";
        return;
    }
    if (actor != master) {
        self.statusLabel.text = @"تغيير سعة الروم يتطلب أن تكون الهوست حاليًا";
        return;
    }
    UIAlertController *dialog = [UIAlertController
        alertControllerWithTitle:@"تحديد سعة الروم"
        message:[NSString stringWithFormat:
            @"السعة الحالية: %u | الموجودون: %d\nاختر رقمًا من 2 إلى 32، مثل 2 أو 4 أو 6 أو 8. لا يمكن النزول تحت عدد الموجودين.",
            (unsigned)current, playerCount]
        preferredStyle:UIAlertControllerStyleAlert];
    [dialog addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"عدد اللاعبين (2–32)";
        field.text = [NSString stringWithFormat:@"%u", (unsigned)current];
        field.keyboardType = UIKeyboardTypeNumberPad;
    }];
    __weak UITextField *weakInput = dialog.textFields.firstObject;
    [dialog addAction:[UIAlertAction actionWithTitle:@"إلغاء"
        style:UIAlertActionStyleCancel handler:nil]];
    [dialog addAction:[UIAlertAction actionWithTitle:@"تطبيق السعة"
        style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
            NSString *input = [weakInput.text ?: @""
                stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            if (input.length == 0 || input.length > 2 ||
                [input rangeOfCharacterFromSet:
                    [[NSCharacterSet decimalDigitCharacterSet] invertedSet]].location != NSNotFound) {
                self.statusLabel.text = @"اكتب رقمًا صحيحًا من 2 إلى 32";
                return;
            }
            NSInteger desired = input.integerValue;
            if (desired < 2 || desired > 32) {
                self.statusLabel.text = @"السعة المدعومة حاليًا من 2 إلى 32 فقط";
                return;
            }
            if (desired == current) {
                self.statusLabel.text = @"السعة بالفعل تساوي الرقم المدخل";
                return;
            }
            if (desired < playerCount) {
                self.statusLabel.text = @"لا يمكن أن تقل السعة عن عدد اللاعبين الموجودين";
                return;
            }
            const uint8_t target = (uint8_t)desired;
            uintptr_t liveRoom = 0;
            int32_t liveActor = 0, liveMaster = 0;
            if (!OGSReadAutoRoom(&liveRoom, &liveActor, &liveMaster) ||
                liveRoom != room || liveActor != actor || liveMaster != liveActor) {
                self.statusLabel.text = @"تغيرت الغرفة أو الهوست؛ ألغي الطلب";
                return;
            }
            bool busy = false, limited = false;
            double now = CFAbsoluteTimeGetCurrent();
            os_unfair_lock_lock(&gStateLock);
            busy = __atomic_load_n(&gOGSRoomCapacityPending, __ATOMIC_ACQUIRE);
            limited = gOGSRoomCapacityLastQueuedAt > 0. &&
                now - gOGSRoomCapacityLastQueuedAt < 10.0;
            if (!busy && !limited) {
                gOGSRoomCapacityBoundRoom = room;
                gOGSRoomCapacityBoundActor = actor;
                gOGSRoomCapacityTarget = target;
                gOGSRoomCapacityExpectedBefore = current;
                gOGSRoomCapacityLastQueuedAt = now;
                __atomic_store_n(&gOGSRoomCapacityPending, 1u, __ATOMIC_RELEASE);
            }
            os_unfair_lock_unlock(&gStateLock);
            if (busy || limited) {
                self.statusLabel.text = busy ? @"انتظر انتهاء طلب السعة السابق" :
                    @"انتظر 10 ثوانٍ قبل محاولة تعديل أخرى";
                return;
            }
            __atomic_fetch_add(&gOGSRoomCapacityQueued, 1u, __ATOMIC_RELAXED);
            self.statusLabel.text = @"طلب السعة ينتظر Photon؛ تغيّر الجهاز وحده لا يثبت قبول الخادم";
        }]];
    UIViewController *root = [self gameMainWindow].rootViewController;
    if (root && !root.presentedViewController)
        [root presentViewController:dialog animated:YES completion:nil];
    else self.statusLabel.text = @"أغلق النوافذ المفتوحة ثم أعد المحاولة";
}

- (void)refreshTraining51Marker {
    os_unfair_lock_lock(&ogs46::lock);ogs46::Training51 lab=ogs46::training51;os_unfair_lock_unlock(&ogs46::lock);
    CGRect bounds = self.containerView.bounds;
    BOOL markerOK = lab.armed && ogs51::visible(lab.point, ogs46::now()-lab.sampleAt);
    CGRect marker = CGRectMake(lab.point.x*bounds.size.width-38,
        (1-lab.point.y)*bounds.size.height-20, 76, 20);
    // Keep edge controls clear; the label never captures touches.
    CGRect safe = CGRectMake(76, 24, MAX(0, bounds.size.width-230), MAX(0, bounds.size.height-112));
    markerOK = markerOK && CGRectContainsRect(safe, marker) &&
        (self.flightPad.hidden || !CGRectIntersectsRect(marker, self.flightPad.frame)) &&
        (self.menuPanel.hidden || !CGRectIntersectsRect(marker, self.menuPanel.frame));
    self.training51Marker.hidden = !markerOK;
    if (markerOK) {self.training51Marker.frame=marker;
        self.training51Marker.text=[NSString stringWithFormat:@"◆ #%d",lab.target];}
}

- (void)toggleTraining51:(UIButton *)sender {
    (void)sender;
    OGSRoomSnapshot peers=OGSCurrentSnapshot();
    uint32_t ix=__atomic_load_n(&gOGS.selectedPeer,__ATOMIC_ACQUIRE);
    int target=peers.inRoom && ix<peers.count ? peers.peers[ix].actorID : 0;
    if(target!=self.selectionActor51 || peers.roomAddress!=self.selectionRoom51)target=0;
    ogs46::training51Toggle(target);
    os_unfair_lock_lock(&ogs46::lock);bool armed=ogs46::training51.armed;os_unfair_lock_unlock(&ogs46::lock);
    if(armed){[self.magicBulletButton setTitle:@"مدى السكين: إيقاف" forState:UIControlStateNormal];}
}

- (void)changeSelectedTeam:(UIButton *)sender {
    OGSRoomSnapshot peers = OGSCurrentSnapshot();
    uint32_t selected = __atomic_load_n(&gOGS.selectedPeer, __ATOMIC_ACQUIRE);
    if (!peers.inRoom || !peers.count || selected >= peers.count) {
        [self showQuickNotice:@"اختر لاعبًا من القائمة أولًا"];
        return;
    }
    int32_t targetActor = peers.peers[selected].actorID;
    if(targetActor!=self.selectionActor51 || peers.roomAddress!=self.selectionRoom51) {
        [self showQuickNotice:@"تغيرت قائمة اللاعبين؛ اختر الحساب مجددًا"];return;
    }
    NSInteger team = sender.tag;
    // One tap = one request; no modal confirmation, no UIKit handoff or pause.
    // Only the actor explicitly selected in the room roster is targeted.
    bool queued = ogs46::queueOriginalClientTeam(targetActor, (int)team);
    // Successful dispatches stay quiet during play. Rejection is a short
    // non-modal notice; complete correlated traces remain in diagnostics.
    if (!queued) [self showQuickNotice:ogs46::originalClientTeamStatus()];
}
- (void)toggleTeamReceiving:(UIButton *)sender {
    (void)sender; ogs46::toggleReceiving();
}
- (void)presentTeamConsentIfNeeded {
    UIViewController *root = [self gameMainWindow].rootViewController;
    if (!root || root.presentedViewController) return;
    ogs46::RemoteRequest r = ogs46::takeConsentPrompt();
    if (!r.nonce) return;
    NSString *team = r.team == 0 ? @"مشاهد" : r.team == 1 ? @"شرطة" : @"لصوص";
    NSString *message = [NSString stringWithFormat:@"طلب نقل حسابك إلى %@. وافق فقط إذا أرسلت هذا الطلب من جهازك الآخر. قد تُزال شخصيتك الحالية وتُعاد تهيئتها. ينتهي الطلب خلال 30 ثانية.", team];
    UIAlertController *dialog = [UIAlertController alertControllerWithTitle:@"نقل حسابك الثاني"
        message:message preferredStyle:UIAlertControllerStyleAlert];
    NSString *nonce = r.nonce;
    [dialog addAction:[UIAlertAction actionWithTitle:@"رفض" style:UIAlertActionStyleCancel handler:^(UIAlertAction *action) {
        (void)action; ogs46::decideConsent(nonce, false);
    }]];
    [dialog addAction:[UIAlertAction actionWithTitle:@"موافق، انقل حسابي" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        (void)action; ogs46::decideConsent(nonce, true);
    }]];
    [root presentViewController:dialog animated:YES completion:nil];
}
- (void)toggleSelfFlight:(UIButton *)sender {
    if (!ogs46::toggleFlight()) [self showQuickNotice:@"الطيران يتطلب لاعبًا حيًا بعد اكتمال الظهور"];
}
- (void)moveFlightPad:(UIPanGestureRecognizer *)gesture {
    UIView *parent = self.containerView;
    UIView *pad = self.flightPad;
    if (!parent || !pad) return;
    CGPoint movement = [gesture translationInView:parent];
    CGRect next = pad.frame;
    CGFloat maxX = MAX(0.0, CGRectGetWidth(parent.bounds) - CGRectGetWidth(next) - 4.0);
    CGFloat maxY = MAX(0.0, CGRectGetHeight(parent.bounds) - CGRectGetHeight(next) - 4.0);
    next.origin.x = MIN(maxX, MAX(0.0, next.origin.x + movement.x));
    next.origin.y = MIN(maxY, MAX(0.0, next.origin.y + movement.y));
    pad.frame = next;
    [gesture setTranslation:CGPointZero inView:parent];
    if (gesture.state == UIGestureRecognizerStateEnded) {
        NSUserDefaults *prefs = NSUserDefaults.standardUserDefaults;
        [prefs setDouble:maxX > 0.0 ? next.origin.x / maxX : 0.0 forKey:@"ogs53.flightPadX"];
        [prefs setDouble:maxY > 0.0 ? next.origin.y / maxY : 0.0 forKey:@"ogs53.flightPadY"];
    }
}
- (void)startFlightAxis:(UIButton *)sender {
    os_unfair_lock_lock(&ogs46::lock);
    if (ogs46::flightWanted) ogs46::axis = (int)sender.tag;
    os_unfair_lock_unlock(&ogs46::lock);
}
- (void)stopFlightAxis:(UIButton *)sender {
    os_unfair_lock_lock(&ogs46::lock); ogs46::axis = 0; os_unfair_lock_unlock(&ogs46::lock);
}

- (void)toggleGodMode:(UIButton *)s {
    int32_t current = __atomic_load_n(&gOGS.godModeOn, __ATOMIC_ACQUIRE);
    int32_t next = current ? 0 : 1;
    ogs46::Snapshot shieldState = ogs46::snapshot();
    if (next && (!OGSInstallDamageHookOnDemand(true) ||
                 !OGSInstallDamageHookOnDemand(false) ||
                 !OGSInstallKillBridgeOnDemand())) {
        // Fail closed without a full-screen UIKit alert interrupting gameplay.
        self.statusLabel.text = @"الدرع غير مفعل: جسور الضرر أو القتل غير متاحة في IPA";
        return;
    }
    if (next) {
        OGS44InstallExplosionDiagnostics();
        for (unsigned i = 0; i < 4; ++i) {
            if (__atomic_load_n(&gOGS44Status[i], __ATOMIC_ACQUIRE) != 1u) {
                self.statusLabel.text = @"يلزم IPA كامل يدعم جسور الانفجار";
                return;
            }
        }
    }
    if (next) {
        // UI arming is unconditional on room size or privacy; the native
        // damage callbacks still require verified SELF + alive + MasterClient.
        // If the room snapshot is transiently unavailable, roomUpdate binds
        // when a valid local host/character sample becomes available.
        bool bindNow = shieldState.valid && shieldState.master && shieldState.alive &&
                       shieldState.id.room && shieldState.id.player && shieldState.id.actor > 0;
        __atomic_store_n(&gOGS46ShieldRoom, bindNow ? shieldState.id.room : 0, __ATOMIC_RELEASE);
        __atomic_store_n(&gOGS46ShieldActor, bindNow ? shieldState.id.actor : 0, __ATOMIC_RELEASE);
        __atomic_store_n(&gOGS46ShieldPlayer, bindNow ? shieldState.id.player : 0, __ATOMIC_RELEASE);
    }
    __atomic_store_n(&gOGS.godModeOn, next, __ATOMIC_RELEASE);
    if (next) {
        __atomic_store_n(&gGodCallbacks, 0u, __ATOMIC_RELAXED);
        __atomic_store_n(&gGodLocalBypasses, 0u, __ATOMIC_RELAXED);
        __atomic_store_n(&gGodOtherPlayerPasses, 0u, __ATOMIC_RELAXED);
        __atomic_store_n(&gGodUnverifiedPasses, 0u, __ATOMIC_RELAXED);
        __atomic_store_n(&gGodApplyCallbacks, 0u, __ATOMIC_RELAXED);
        __atomic_store_n(&gGodApplyLocalBypasses, 0u, __ATOMIC_RELAXED);
        __atomic_store_n(&gGodApplyOtherPlayerPasses, 0u, __ATOMIC_RELAXED);
        __atomic_store_n(&gGodApplyUnknownPasses, 0u, __ATOMIC_RELAXED);
        __atomic_store_n(&gOGS40KillCallbacks, 0u, __ATOMIC_RELAXED);
        __atomic_store_n(&gOGS40LocalKillCallbacks, 0u, __ATOMIC_RELAXED);
        __atomic_store_n(&gOGS40OtherKillCallbacks, 0u, __ATOMIC_RELAXED);
        __atomic_store_n(&gOGS40UnknownKillCallbacks, 0u, __ATOMIC_RELAXED);
        __atomic_store_n(&gOGS42KillLocalOriginalForwarded, 0u, __ATOMIC_RELAXED);
        __atomic_store_n(&gOGS42KillPreDeadFlagZero, 0u, __ATOMIC_RELAXED);
        __atomic_store_n(&gOGS42KillPreDeadFlagOne, 0u, __ATOMIC_RELAXED);
        __atomic_store_n(&gOGS42KillPreDeadFlagUnknown, 0u, __ATOMIC_RELAXED);
        [s setTitle:@"درع الحماية: تجريبي ⚠️" forState:UIControlStateNormal];
        s.backgroundColor = [UIColor colorWithRed:0.23 green:0.35 blue:0.33 alpha:1.0];
        self.statusLabel.text = __atomic_load_n(&gOGS46ShieldRoom, __ATOMIC_ACQUIRE) ?
            @"درع الهوست مربوط بشخصيتك؛ تجريبي وغير مضمون ضد جميع المسارات" :
            @"الدرع مسلّح، وينتظر التحقق من هوست وشخصية حيّة؛ لا يمنع الضرر الآن";
    } else {
        [s setTitle:@"درع الحماية: متوقف 🛡️" forState:UIControlStateNormal];
        s.backgroundColor = [UIColor colorWithRed:0.185 green:0.205 blue:0.24 alpha:1.0];
    }
}

// OGS33: one tap always arms / another tap always disarms.
// No room, privacy, player-count, host or hook-cache prerequisites for the UI.
// Actual memory changes still validate grenade weapon, local owner, ammo,
// and mapped writable memory to avoid corrupting unrelated weapon objects.

- (void)cycleKnife29:(UIButton *)s {
    uint32_t old = __atomic_load_n(&gKnife29Mode, __ATOMIC_ACQUIRE);
    uint32_t next = old == 0u ? 1u : old == 1u ? 2u : 0u;
    if (next == 0u) {
        __atomic_store_n(&gKnife29Mode, 0u, __ATOMIC_RELEASE);
        [s setTitle:@"مدى السكين: إيقاف" forState:UIControlStateNormal];
        s.backgroundColor = [UIColor colorWithRed:0.185 green:0.205 blue:0.24 alpha:1.0];
        self.statusLabel.text = @"توقف اختبار مدى السكين";
        return;
    }
    uintptr_t room = 0;
    int32_t actor = 0, master = 0;
    bool open = true, visible = true;
    if (!OGSReadAutoRoom(&room, &actor, &master) || actor <= 0) {
        self.statusLabel.text = @"OGS30: الغرفة غير مرصودة؛ ادخل روم الاختبار أولًا";
        return;
    }
    bool privacyOK = OGSReadRoomPrivacy(room, &open, &visible);
    if (!privacyOK || open || visible) {
        self.statusLabel.text = [NSString stringWithFormat:
            @"OGS30: أغلق وأخفِ الروم من حساب الهوست (open=%@ visible=%@)",
            privacyOK ? (open ? @"1" : @"0") : @"غير معروف",
            privacyOK ? (visible ? @"1" : @"0") : @"غير معروف"];
        return;
    }
    uint32_t cache = __atomic_load_n(&gOGSMasterCacheStatus[8], __ATOMIC_ACQUIRE);
    if (cache != 1u && cache != 2u) {
        self.statusLabel.text = @"ShootBullet hook ليس جاهزًا؛ راجع التشخيص";
        return;
    }
    os_unfair_lock_lock(&gStateLock);
    gKnife29Room = room;
    gKnife29Actor = actor;
    os_unfair_lock_unlock(&gStateLock);
    __atomic_store_n(&gKnife29Mode, next, __ATOMIC_RELEASE);
    [s setTitle:next == 1u ? @"مدى السكين: ×10" : @"مدى السكين: ×30"
       forState:UIControlStateNormal];
    s.backgroundColor = [UIColor colorWithRed:0.23 green:0.35 blue:0.33 alpha:1.0];
    self.statusLabel.text = @"OGS30: الاختبار مفعّل في روم مغلق ومخفي؛ لا يلزم أن تكون الهوست";
}
- (void)toggleKnife28:(UIButton *)s {
    if(__atomic_load_n(&gKnife28On,__ATOMIC_ACQUIRE)) {
        __atomic_store_n(&gKnife28On,0u,__ATOMIC_RELEASE);
        [s setTitle:@"مختبر السكين: إيقاف" forState:UIControlStateNormal];
        s.backgroundColor=[UIColor colorWithRed:0.185 green:0.205 blue:0.24 alpha:1.0];
        self.statusLabel.text=@"انتهت تجربة مدى السكين";return;
    }
    uintptr_t room=0;int32_t me=0,master=0;bool open=true,visible=true;
    if(!OGSReadAutoRoom(&room,&me,&master) ||
       !OGSReadRoomPrivacy(room,&open,&visible) ||
       me<=0 || me!=master || open || visible) {
        self.statusLabel.text=@"أدخل الحساب الثاني ثم أغلق وأخفِ الروم وأنت الهوست";
        return;
    }
    uint32_t cache=__atomic_load_n(&gOGSMasterCacheStatus[8],__ATOMIC_ACQUIRE);
    if(cache!=1u && cache!=2u) {
        self.statusLabel.text=@"Hook السكين غير جاهز؛ راجع التشخيص";return;
    }
    os_unfair_lock_lock(&gStateLock);
    gKnife28Room=room;gKnife28Actor=me;
    os_unfair_lock_unlock(&gStateLock);
    __atomic_store_n(&gKnife28On,1u,__ATOMIC_RELEASE);
    [s setTitle:@"مختبر السكين: ×2" forState:UIControlStateNormal];
    s.backgroundColor=[UIColor colorWithRed:0.23 green:0.35 blue:0.33 alpha:1.0];
    self.statusLabel.text=@"اختبار ×2 لقيمة knifeRange في الروم الخاص؛ قد تؤثر على التشتت لا المسافة";
}
- (void)toggleMagicBullet:(UIButton *)s {
    int32_t current = __atomic_load_n(&gOGS.magicBulletOn, __ATOMIC_ACQUIRE);
    int32_t next = current ? 0 : 1;
    if (next && (!__atomic_load_n(&gOGS.inRoom, __ATOMIC_ACQUIRE) || !OGSInstallDamageHookOnDemand(false))) {
        self.statusLabel.text = @"نسخة IPA الحالية لا تحتوي جسر الضرر المجهز قبل التوقيع";
        UIAlertController *warning = [UIAlertController alertControllerWithTitle:@"حماية من الكراش"
            message:@"الميزات تتطلب تجهيز ملف fps 3.4.0 قبل توقيع التطبيق وإعادة حقن OGSMenu. النسخة الأصلية لا تحتوي جسر الضرر."
            preferredStyle:UIAlertControllerStyleAlert];
        [warning addAction:[UIAlertAction actionWithTitle:@"فهمت" style:UIAlertActionStyleDefault handler:nil]];
        UIViewController *root = [self gameMainWindow].rootViewController;
        if (root && !root.presentedViewController) [root presentViewController:warning animated:YES completion:nil];
        return;
    }
    __atomic_store_n(&gOGS.magicBulletOn, next, __ATOMIC_RELEASE);
    if (next) {
        __atomic_store_n(&gMagicCallbacks, 0u, __ATOMIC_RELAXED);
        __atomic_store_n(&gMagicArrayReads, 0u, __ATOMIC_RELAXED);
        __atomic_store_n(&gMagicMutations, 0u, __ATOMIC_RELAXED);
        __atomic_store_n(&gMagicLastOriginalDamage, 0, __ATOMIC_RELAXED);
        __atomic_store_n(&gMagicLastArrayCount, (uintptr_t)0, __ATOMIC_RELAXED);
        [s setTitle:@"طلقة سحرية: قيد الاختبار 🔫" forState:UIControlStateNormal];
        s.backgroundColor = [UIColor colorWithRed:0.35 green:0.23 blue:0.25 alpha:1.0];
        self.statusLabel.text = @"اختبر إصابة فعلية: مرور / مصفوفة / تعديل";
    } else {
        [s setTitle:@"طلقة سحرية: متوقف 🔫" forState:UIControlStateNormal];
        s.backgroundColor = [UIColor colorWithRed:0.185 green:0.205 blue:0.24 alpha:1.0];
    }
}

- (void)toggleAntiKickHardLock:(UIButton *)s {
    gOGS.antiKickHardLock = !gOGS.antiKickHardLock;
    if (gOGS.antiKickHardLock) {
        [s setTitle:@"قفل البقاء: صارم 🔒" forState:UIControlStateNormal];
        s.backgroundColor = [UIColor colorWithRed:0.23 green:0.35 blue:0.33 alpha:1.0];
        self.statusLabel.text = @"قفل البقاء الصارم مفعّل (أوقفه قبل الخروج)";
    } else {
        [s setTitle:@"قفل البقاء: تلقائي 🛡️" forState:UIControlStateNormal];
        s.backgroundColor = [UIColor colorWithRed:0.185 green:0.205 blue:0.24 alpha:1.0];
        self.statusLabel.text = @"الحماية التلقائية ضد الطرد الشبكي نشطة";
    }
}

// A local message composer only. No chat hooks, RPCs, or automatic sending.
- (void)openLocalMessageDraft:(UIButton *)sender {
    (void)sender;
    UIViewController *root = [self gameMainWindow].rootViewController;
    if (!root || root.presentedViewController) {
        self.statusLabel.text = @"أغلق النافذة الحالية لكتابة الرسالة";
        return;
    }
    UIAlertController *dialog = [UIAlertController
        alertControllerWithTitle:@"كتابة رسالة"
        message:@"اكتب رسالتك ثم انسخها والصقها في شات اللعبة. حدود الإرسال الرسمية تبقى كما هي."
        preferredStyle:UIAlertControllerStyleAlert];
    [dialog addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"اكتب الرسالة هنا";
        field.clearButtonMode = UITextFieldViewModeWhileEditing;
        field.textAlignment = NSTextAlignmentNatural;
    }];
    __weak UITextField *input = dialog.textFields.firstObject;
    [dialog addAction:[UIAlertAction actionWithTitle:@"إلغاء"
        style:UIAlertActionStyleCancel handler:nil]];
    [dialog addAction:[UIAlertAction actionWithTitle:@"نسخ"
        style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        NSString *message = input.text;
        if (!message.length) return;
        [UIPasteboard generalPasteboard].string = message;
        self.statusLabel.text = @"تم نسخ الرسالة؛ الصقها في شات اللعبة";
    }]];
    [root presentViewController:dialog animated:YES completion:nil];
}

- (void)cycleChatMode:(UIButton *)s {
    // The legacy chat hooks targeted two unrelated constructors.
    // Leave the feature unavailable until the exact iOS method indices are verified.
    __atomic_store_n(&gOGS.chatMode, 0, __ATOMIC_RELEASE);
    [s setTitle:@"الشات: معطل مؤقتًا" forState:UIControlStateNormal];
    self.statusLabel.text = @"Stage22: تم تعطيل Hooks الشات الخاطئة لحماية الاستقرار";
}

- (BOOL)triggerImmediateKick:(OGSPeerSnapshot)peer {
    int32_t local = __atomic_load_n(&gOGSPresenceActorID, __ATOMIC_ACQUIRE);
    int32_t master = __atomic_load_n(&gOGSLocalMasterActorID, __ATOMIC_ACQUIRE);
    if (gOGSRosterLastRoom == 0 ||
        __atomic_load_n(&gOGSPresenceReadOnly, __ATOMIC_ACQUIRE) != 1 ||
        local <= 0 || master <= 0 || local != master ||
        peer.actorID <= 0 || peer.actorID == local) {
        __atomic_fetch_add(&gOGSManualKickPreflightDenied, 1u, __ATOMIC_RELAXED);
        self.statusLabel.text = local > 0 && master > 0 && local != master ?
            [NSString stringWithFormat:@"لم يُرسل الطرد: الهوست المحلي هو اللاعب %d", master] :
            @"لم يُرسل الطرد: الغرفة أو اللاعب غير مؤكد";
        return NO;
    }
    NSString *pName = [NSString stringWithUTF8String:peer.name];
    NSString *normName = OGSNormalizeKey(pName);
    const char *utf8 = normName.UTF8String;

    OGSResetTrackerForActor(peer.actorID);

    os_unfair_lock_lock(&gStateLock);
    gOGS.lastThreatTime = CFAbsoluteTimeGetCurrent();
    gOGS.kickTargetID = peer.actorID;
    if (utf8) {
        snprintf(gOGS.kickTargetName, sizeof(gOGS.kickTargetName), "%s", utf8);
    }
    gOGSManualKickRoom = gOGSRosterLastRoom;
    gOGSManualKickActor = peer.actorID;
    gOGSManualKickQueuedAt = CFAbsoluteTimeGetCurrent();
    os_unfair_lock_unlock(&gStateLock);
    __atomic_store_n(&gOGSManualKickPending, 1u, __ATOMIC_RELEASE);
    return YES;
}

- (void)kickSelected:(UIButton *)s {
    OGSRoomSnapshot snapshot = OGSCurrentSnapshot();
    if (!snapshot.count) {
        self.statusLabel.text = @"لم يُرسل الطرد: لا يوجد لاعب محدد بالقائمة";
        return;
    }
    uint32_t selected = __atomic_load_n(&gOGS.selectedPeer, __ATOMIC_ACQUIRE);
    if (selected >= snapshot.count) selected = 0;

    OGSPeerSnapshot peer = snapshot.peers[selected];
    NSString *pName = [NSString stringWithUTF8String:peer.name];
    BOOL queued = [self triggerImmediateKick:peer];
    if (queued)
        self.statusLabel.text = [NSString stringWithFormat:
            @"طرد %@: الطلب مجهّز محليًا ولم يؤكده الخادم", pName ?: @"اللاعب"];
    // When the caller is not Master, retain the precise preflight failure.
}

- (void)banSelected:(UIButton *)s {
    OGSRoomSnapshot snapshot = OGSCurrentSnapshot();
    if (!snapshot.count) return;
    uint32_t selected = __atomic_load_n(&gOGS.selectedPeer, __ATOMIC_ACQUIRE);
    if (selected >= snapshot.count) selected = 0;

    OGSPeerSnapshot peer = snapshot.peers[selected];
    NSString *pName = [NSString stringWithUTF8String:peer.name];
    NSString *normName = OGSNormalizeKey(pName);

    [self recordHijackerName:normName actorID:peer.actorID];
    BOOL queued = [self triggerImmediateKick:peer];
    [self refreshUI];
    self.statusLabel.text = queued ?
        [NSString stringWithFormat:@"حُفظ الاسم محليًا؛ طلب طرد %@ مجهّز فقط", pName ?: @"اللاعب"] :
        [NSString stringWithFormat:@"حُفظ الاسم محليًا؛ لم يُرسل طرد %@", pName ?: @"اللاعب"];
}

- (void)toggleRoomLock:(UIButton *)s {
    OGSRoomSnapshot snapshot = OGSCurrentSnapshot();
    os_unfair_lock_lock(&gBanSetLock);
    self.roomLockActive = !self.roomLockActive;
    [self.allowedNamesWhenLocked removeAllObjects];

    if (self.roomLockActive) {
        for (uint32_t i = 0; i < snapshot.count; i++) {
            NSString *pName = [NSString stringWithUTF8String:snapshot.peers[i].name];
            NSString *norm = OGSNormalizeKey(pName);
            if (norm.length > 0) [self.allowedNamesWhenLocked addObject:norm];
        }
    }
    BOOL isLocked = self.roomLockActive;
    os_unfair_lock_unlock(&gBanSetLock);

    OGSResetAutoKickTrackers();

    if (isLocked) {
        __atomic_store_n(&gOGS.forceHostReq, 1, __ATOMIC_RELEASE);
        [s setTitle:@"حظر محلي: مفعّل" forState:UIControlStateNormal];
        s.backgroundColor = [UIColor colorWithRed:0.23 green:0.35 blue:0.33 alpha:1.0];
    } else {
        [s setTitle:@"حظر محلي: إيقاف" forState:UIControlStateNormal];
        s.backgroundColor = [UIColor colorWithRed:0.185 green:0.205 blue:0.24 alpha:1.0];
    }
    [self refreshUI];
    self.statusLabel.text = isLocked ?
        @"الحظر محلي ويعتمد على تحديث Unity؛ ليس قفل دخول على الخادم" :
        @"تم إيقاف الحظر المحلي";
}

- (void)clearBanList:(UIButton *)s {
    os_unfair_lock_lock(&gBanSetLock);
    [self.bannedNames removeAllObjects];
    [self.bannedActorIDs removeAllObjects];
    os_unfair_lock_unlock(&gBanSetLock);

    os_unfair_lock_lock(&gStateLock);
    gOGS.lastHijackerName[0] = '\0';
    gOGS.kickRetries = 0;
    gOGS.kickTargetID = -1;
    os_unfair_lock_unlock(&gStateLock);

    OGSResetAutoKickTrackers();
    [self saveLocalBans];
    [self refreshUI];
    self.statusLabel.text = @"تم مسح قائمة المحظورين بالكامل";
}

- (void)applySpeed:(float)value {
    OGSRequestSpeed(value);
    // Defer managed setter; UIKit only stores the request.
    float actual = gOGS.gameSpeed;
    [self.speedSetButton setTitle:[NSString stringWithFormat:@"السرعة: %.1fx (اضغط للكتابة)", actual]
                         forState:UIControlStateNormal];
}

- (void)speedDown:(UIButton *)sender {
    [self applySpeed:gOGS.gameSpeed - 0.5f];
}

- (void)speedUp:(UIButton *)sender {
    [self applySpeed:gOGS.gameSpeed + 0.5f];
}

- (void)promptCustomSpeed:(UIButton *)s {
    UIWindow *gw = [self gameMainWindow];
    UIViewController *rootVC = gw.rootViewController;
    if (!rootVC) return;

    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"تحديد السرعة"
                                                                   message:@"اكتب رقم السرعة المطلوبة (مثلاً 0.5 للبطيء، 1.0 للطبيعي، 3.0 للسريع):"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = @"1.0";
        tf.text = [NSString stringWithFormat:@"%.1f", gOGS.gameSpeed];
        tf.keyboardType = UIKeyboardTypeDecimalPad;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"تطبيق" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        float val = [alert.textFields.firstObject.text floatValue];
        if (val >= 0.1f && val <= 20.0f) [self applySpeed:val];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"إلغاء" style:UIAlertActionStyleCancel handler:nil]];
    [rootVC presentViewController:alert animated:YES completion:nil];
}
#include "OGS59ClockPanelUI.inc"
@end

__attribute__((constructor))
static void ogs_init(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        OGSInstallHooks();
        [[OGSModMenu sharedInstance] setupMenu];
    });
}
