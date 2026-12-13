#!/usr/bin/env python3
"""OGS57 UI checks; no Photon authority or live gameplay claims."""

from pathlib import Path
import re


source = Path("OGSMenu/ModMenu.mm").read_text(encoding="utf-8")
start = source.index("- (void)setupMenu {")
end = source.index("- (void)showQuickNotice:", start)
menu = source[start:end]


def check(condition, message):
    if not condition:
        raise AssertionError(message)


check(source.count('self.titleLabel.text = @"OGS57";') == 2,
      "release label must be exactly OGS57 on create and refresh")
check('self.titleLabel.text = @"OGS53";' not in source,
      "stale release title")
check('self.menuPanel.contentSize = CGSizeMake(290, 386);' in menu,
      "all controls must fit within the compact scrolling canvas")
check('self.menuPanel.showsVerticalScrollIndicator = YES;' in menu,
      "show scroll affordance on compact screens")
for forbidden in (
    "toggleAdvancedMenu", "advancedControls", "advancedVisible",
    "remoteTeamLabel", "gameplayLabel", "إخفاء إعدادات الروم",
    "المزيد من إعدادات الروم", "واصل التنقل",
):
    check(forbidden not in source, f"obsolete menu/status control: {forbidden}")

# All requested actions remain mounted in the main scroll view. Each selector
# may have other occurrences elsewhere; scope this to the UI setup method.
actions = (
    "prevPlayer:", "claimHostNow:", "nextPlayer:",
    "changeSelectedTeam:", "toggleSelfFlight:", "toggleGodMode:",
    "speedDown:", "promptCustomSpeed:", "speedUp:",
    "giveHostToSelected:", "kickSelected:",
    "copySelectedName:", "showSelectedNameHistory:",
    "promptSelfNickname:", "toggleAutoHost:",
    "toggleAntiKickHardLock:", "togglePrivacyHidden:",
    "togglePrivacyClosed:", "toggleGrenade31:",
    "promptRoomCapacity:", "promptPrivateRoundExtension:",
)
for action in actions:
    check(f"@selector({action})" in menu, f"missing play-menu action: {action}")

# The last action is above the declared 386pt content edge. All fixed-size
# button rectangles stay within the 290pt canvas and do not require a submenu.
fixed = re.findall(r"makeBtn:CGRectMake\((\d+), (\d+), (\d+), (\d+)\)", menu)
check(len(fixed) >= 20, "unexpected reduction of directly accessible actions")
for x, y, width, height in fixed:
    x, y, width, height = map(int, (x, y, width, height))
    check(x >= 0 and y >= 0 and x + width <= 290 and y + height <= 386,
          f"off-canvas button {(x, y, width, height)}")

check("[self.menuPanel setContentOffset:CGPointZero animated:NO];" in source,
      "reopening must start at the roster/team selector")

roundui = Path("OGSMenu/OGS57RoundClockUI.inc").read_text(encoding="utf-8")
roundnative = Path("OGSMenu/OGS56RoundTimer.inc").read_text(encoding="utf-8")
check("OGS57RoundClockUI.inc" in source and "OGS56RoundTimer.inc" in source,
      "missing actual round extension handlers")
check("OGSLocalTimerUI.inc" not in source and "gOGSLocalTimer" not in source,
      "obsolete independent timer still active")
check("title:@\"⏱ وقت الجولة — ضبط وسرعة\"" in menu,
      "original round clock extension control not visible")
check("OGS56ProcessRoundExtensionOnPhotonThread();" in source,
      "Photon handler not wired")
check("OGS56ObserveRoundExtensionOnPhotonThread();" in source,
      "room property observation not wired")
check("Room.SetCustomProperties" in roundnative or "SetRoomProps" in roundnative,
      "no room-property synchronization implementation")
check("ogs57::plan(" in roundnative, "OGS57 policy not enforced")
check("ogs57PrivateAuthority" in roundui and "master == actor" in roundui,
      "no recheck of room/host privacy in UI")

check("OGS57RoundClockPolicy.h" in source, "missing strict timer policy")
check("OGS57ClockSampling.inc" in source, "missing original game timer observation")
check("OGS57RatePhotonTick();" in source, "missing rate scheduler in Photon Update")
check("promptPrivateRoundExtension:" in source, "missing timer action")
check("ogs57ShowExactTime" in roundui and "ogs57ShowChanges" in roundui,
      "missing exact remaining or signed seek controls")
check("ogs57ShowRate" in roundui and "ogs57SelectRate" in roundui,
      "missing user-managed bounded rate mode")
check("OGSLocalTimerUI.inc" not in source and "gOGSLocalTimer" not in source,
      "independent timer must remain disconnected")
print(f"PASS OGS57 UI: {len(actions)} actions, actual-round button, "
      f"{len(fixed)} in-bounds fixed rectangles, safety-gated extension")
