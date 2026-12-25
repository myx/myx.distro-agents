#!/usr/bin/env bash
## Behavioural check on the shadow floor (S7 audit, sketch 14.3): where a slim shadow falls on a
## cell with a look, it keeps that cell's ground look and only overlays its own mark.
## Offline: runs the screen's own drawing through the stand-in terminal.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigScreen="$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/manager/LocalManagerScreen.py"
rigDriver="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/manager-screen.driver.py"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
rigPython="$( command -v python3 )" || rigRefuse "no python3 on PATH"
[ -f "$rigScreen" ] || rigRefuse "the screen is not at the origin: $rigScreen"
[ -f "$rigDriver" ] || rigRefuse "the driver of the screen tests is missing: $rigDriver"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenShadowCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
cat > "$rigTmp/probe.py" <<'RIGPROBE'
import importlib.util
import sys

screenFile, driverFile = sys.argv[1:3]
spec = importlib.util.spec_from_file_location("rigdriver", driverFile)
driver = importlib.util.module_from_spec(spec)
spec.loader.exec_module(driver)
screen = driver.loadScreen(screenFile)
surface = driver.TextSurface(40, 12)
surface.put(4, 3, "X", screen.BOLD)
before = surface.looks[4][3]
try:
    screen.drawSlimShadow(surface, (1, 1, 4, 3), 20, 40, screen.SHADOW, True)
    under = getattr(surface, "shadowGround", {}).get((4, 3))
    print("shadowBefore=%s" % before)
    print("shadowUnder=%s" % under)
    print("shadowBox=%s,%s" % (surface.looks[4][3], screen.SHADOW))
except Exception as failure:
    print("shadowError=%s: %s" % (type(failure).__name__, failure))
RIGPROBE
rigOut="$( "$rigPython" -I -B "$rigTmp/probe.py" "$rigScreen" "$rigDriver" 2>&1 )"
printf '%s\n' "$rigOut"
rigVal(){ ## name -- the first value of that name
	printf '%s\n' "$rigOut" | sed -n "s/^$1=//p" | sed -n 1p
}
if [ "$( rigVal shadowBefore )" = "1" ] && [ "$( rigVal shadowUnder )" = "1" ] && [ -z "$( rigVal shadowError )" ] ; then
	echo "MANAGER_SCREEN_SHADOW: OK (1 assertion, offline, stand-in terminal)"
	exit 0
fi
echo "⛔ MANAGER SCREEN SHADOW CHECK FAILED: the shadow did not keep the ground look" >&2
exit 1
