#!/usr/bin/env python3
"""OGS59 native overlay and network-clock static invariants.
No claim of runtime play testing or server-side authority."""
from pathlib import Path
import re

src = Path("OGSMenu/ModMenu.mm").read_text(encoding="utf-8")
panel = Path("OGSMenu/OGS59ClockPanelUI.inc").read_text(encoding="utf-8")
quick = Path("OGSMenu/OGS59QuickClock.inc").read_text(encoding="utf-8")
engine = Path("OGSMenu/OGS56RoundTimer.inc").read_text(encoding="utf-8")
policy = Path("OGSMenu/OGS57RoundClockPolicy.h").read_text(encoding="utf-8")

def check(value, reason):
    if not value:
        raise AssertionError(reason)

release = "OGS68" if 'self.titleLabel.text = @"OGS68";' in src else ("OGS67" if 'self.titleLabel.text = @"OGS67";' in src else ("OGS66" if 'self.titleLabel.text = @"OGS66";' in src else ("OGS65" if 'self.titleLabel.text = @"OGS65";' in src else ("OGS64" if 'self.titleLabel.text = @"OGS64";' in src else ("OGS63" if 'self.titleLabel.text = @"OGS63";' in src else ("OGS60" if 'self.titleLabel.text = @"OGS60";' in src else "OGS59"))))))
compact = release in ("OGS60", "OGS63", "OGS64", "OGS65", "OGS66", "OGS67", "OGS68")
check(src.count(f'self.titleLabel.text = @"{release}";') == 2, "version labeling")
start = src.index("- (void)setupMenu {")
end = src.index("- (void)showQuickNotice:", start)
menu = src[start:end]
height = 340 if compact else 352
check(f"self.menuPanel.contentSize = CGSizeMake(290, {height});" in menu,
      "main menu canvas must match layout")
if compact:
    check("self.menuPanel.scrollEnabled = NO;" in menu, "compact menu must not scroll")
    check("self.menuPanel.showsVerticalScrollIndicator = NO;" in menu, "scroll indicator must be hidden")
    check("UIEdgeInsetsInsetRect(gw.bounds, gw.safeAreaInsets)" in src and
          "CGAffineTransformMakeScale(scale, scale)" in src, "safe-area fit missing")
    check("CGRectMake(0, 0, 290, 340)" in src, "fit canvas mismatch")
    check("colorWithRed:0.095 green:0.105 blue:0.125 alpha:0.985" in panel,
          "timer panel theme mismatch")
    check("colorWithRed:0.05 green:0.49 blue:0.52" not in panel,
          "old teal accent remains")
else:
    check("MIN(358.0, MAX(160.0" in menu, "visible viewport must remain bounded")
check("@selector(openInstantClock:)" in menu and "@selector(toggleRoomEntryQuick:)" in menu,
      "single clock CTA and one join toggle missing")
check("@selector(promptPrivateRoundExtension:)" not in menu,
      "legacy multiple modal workflow still accessible")
check("@selector(openRoomEntryOnly:)" not in menu and
      "@selector(closeRoomEntryOnly:)" not in menu,
      "room join control must occupy a single menu slot")
check("self.roundClockButton.layer.cornerRadius = 9.0" in menu,
      "premium timer CTA styling absent")
check("setupInstantClockPanel:gw" in menu, "timer panel not created")
check("roundClockPanel" in src and "pointInside" in src,
      "touch-through surface must not swallow gameplay outside panel")
check("OGS59QuickClock.inc" in src and "OGS59DispatchQuickClockOnPhotonThread();" in src,
      "coalesced network timer not wired")
check("#include \"OGS59ClockPanelUI.inc\"" in src,
      "timer implementation missing")
check("refreshInstantClock" in src, "live HUD refresh not scheduled")

for forbidden in ("UIAlertController", "UITextField", "showQuickNotice",
                  "presentViewController:", "dispatch_after", "timeScale"):
    check(forbidden not in panel, f"timer panel contains old blocking UI: {forbidden}")
for label in ("−5د", "−1د", "−30ث", "+30ث", "+1د", "+5د",
              "00:30", "01:00", "02:00", "05:00", "×0.5", "×1", "×2"):
    check(label in panel, f"missing instant timer action {label}")
check("gOGS56RoundPending" in quick and "gOGS59QueuedDelta" in quick,
      "tap queue must coalesce and respect the Photon callback")
check("gOGS59LastDispatchAt >= 0.55" in quick or
      "now - gOGS59LastDispatchAt >= 0.55" in quick,
      "native requests must have a short anti-flood bound")
check("OGS59QueueClockAction" in panel, "UI not linked to native clock actions")
check("gOGS57Rate" in panel, "one tap rate controls absent")
check("if (!roomValid || actor != master)" in engine,
      "only room identity and host, not privacy, may gate a timer request")
check("finalRoom != room || finalActor != actor || finalMaster != actor" in engine,
      "must recheck host and room before property send")
check("if (isOpen)" not in policy and "if (isOpen || isVisible)" not in policy,
      "policy still requires closing or hiding room")
check("OGSReadMemory(room + 0x38u" not in engine,
      "native timer engine unexpectedly reads IsOpen")
check("gOGSClosedGuardEnabled" not in quick and "gOGSPrivacyPending" not in quick,
      "clock adjustments may not set room privacy flags")
check("OGS56SetRoomPropsFn" in engine and "expectedProperties" in engine,
      "must preserve original synchronized CAS room-property path")

# Keep fixed main menu buttons inside the 352pt scroll content.
fixed = re.findall(r"makeBtn:CGRectMake\((\d+), (\d+), (\d+), (\d+)\)", menu)
check(len(fixed) >= 19, "unexpected loss of visible actions")
for row in fixed:
    x, y, w, h = map(int, row)
    check(x >= 0 and y >= 0 and x+w <= 290 and y+h <= height,
          f"main menu action outside compact canvas: {row}")
print(f"PASS OGS59 UI and safety invariants; {len(fixed)} fixed actions")

if compact:
    check('@selector(applySelfNicknamePreset:)' in menu, "preset actions not wired")
    check('@"²̶²̶ᴀᴅ̶ɴ̶ᴍᴏһᴀ", @"ً", @"؟"' in src, "exact preset codepoints changed")
    check("[self queueSelfNickname:entry room:room actor:actor]" in src,
          "manual nickname must share validated queue")
    check("[self queueSelfNickname:presets[button.tag] room:room actor:actor]" in src,
          "preset nickname must share validated queue")
    queue = src[src.index("- (BOOL)queueSelfNickname:"):src.index("- (void)applySelfNicknamePreset:")]
    for required in ("OGSHasForbiddenNicknameControls(entry)", "currentRoom != room",
                     "currentActor != actor", "gOGSSelfNicknamePending != nil",
                     "gOGSSelfNicknameLastQueuedAt < 1.0", "gOGSSelfNicknamePending = [entry copy]"):
        check(required in queue, f"nickname guard lost: {required}")
    print("PASS exact nickname presets and existing guard preservation")

    # The self-name UX revision must keep all other nickname guards above.
    check('@selector(copySelectedName:)' in menu, "copy-only action removed")
    check('@selector(pairSelectedDisplayName:)' in menu, "pairing action missing")
    check('@selector(restorePairedDisplayName:)' in menu, "restore action missing")
    check('@selector(openLocalMessageDraft:)' not in menu, "removed chat action reappeared")
    pair_action = src[src.index("- (void)pairSelectedDisplayName:"):src.index("- (void)restorePairedDisplayName:")]
    check('NSString *paired = visible;' in pair_action, "selected display name must remain exact")
    check('stringByAppendingString:' not in pair_action, "unexpected suffix added to selected display name")
    check('gOGSNameBeforePairRoom == room && gOGSNameBeforePairActor == actor' in src,
          "restore must remain room- and actor-bound")
    check('gOGSNameBeforePair = [beforePair copy];' in src, "original name not saved")
    check('now - gOGSSelfNicknameLastQueuedAt < 1.0;' in queue,
          "self nickname interval must remain one second")
    print("PASS self-name UI and restore static invariants")

    check('CGRectMake(8, 3, 27, 21)' in menu and
          'nameHistoryButton.accessibilityLabel = @"سجل الأسماء";' in menu,
          "name history must be a compact top-left shortcut")
    check(menu.count('@selector(showSelectedNameHistory:)') == 1,
          "duplicate history buttons")
    check('title:@"سجل الأسماء"' not in menu, "old full-size history button remains")
    if release in ("OGS63", "OGS64", "OGS65", "OGS66", "OGS67", "OGS68"):
        check('CGRectMake(42, 5, 96, 18)' in menu and 'CGRectMake(143, 3, 105, 21)' in menu,
              "compact header and archive action must not overlap")
    else:
        check('CGRectMake(42, 5, 206, 18)' in menu, "header title overlaps shortcuts")
    privacy = src[src.index("- (void)toggleRoomEntryQuick:"):src.index("- (void)closeRoomEntryOnly:")]
    check('uint32_t nextMode = visible ? 1u : (open ? 2u : 3u);' in privacy,
          "three-state privacy sequence missing")
    check('actor != master' in privacy and 'OGSReadRoomPrivacy' in privacy,
          "room settings require actual local host and readable state")
    check('if (!busy)' in privacy and 'gOGSPrivacyPending, nextMode' in privacy,
          "pending privacy requests must not be overwritten")
    check('gOGSClosedGuardEnabled, 0u' in privacy,
          "three-state control must never enable recurring enforcement")
    print("PASS history layout and host-only room privacy static invariants")


if release in ("OGS63", "OGS64", "OGS65", "OGS66", "OGS67", "OGS68"):
    check('action:@selector(openChatArchive:)' in menu, "archive menu missing")
    check('action:@selector(toggleSavedNames:)' in src, "personal name shortcut missing")
    check('setObject:names forKey:kOGS63SavedNamesKey' in src, "personal names not persisted")
    check('OGS63CurrentPersonalName()' in src, "saving must use current own display name")
    check('[self queueSelfNickname:name room:room actor:actor]' in src, "saved name must use existing queue")
    check('CGRectGetHeight(b) * 0.014' in src, "quick chat must align to original top button")
    check('kOGS63OriginalChatPreference' in src, "original chat must remain recoverable")
    check('96, 15)' in menu and '0.75 * NSEC_PER_SEC' in src, "compact toast metrics missing")
    check(('OGS62QueueChat(message, self.room, self.actor)' if release in ("OGS66", "OGS67", "OGS68") else 'OGS62QueueChat(message, room, actor); // silent on every message') in src, "routine chat toast remains")
    check('if (chatNotice.length) self.statusLabel.text = chatNotice' in src, "chat failures must stay in status")
    check('gOGS63ArchiveEnabled' in src and 'original(self, sender, message, team, isTeamChat, method);' in src,
          "archive must be opt-in and preserve original delivery")
    check('localTeam == team' in src, "team visibility guard missing")
    check('OGS63ArchiveQueue()' in src and 'NSFileProtectionCompleteUntilFirstUserAuthentication' in src,
          "local archive queue or file protection missing")
    check('afterRoom == room && afterActor == actor' in src, "archive room identity guard missing")
    print("PASS OGS63 compact shortcut, saved names and archive static invariants")

if release in ("OGS64", "OGS65", "OGS66", "OGS67", "OGS68"):
    check('initWithActivityItems:@[copy]' in src and 'copyItemAtURL:source toURL:copy' in src,
          "archive must share a file snapshot, not a text string")
    check('share.popoverPresentationController.barButtonItem = sender' in src,
          "iPad share popover anchor missing")
    check('CGRectMake(0,0,144,180)' in src and 'CGFloat width = MIN(144,' in src,
          "saved name panel must remain narrow")
    check('NSLineBreakByCharWrapping' in src and 'name.titleLabel.numberOfLines = wrap ? 0 : 1;' in src,
          "long saved names must wrap instead of truncating")
    check(src.count('OGS64ShouldHideShortcuts(room, actor)') >= 3,
          "native menu visibility must gate both shortcuts and composer")
    check('actualClass != expectedClass' in src and 'scoreboard > 1 || buy > 1 || options > 1' in src,
          "native menu read must validate the room controller")
    check('self.containerView.hidden = nativeModal;' in src,
          "floating OGS panel must not cover archive or share sheet")
    print("PASS OGS64 archive sharing, compact saved names and menu visibility invariants")

if release == "OGS65":
    check("gOGS65RecentChat.count >= 3" in src and "[gOGS65RecentChat removeObjectAtIndex:0]" in src,
          "recent chat buffer must be bounded to three entries")
    check("OGS65BindRecentRoomLocked(0, 0)" in src and
          "gOGS65RecentRoom != room || gOGS65RecentActor != actor" in src,
          "recent chat must be cleared on room or actor change")
    check("OGS65RememberDeliveredChat(room, actor, name, text);" in src and
          "if (recording && name.length &&" in src,
          "recent preview must be independent of persistent archive")
    check("OGS65RecentChatSnapshot(room, actor)" in src and "message:subtitle" in src,
          "recent messages must be visible directly in composer")
    check("OGS65RecentChatText(recent, NO, nullptr)" in src,
          "long messages must have full-text reader")
    print("PASS OGS65 bounded recent chat preview and room isolation static checks")

if release in ("OGS66", "OGS67", "OGS68"):
    check("kOGS66HistoryLimit = 50" in src and
          "gOGS65RecentChat.count >= kOGS66HistoryLimit" in src and
          "[gOGS65RecentChat removeObjectAtIndex:0]" in src,
          "recent history must be bounded to 50 entries")
    check("OGS65BindRecentRoomLocked(0, 0)" in src and
          "gOGS65RecentRoom != room || gOGS65RecentActor != actor" in src,
          "history must clear on room or actor change")
    check("OGS65RememberDeliveredChat(room, actor, name, text);" in src and
          "if (recording && name.length &&" in src,
          "volatile history must remain independent of disk archive")
    check("reverseObjectEnumerator" in src and "UITableViewAutomaticDimension" in src,
          "history must be scrollable and newest first")
    check('contextMenuConfigurationForRowAtIndexPath:' in src and
          'UIPasteboard.generalPasteboard.string = message;' in src,
          "long press must copy original message")
    check("gOGS66HistoryNotificationPending" in src and
          "self.history.dragging || self.history.decelerating" in src,
          "history updates must coalesce and preserve reading position")
    check("OGS62QueueChat(message, self.room, self.actor)" in src and
          "self.composer.returnKeyType = UIReturnKeySend" in src,
          "composer must preserve existing send path")
    print("PASS OGS66 bounded scrollable chat, room isolation and native copy")

if release in ("OGS67", "OGS68"):
    begin = src.index("static void OGS67ConfigureBackgroundTimeoutOnPhotonThread(void) {")
    end = src.index("// Executed on the game's Unity/PUN Update thread",begin)
    tune = src[begin:end]
    check("defaultSeconds = 60.0f, requestedSeconds = 300.0f" in tune,
          "background timeout must be finite and bounded")
    check("expectedPause" in tune and "expectedFallback" in tune and "expectedCtor" in tune,
          "require verified native implementation before configuration")
    check("observed != stock" in tune and "afterRoom != room || afterActor != actor" in tune and
          "OGSIsWritableMappedSlot(address)" in tune and "__atomic_compare_exchange_n" in tune,
          "background setting must respect existing configuration and session identity")
    check("OGS67ConfigureBackgroundTimeoutOnPhotonThread();" in src,
          "timeout must configure automatically on original Photon update")
    check("UIApplicationDidEnterBackgroundNotification" in src and "UIApplicationDidBecomeActiveNotification" in src,
          "lifecycle diagnostics missing")
    check("gOGS67ResumeSameRoom" in src and "gOGS67ResumeUnconfirmed" in src,
          "diagnostics must distinguish local readback and uncertain resume")
    for forbidden in ("beginBackgroundTaskWithName:", "AVAudioPlayer", "ReconnectAndRejoin", "NSTimer", "LeaveRoom"):
        check(forbidden not in tune, "unexpected background execution or reconnect mechanism: " + forbidden)
    print("PASS OGS67 finite background timeout and lifecycle diagnostics")

if release == "OGS67":
    check("self.writingBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor" in src and
          "self.writingBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor" in src,
          "composer strip must span full screen width")
    check("self.writingBar.bottomAnchor constraintLessThanOrEqualToAnchor:self.view.keyboardLayoutGuide.topAnchor" in src,
          "composer must remain above native keyboard")
    check("initWithArrangedSubviews:@[header,self.history]" in src and
          "[self.writingBar addSubview:input]" in src,
          "history and full width composer must remain separate")
    check("self.composer.font = [UIFont systemFontOfSize:17]" in src and
          "self.composer.keyboardAppearance = UIKeyboardAppearanceDefault" in src,
          "writing bar should use readable text and native keyboard appearance")
    print("PASS OGS67 full-width composer strip and history separation")

if release == "OGS68":
    start = src.index("@implementation OGS66ChatController")
    end = src.index("@implementation OGSModMenu", start)
    dock = src[start:end]
    check("initWithArrangedSubviews:@[header,self.history,self.writingBar]" in dock,
          "history and writing bar must share a single layout")
    check("self.panel.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:4" in dock and
          "self.panel.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-4" in dock,
          "unified dock must fill safe horizontal area")
    check("self.panel.bottomAnchor constraintLessThanOrEqualToAnchor:self.view.keyboardLayoutGuide.topAnchor" in dock,
          "dock must stay above native keyboard")
    check("self.history.hidden = self.historyCollapsed" in dock and
          "self.historyCollapsed ? 68" in dock,
          "history must collapse without removing composer")
    check("self.composer.attributedPlaceholder" in dock and "self.view.backgroundColor = UIColor.clearColor" in dock,
          "readable placeholder and unobscured game background required")
    check("stack.axis = UILayoutConstraintAxisHorizontal;" in src and "self.history.estimatedRowHeight = 25" in dock,
          "compact message rows missing")
    print("PASS OGS68 unified keyboard dock, compact rows and collapsible history")
