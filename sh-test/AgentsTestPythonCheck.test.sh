#!/usr/bin/env bash
## --test-python gives one test lane its own disposable Python, made by the workspace's embedded uv, and takes it away again.
## Offline: the workspace is this rig's own, and its uv is a stub that logs what it is asked.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigFn="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTesting.fn.sh"
[ -f "$rigFn" ] || { echo "⛔ ERROR: the tooling is not there: $rigFn" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsTestPythonCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigLane="$rigTmp/lane"
mkdir -p "$rigWs/.local/embedded-python/uv" "$rigWs/source" "$rigLane"
printf '#!/bin/sh\n' > "$rigTmp/base-python"
cat > "$rigWs/.local/embedded-python/uv/uv" <<UV
#!/bin/sh
case "\$1" in
	--version) echo "uv 0.13.1" ;;
	python) echo "$rigTmp/base-python" ;;
	venv) echo "\$*" >> "$rigTmp/uv.log" ; mkdir -p "\$4/bin" ; echo "version_info = \$3.0" > "\$4/pyvenv.cfg" ; printf '#!/bin/sh\n' > "\$4/bin/python" ; chmod +x "\$4/bin/python" ;;
	pip) echo "\$*" >> "$rigTmp/uv.log" ; [ ! -f "$rigTmp/pip-fails" ] ;;
esac
UV
chmod +x "$rigWs/.local/embedded-python/uv/uv" "$rigTmp/base-python"
echo "some-package==1" > "$rigTmp/requirements.txt"

rigCall(){
	MMDAPP="$rigWs" "$BASH" "$rigFn" --test-python "$@" 2> "$rigTmp/err"
}
failCount=0
check(){
	if eval "$2" ; then echo "ok   $1" ; else echo "FAIL $1" ; failCount=$(( failCount + 1 )) ; fi
}

givenPath="$( rigCall "$rigLane" --requirements "$rigTmp/requirements.txt" )" ; givenStatus=$?
check "it prints the lane's own python, and nothing else" '[ "$givenStatus" = 0 ] && [ "$givenPath" = "$rigLane/python/bin/python" ]'
check "the requirements go into that python" 'grep -q -x -F "pip install --python $rigLane/python/bin/python -r $rigTmp/requirements.txt" "$rigTmp/uv.log"'
rigCall "$rigLane" > /dev/null
check "a second call keeps the environment" '[ "$( grep -c "^venv " "$rigTmp/uv.log" )" = 1 ]'
: > "$rigTmp/pip-fails"
givenPath="$( rigCall "$rigLane" --requirements "$rigTmp/requirements.txt" )" ; givenStatus=$?
check "a failed install fails the call and gives no python" '[ "$givenStatus" != 0 ] && [ -z "$givenPath" ]'
check "a missing requirements file is refused" '! rigCall "$rigLane" --requirements "$rigTmp/none.txt"'
check "a relative lane folder is refused" '! rigCall lane'
check "remove takes the lane python and leaves the folder" 'rigCall "$rigLane" --remove && [ ! -e "$rigLane/python" ] && [ -d "$rigLane" ]'
rigCall "$rigLane" --python-version 3.11 > /dev/null ; givenStatus=$?
check "a lane names its own Python version" '[ "$givenStatus" = 0 ] && grep -q -x -F "venv --python 3.11 $rigLane/python" "$rigTmp/uv.log"'
check "another version over a standing environment is refused" '! rigCall "$rigLane" --python-version 3.12 && grep -q -F -- "--remove" "$rigTmp/err"'
rigCall "$rigLane" --remove
mkdir -p "$rigLane/python/kept"
check "remove refuses a folder that is no environment" '! rigCall "$rigLane" --remove && [ -d "$rigLane/python/kept" ]'

## FreeBSD has no embedded uv: the host's own python makes the environment, and that environment's pip fills it
mkdir -p "$rigTmp/host"
cat > "$rigTmp/host/python3" <<PY
#!/bin/sh
echo "\${0##*/} \$*" >> "$rigTmp/host.log"
mkdir -p "\$3/bin" ; echo "version = 3.11.9" > "\$3/pyvenv.cfg"
printf '#!/bin/sh\necho "lane \$*" >> "$rigTmp/host.log"\necho "cache \$PIP_CACHE_DIR" >> "$rigTmp/host.log"\n' > "\$3/bin/python" ; chmod +x "\$3/bin/python"
PY
chmod +x "$rigTmp/host/python3" ; cp "$rigTmp/host/python3" "$rigTmp/host/python3.11"
rigBsd(){
	OSTYPE=freebsd14.0 PATH="$rigTmp/host:$PATH" rigCall "$rigTmp/lane-bsd" "$@"
}
: > "$rigTmp/uv.log"
givenPath="$( rigBsd --requirements "$rigTmp/requirements.txt" )" ; givenStatus=$?
check "on FreeBSD the host's python makes the environment" '[ "$givenStatus" = 0 ] && [ "$givenPath" = "$rigTmp/lane-bsd/python/bin/python" ] && grep -q -x -F "python3 -m venv $rigTmp/lane-bsd/python" "$rigTmp/host.log"'
check "on FreeBSD the environment's pip takes the requirements, and uv is never asked" 'grep -q -x -F "lane -m pip install -r $rigTmp/requirements.txt" "$rigTmp/host.log" && [ ! -s "$rigTmp/uv.log" ]'
check "on FreeBSD pip keeps its cache inside the workspace" 'grep -q -x -F "cache $rigWs/.local/embedded-python/pip-cache" "$rigTmp/host.log"'
check "on FreeBSD the same version over a standing environment is kept" 'rigBsd --python-version 3.11 > /dev/null'
check "on FreeBSD another version over it is refused" '! rigBsd --python-version 3.12'
rigBsd --remove ; rigBsd --python-version 3.11 > /dev/null
check "on FreeBSD a named version runs that host python" 'grep -q -x -F "python3.11 -m venv $rigTmp/lane-bsd/python" "$rigTmp/host.log"'
echo "$failCount failed"
[ "$failCount" = 0 ]
