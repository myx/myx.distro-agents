#!/usr/bin/env bash
## Behavioural check on `--spawn-session --conversation <channel>:<thread ts>`, the address of the person's message a session is started for. The real
## spawn-session and the real spawn proxy run in a rig tree, and every spawn is launched through a console stand-in that records what it was given and
## runs no model, while the agent-less parent's own start and launch are recorders too: nothing is started and no process outlives this check.
## Every row is an assertion. Held:
##   1. A valid word reaches the console of the first spawn and of each later spawn of the call.
##   2. Several words all reach it, in the order given.
##   3. With no word each spawn's console is given none.
##   4. A partitioned call keeps the word in the arguments file its children are started from.
##   5. A word in no <channel>:<thread ts> shape ends the call at once with one error, and starts nothing.
## Offline: no model, no socket, and the rig's own trees only.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigTool="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-control-threads.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSpawnSessionConversationCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigControlThreadsEnd "$rigTmp" ; chmod -R u+w -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigSkills="$rigTmp/skills"
rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/.agents" "$rigTmp/bin" "$rigSkills/magic-team" "$rigSkills/magic-coordinator" "$rigSkills/rig-member-a" "$rigSkills/rig-member-b" "$rigData/board"
for rigMember in magic-coordinator rig-member-a rig-member-b ; do
	printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/$rigMember/$rigMember.basic.md"
	printf '# rig armed\n' > "$rigSkills/$rigMember/$rigMember.armed.md"
done
printf -- '---\nexecutors: magic-coordinator\nmaintainers: magic-coordinator, magic-librarian\ninvitees: magic-team\nrequires-session-kind: coworking\n---\n# rig coworking routine fixture\n' \
	> "$rigSkills/magic-team/magic-team.coworking.routine.md"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SPAWN_TIER_NORMAL=rig-cli\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigWs/.local/.agents/preset-rig-cli.agent.env"
## The rig's own Slack: a fake curl first on PATH, as every sibling rig of this package has, so no request can reach a socket.
mkdir -p "$rigTmp/slack" || rigRefuse "cannot make the rig's Slack scenario folder"
cp "$rigPackage/sh-test/check-fixtures/spawn-request-thread.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so a case could reach a socket"
## The console each spawn is launched through: a stand-in that runs no model and records, one line a launch, the member
## it launched and the conversations it was given (MDAT_CONVERSATION_THREADS is the address its Wait reads).
cat > "$rigWs/DistroAgentsConsole.sh" <<'RIGCONSOLE'
#!/usr/bin/env bash
## --cli-configured stand-in: records the launch, names MDAT_SPAWN_PARTICIPANTS and MDAT_SPAWN_LAUNCH_MARKER, runs no model.
set -u
cat > /dev/null
## A console given no launch marker refuses, rather than running on with no proof and letting every row here report as measured.
[ -n "${MDAT_SPAWN_LAUNCH_MARKER:-}" ] || { printf '⛔ ERROR: the rig console was given no launch marker in MDAT_SPAWN_LAUNCH_MARKER, so it cannot prove a launch -- refusing to report a result\n' >&2 ; exit 1 ; }
printf 'rig-cli\n' > "$MDAT_SPAWN_LAUNCH_MARKER"
printf '%s\t%s\n' "$MDAT_SPAWN_AGENT" "${MDAT_CONVERSATION_THREADS:--}" >> "$RIG_TMP/launches"
printf '   📦 PostHandback rig-outcome\n'
exit 0
RIGCONSOLE
chmod +x "$rigWs/DistroAgentsConsole.sh"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n        launches: %s\n' "$1" "$2" "$3" "$( LC_ALL=C tr '\n' '|' < "$rigTmp/launches" 2> /dev/null )" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## The real spawn-session and the real spawn proxy: every spawn is launched through the rig's console, which records what it
## was given, the parent's start writes the arguments file its children are started from, one word a line, and the parent's
## launch starts no watcher.
rigRun(){ ## --spawn-session arguments... -- its output and, on the last line, its status
	: > "$rigTmp/launches" ; : > "$rigTmp/partition-args"
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_TMP="$rigTmp" RIG_SCENARIO="$rigTmp/slack" RIG_FN="$rigTool" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			cd "$MMDAPP" || exit 98
			. "$RIG_FN"
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.SpawnSessionParent.decl.include"
			AgentsToolsSpawnSessionParentStart(){
				local startFile=""
				. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStoreSpawnPartitionFileInto.decl.include" || return 1
				AgentsToolsSessionStoreSpawnPartitionFileInto startFile "$MMDAPP" "$1" args || return 1
				LC_ALL=C tr "\0" "\n" < "$startFile" > "$RIG_TMP/partition-args"
				printf "rig-child-%s\n" "$2"
			}
			AgentsToolsSpawnSessionParentLaunch(){ return 0 ; }
			rigStatus=0
			DistroAgentsTools --spawn-session "$@" < /dev/null || rigStatus=$?
			printf "RIG_STATUS=%s\n" "$rigStatus"
		' rig-run "$@" 2>&1
}
echo "-- 0. control: every spawn of the call is launched through the rig's console --"
rigOut="$( rigRun --routine-default rig-member-a )"
rigAssert "the console launched each of them once: one line a spawn" \
	"$( LC_ALL=C cut -f1 "$rigTmp/launches" | LC_ALL=C sort | LC_ALL=C uniq -c | LC_ALL=C tr -s ' ' | LC_ALL=C tr '\n' '|' )" " 1 magic-coordinator| 1 rig-member-a|"

echo "-- 1. a valid word reaches every spawn of the call --"
rigOut="$( rigRun --routine-default --conversation CRIGREQ01:1700000000.000500 rig-member-a )"
rigAssert "the call ends well and starts two spawns, the executor and the member" "$( printf '%s\n' "$rigOut" | grep -c '^RIG_STATUS=0$' ):$( LC_ALL=C grep -c . "$rigTmp/launches" 2> /dev/null || : )" "1:2"
rigAssert "the first spawn, which starts the session, carries the word" "$( awk -F'\t' '$1 == "magic-coordinator" { print $2 ; exit ; }' "$rigTmp/launches" )" "CRIGREQ01:1700000000.000500"
rigAssert "the later spawn, which joins it, carries the word as well" "$( awk -F'\t' '$1 == "rig-member-a" { print $2 ; exit ; }' "$rigTmp/launches" )" "CRIGREQ01:1700000000.000500"
rigAssert "both spawns carry that one word, alone" "$( awk -F'\t' '$2 == "CRIGREQ01:1700000000.000500" { matchCount++ ; } END { print matchCount + 0 ; }' "$rigTmp/launches" )" "2"

echo "-- 2. several words all reach it, in order --"
rigOut="$( rigRun --routine-default --conversation CRIGREQ01:1700000000.000500 --conversation CRIGREQ02:1700000000.000600 rig-member-a )"
rigAssert "the executor carries both, in the order given" "$( awk -F'\t' '$1 == "magic-coordinator" { print $2 ; exit ; }' "$rigTmp/launches" )" "CRIGREQ01:1700000000.000500 CRIGREQ02:1700000000.000600"
rigAssert "the member carries both, in the order given" "$( awk -F'\t' '$1 == "rig-member-a" { print $2 ; exit ; }' "$rigTmp/launches" )" "CRIGREQ01:1700000000.000500 CRIGREQ02:1700000000.000600"

echo "-- 3. no word, none given --"
rigOut="$( rigRun --routine-default rig-member-a )"
rigAssert "the call ends well, both spawns are launched, and no console is given a word" "$( printf '%s\n' "$rigOut" | grep -c '^RIG_STATUS=0$' ):$( LC_ALL=C grep -c . "$rigTmp/launches" 2> /dev/null || : ):$( grep -c -F -- 'CRIGREQ' "$rigTmp/launches" )" "1:2:0"

echo "-- 4. a partitioned call keeps the word for its children --"
rigOut="$( rigRun --routine-default --conversation CRIGREQ01:1700000000.000500 rig-member-a rig-member-b )"
rigAssert "the arguments file the children are started from names the word, after its flag" "$( LC_ALL=C grep -x -A1 -e '--conversation' "$rigTmp/partition-args" 2> /dev/null | LC_ALL=C tr '\n' ' ' )" "--conversation CRIGREQ01:1700000000.000500 "
rigAssert "and the call itself launched no spawn of its own" "$( LC_ALL=C grep -c . "$rigTmp/launches" 2> /dev/null || : )" "0"

echo "-- 5. a word in no shape is refused, and nothing starts --"
rigOut="$( rigRun --routine-default --conversation 'not a thread' rig-member-a )"
rigAssert "one error names the word, the call fails, and no spawn is made" "$( printf '%s\n' "$rigOut" | grep -c -F -- '--conversation requires <channel>:<thread-ts>, got: not a thread' ):$( printf '%s\n' "$rigOut" | grep -c '^RIG_STATUS=1$' ):$( LC_ALL=C grep -c . "$rigTmp/launches" 2> /dev/null || : )" "1:1:0"
rigOut="$( rigRun --routine-default rig-member-a --conversation )"
rigAssert "a flag with no word is refused the same way" "$( printf '%s\n' "$rigOut" | grep -c -F -- '--conversation requires <channel>:<thread-ts>' ):$( LC_ALL=C grep -c . "$rigTmp/launches" 2> /dev/null || : )" "1:0"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SPAWN SESSION CONVERSATION CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SPAWN_SESSION_CONVERSATION: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
