#!/usr/bin/env bash
## Behavioural check on the scope hint of AgentsGoogleApiCall.py's api_get: the hint is given only on HTTP 401 or 403 whose
## body says the scope is insufficient. No request leaves the rig: urlopen is replaced in the loaded module. Held:
##   1. a 403 with insufficientPermissions carries the scope hint
##   2. a 500 whose body says "insufficient" carries no scope hint
##   3. a 403 with no word of scope carries no scope hint
## Red before: the hint's test read `code and a or b`, so any body saying "insufficient" took the hint, whatever its code.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigScript="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/google/AgentsGoogleApiCall.py"
[ -f "$rigScript" ] || { echo "⛔ ERROR: the worker is not at the origin this workspace resolves: $rigScript -- refusing to report a result" >&2 ; exit 1 ; }
command -v python3 > /dev/null 2>&1 || { echo "⛔ ERROR: python3 is not on PATH -- refusing to report a result" >&2 ; exit 1 ; }
rigPasses=0 rigFails=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigHint(){ ## HTTP code, body -- prints hint or none
	python3 -I - "$rigScript" "$1" "$2" 2>&1 <<'EOF' | grep -q 'SCOPE problem' && echo hint || echo none
import importlib.util, io, sys, urllib.error
spec = importlib.util.spec_from_file_location("call", sys.argv[1])
call = importlib.util.module_from_spec(spec)
spec.loader.exec_module(call)
def refuse(request, timeout=None):
    raise urllib.error.HTTPError("https://rig.invalid", int(sys.argv[2]), "rig", {}, io.BytesIO(sys.argv[3].encode()))
call.urllib.request.urlopen = refuse
try:
    call.api_get("token", "https://rig.invalid", "rig question")
except SystemExit:
    pass
EOF
}
echo "-- the scope hint follows the code and the body together --"
rigAssert "1. a 403 with insufficientPermissions carries the hint" "$( rigHint 403 '{"reason":"insufficientPermissions"}' )" hint
rigAssert "2. a 500 saying insufficient carries no hint" "$( rigHint 500 'insufficient backend capacity' )" none
rigAssert "3. a 403 with no word of scope carries no hint" "$( rigHint 403 'rateLimitExceeded' )" none
printf 'PASSES=%s FAILS=%s\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
