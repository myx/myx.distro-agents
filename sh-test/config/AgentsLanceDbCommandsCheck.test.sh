#!/usr/bin/env bash
## Behavioural check on setup.feature-lancedb's install and uninstall commands: they call the package's fragments.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigFeature="$MDLT_ORIGIN/myx/mdci-packages-myx/setup.feature-lancedb"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
for rigName in LanceDbInstall.fn.sh LanceDbUninstall.fn.sh LanceDbQuery.fn.sh ; do
	[ -f "$rigFeature/sh-scripts/$rigName" ] || rigRefuse "missing command: $rigName"
done
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsLanceDbCommandsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

rigMini="$rigTmp/lancedb"
rigLog="$rigTmp/fragment.calls"
mkdir -p "$rigMini/sh-scripts" "$rigMini/host/install"
cp "$rigFeature/sh-scripts/LanceDbInstall.fn.sh" "$rigFeature/sh-scripts/LanceDbUninstall.fn.sh" "$rigFeature/sh-scripts/LanceDbQuery.fn.sh" "$rigMini/sh-scripts/"
cat > "$rigMini/host/install/feature-lancedb.install.txt" <<'EOF'
#!/bin/sh
printf 'install [%s]\n' "$*" >> "$RIG_LANCEDB_CALLS"
printf 'installed by the stub\n'
EOF
cat > "$rigMini/host/install/feature-lancedb.uninstall.txt" <<'EOF'
#!/bin/sh
printf 'uninstall [%s]\n' "$*" >> "$RIG_LANCEDB_CALLS"
printf 'uninstalled by the stub\n'
EOF
: > "$rigLog"

rigRc=0
env -i HOME="$rigTmp" PATH="/usr/bin:/bin:/usr/sbin:/sbin" RIG_LANCEDB_CALLS="$rigLog" \
	bash "$rigMini/sh-scripts/LanceDbInstall.fn.sh" --from-folder "$rigTmp/folder" > "$rigTmp/out" 2> "$rigTmp/err" || rigRc=$?
rigAssert "LanceDbInstall passes --from-folder to the package\'s install fragment" \
	"$rigRc $( cat "$rigTmp/out" ) $( cat "$rigLog" )" "0 installed by the stub install [--from-folder $rigTmp/folder]"

: > "$rigLog"
rigRc=0
env -i HOME="$rigTmp" PATH="/usr/bin:/bin:/usr/sbin:/sbin" RIG_LANCEDB_CALLS="$rigLog" \
	bash "$rigMini/sh-scripts/LanceDbUninstall.fn.sh" > "$rigTmp/out" 2> "$rigTmp/err" || rigRc=$?
rigAssert "LanceDbUninstall calls the package's uninstall fragment" \
	"$rigRc $( cat "$rigTmp/out" ) $( cat "$rigLog" )" "0 uninstalled by the stub uninstall []"

: > "$rigLog"
rigRc=0
env -i HOME="$rigTmp" PATH="/usr/bin:/bin:/usr/sbin:/sbin" RIG_LANCEDB_CALLS="$rigLog" \
	bash "$rigMini/sh-scripts/LanceDbInstall.fn.sh" --from-folder > "$rigTmp/out" 2> "$rigTmp/err" || rigRc=$?
rigAssert "LanceDbInstall refuses a missing --from-folder path before calling the fragment" \
	"$rigRc $( grep -c '⛔ ERROR:' "$rigTmp/err" ) $( wc -l < "$rigLog" | LC_ALL=C tr -d ' ' )" "1 1 0"

mkdir -p "$rigTmp/bin"
cat > "$rigTmp/bin/DistroAgentsKnowledge.fn.sh" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >> "$RIG_QUERY_CALLS"
printf 'answered\n'
EOF
chmod +x "$rigTmp/bin/DistroAgentsKnowledge.fn.sh"
: > "$rigTmp/query.calls"
rigRc=0
env -i HOME="$rigTmp" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" RIG_QUERY_CALLS="$rigTmp/query.calls" \
	bash "$rigMini/sh-scripts/LanceDbQuery.fn.sh" --query-keyword deploy --select-all > "$rigTmp/out" 2> "$rigTmp/err" || rigRc=$?
rigAssert "LanceDbQuery adds source docs and passes the query on" \
	"$rigRc $( cat "$rigTmp/out" ) $( cat "$rigTmp/query.calls" )" "0 answered --add-source-docs --query-keyword deploy --select-all"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ LANCEDB COMMANDS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2
	exit 1
fi
printf 'LANCEDB_COMMANDS: OK (%d assertions, offline)\n' "$rigPassCount"
