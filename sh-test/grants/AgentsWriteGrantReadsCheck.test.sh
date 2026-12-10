#!/usr/bin/env bash
## Behavioural check: a grant to Edit or Write a place reads that place (AgentsToolsGrantsToolCovers, AgentsTools.Grants.include). A member that holds a session or task grant to Edit or Write a path may Read, Grep and Glob it too, in the same scope and for as long as that grant holds;
## never the other way (a grant to read changes nothing), and an Allow once stays one call of its own tool. Proved through the real paths: served Read, Grep, Glob, Edit and Write calls decided by the harness gate, its grant read (`--intern-op-permission-grant-read`),
## what the member holds (`--intern-op-permission-holds`) and the session index (the native client's hook). Held: an approved permission set for a folder and a task, its item closed and revoked, a Write passed on for the session, a grant answering one refusal, a Read grant, an Allow once, a routine's allow.
## Offline: a fake curl first on PATH logs each Slack call and opens no socket; the board and the workspace are this rig's own temp tree, guarded on every call.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
[ -x "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" ] || { echo "⛔ ERROR: dispatcher not found: $MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsUniversalHarness.sh" ] || { echo "⛔ ERROR: harness not found: $MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsUniversalHarness.sh -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/client-hooks/allow-granted-native-tool.sh" ] || { echo "⛔ ERROR: the native client's hook is missing: $MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/client-hooks/allow-granted-native-tool.sh -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/slack-send-identity-check.curl.stub.sh" ] || { echo "⛔ ERROR: the fake curl fixture is missing: $MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/slack-send-identity-check.curl.stub.sh -- refusing to report a result" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWriteGrantReadsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigData="$rigTmp/data"
rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/pending" "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/sessions" "$rigTmp/bin" \
	"$rigWs/WORK/in/sub" "$rigWs/WORK/out" "$rigWs/PASS/in" "$rigWs/PASS/out" "$rigWs/ONE" "$rigWs/RO" "$rigWs/ONCE" "$rigWs/ROUT" "$rigWs/ELSE"
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/slack-send-identity-check.curl.stub.sh" "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl" || { echo "⛔ ERROR: could not install the fake curl -- refusing to report a result" >&2 ; exit 1 ; }
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
for rigMember in magic-coordinator keeper-myx magic-tester ; do
	mkdir -p "$rigWs/.local/agents/members/$rigMember"
	printf -- '---\nname: %s\ndescription: rig member\n---\n' "$rigMember" > "$rigWs/.local/agents/members/$rigMember/SKILL.md"
	printf 'rig\n' > "$rigWs/.local/agents/members/$rigMember/$rigMember.basic.md"
done
## The coordinator's standing write, which it passes on in section 3.
printf 'magic-coordinator:ws:workspace:Edit(/%s/PASS/**)\n' "$rigWs" > "$rigWs/.local/agents/permissions.registry"
for rigOne in WORK/in/a.txt WORK/in/sub/b.txt WORK/out/c.txt PASS/in/p.txt PASS/out/q.txt ONE/f.txt ONE/g.txt RO/r.txt ONCE/o.txt ROUT/a.txt ELSE/e.txt ; do
	printf 'rig-seed %s\n' "$rigOne" > "$rigWs/$rigOne"
done
rigHost="$( hostname -s 2> /dev/null )" || rigHost="unknown"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## One command in the rig, guarded to its own trees, the fake curl first on PATH; extra environment as NAME=value words in rigEnv; output into <result>, rc into <result>.rc.
rigEnv=()
rigRun(){ ## result file, command...
	: > "$rigTmp/calls" ; : > "$rigTmp/bodies"
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_TMP="$rigTmp" RIG_SCENARIO="$rigTmp" "${rigEnv[@]+"${rigEnv[@]}"}" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			[ "$( command -v curl )" = "$RIG_TMP/bin/curl" ] || exit 98
			cd "$MMDAPP" && exec "$@"
		' rig "${@:2}" > "$1" 2>&1
	printf '%s' "$?" > "$1.rc"
}
rigRecord(){ ## spawn-id, coworking session id, owner, extra front matter line (may be empty)
	mkdir -p "$rigWs/.local/agents/spawned/trk-$1"
	printf -- '---\nsession-id: %s\nspawn-id: %s\nparent-spawn-id: none\ntracking-name: trk-%s\nhost: %s\nowner: %s\nstatus: spawn-started\nsession-thread: CSES00001:1700000000.000100\n%s---\n' \
		"$2" "$1" "$1" "$rigHost" "$3" "${4:+$4
}" > "$rigWs/.local/agents/spawned/trk-$1/$1.spawn.md"
}
## One served call as one member's run; its output in call.out.
rigCall(){ ## member, session, tool, arguments JSON
	rigEnv=( MDAT_SPAWN_AGENT="$1" MDAT_SPAWN_SESSION_ID="$2" )
	printf '%s\n' "$4" > "$rigTmp/tool.args"
	rigRun "$rigTmp/call.out" bash -c 'exec bash "$0" --intern-tool "$1" < "$2"' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsUniversalHarness.sh" "$3" "$rigTmp/tool.args"
	rigEnv=()
}
## What the last served call came to: `refused` by a gate, else the word given when its output holds the text given.
rigCame(){ ## word, text
	case "$( cat "$rigTmp/call.out" )" in
		*'not in the allowed access-root set'*|*'not in the allowed write-root set'*) printf 'refused' ;;
		*"$2"*) printf '%s' "$1" ;;
		*) printf 'other:%s' "$( LC_ALL=C head -1 "$rigTmp/call.out" )" ;;
	esac
}
## The native client's PreToolUse hook asked about one call as one member's run, deciding by the session index alone: `allow <what admitted it>`, `none` when no row does, else `deny`.
rigHook(){ ## member, session, tool, path
	local hookOut hookKey=file_path
	case "$3" in Grep|Glob) hookKey=path ;; esac
	printf '{"session_id":"%s","cwd":"%s","hook_event_name":"PreToolUse","tool_name":"%s","tool_input":{"pattern":"rig","%s":"%s","old_string":"a","new_string":"b","content":"rig"}}' "$2" "$rigWs" "$3" "$hookKey" "$4" > "$rigTmp/hook.in"
	hookOut="$( env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH=/usr/bin:/bin:/usr/sbin:/sbin MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDAT_SPAWN_AGENT="$1" MDAT_SPAWN_SESSION_ID="$2" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/client-hooks/allow-granted-native-tool.sh" < "$rigTmp/hook.in" 2> "$rigTmp/hook.err" )"
	case "$hookOut" in
		'') printf 'none' ;;
		*'"permissionDecision": "allow"'*) printf 'allow %s' "$( printf '%s\n' "$hookOut" | LC_ALL=C sed -n "s/.*\"permissionDecisionReason\": \"granted to $1: \\(.*\\)\"\$/\\1/p" )" ;;
		*) printf 'deny' ;;
	esac
}
echo "-- 1. a permission set gives an Edit of a folder for a task: the member reads what it may edit --"
## rig-cow is a root session: no spawn record. keeper-myx's run joined it, on its dispatch item.
rigTask="task-20261012T1400Z-rig-edit"
rigItemA="dispatch-20261012T1400Z-reads-a"
rigOwnerBoardWrite running "$rigTask.md" -- '---\nowner: keeper-myx\n%s\n---\n\n# rig item\n' "status: task"
rigOwnerBoardWrite running "$rigItemA.md" -- '---\nowner: keeper-myx\n%s\n---\n\n# rig item\n' "status: dispatch-started"$'\n'"spawn-id: rig-run-1"
rigRecord rig-run-1 rig-cow keeper-myx "spawns: $rigItemA"
rigAssert "control: before the grant its Read and its Edit there are refused" "$( rigCall keeper-myx rig-run-1 Read "{\"file_path\":\"$rigWs/WORK/in/a.txt\"}" ; rigCame read rig-seed ):$( rigCall keeper-myx rig-run-1 Edit "{\"file_path\":\"$rigWs/WORK/in/a.txt\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\"}" ; rigCame edited 'OK: replaced' )" refused:refused
printf 'scope: task\nitem: %s\nsession-id: rig-run-1\nparticipants: keeper-myx\nentry: Edit:%s/**\n' "$rigTask" "$rigWs/WORK/in" > "$rigWs/.local/agents/pending/set-ask-rig.set"
## An in-context helper (no operation of its own), run by --intern-mcp-execute inside the tool's own context.
printf '. "$MDLT_ORIGIN"/myx/myx.distro-*/sh-lib/*/AgentsTools.InternOpPermission.include\nAgentsToolsPermissionSetApply set-ask-rig human-owner\n' > "$rigTmp/helper.in"
rigRun "$rigTmp/set.out" bash -c 'exec bash "$0" --intern-mcp-execute < "$1"' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "$rigTmp/helper.in"
rigSet="$( LC_ALL=C sed -n 's/^task:Edit:[^:]*:human-owner:[^:]*:\(set-[0-9a-f-]*\)$/\1/p' "$rigWs/.local/agents/sessions/rig-cow/grants" 2> /dev/null | LC_ALL=C sed -n 1p )"
[ -n "$rigSet" ] || { cat "$rigTmp/set.out" >&2 ; { echo "⛔ ERROR: the rig's permission set was not granted -- refusing to report a result" >&2 ; exit 1 ; } ; }
rigAssert "control: the set is one grant, an Edit of the folder, and the item's planned allow" \
	"$( LC_ALL=C grep -c . "$rigWs/.local/agents/sessions/rig-cow/grants" ):$( LC_ALL=C grep -c -x -F -- "task:Edit:$rigWs/WORK/in/**:human-owner:$( LC_ALL=C sed -n 's/^task:Edit:[^:]*:human-owner:\([^:]*\):set-.*$/\1/p' "$rigWs/.local/agents/sessions/rig-cow/grants" ):$rigSet" "$rigWs/.local/agents/sessions/rig-cow/grants" ):$( LC_ALL=C grep -c "^access-control: .*participants:allow-write:$rigWs/WORK/in/\*\*:human-owner:" "$rigData/board/running/$rigTask.md" )" 1:1:1
rigAssert "control: the Edit it was asked for goes through" "$( rigCall keeper-myx rig-run-1 Edit "{\"file_path\":\"$rigWs/WORK/in/a.txt\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\"}" ; rigCame edited 'OK: replaced' )" edited
rigAssert "a Read inside the folder is allowed"            "$( rigCall keeper-myx rig-run-1 Read "{\"file_path\":\"$rigWs/WORK/in/a.txt\"}" ; rigCame read rig-seed ):$( rigCall keeper-myx rig-run-1 Read "{\"file_path\":\"$rigWs/WORK/in/sub/b.txt\"}" ; rigCame read rig-seed )" read:read
rigAssert "a Grep inside it is allowed"                    "$( rigCall keeper-myx rig-run-1 Grep "{\"pattern\":\"rig-seed\",\"path\":\"$rigWs/WORK/in\",\"output_mode\":\"files_with_matches\"}" ; rigCame found .txt ):$( rigCall keeper-myx rig-run-1 Grep "{\"pattern\":\"rig-seed\",\"path\":\"$rigWs/WORK/in/sub\",\"output_mode\":\"files_with_matches\"}" ; rigCame found .txt )" found:found
rigAssert "a Glob inside it is allowed"                    "$( rigCall keeper-myx rig-run-1 Glob "{\"pattern\":\"*.txt\",\"path\":\"$rigWs/WORK/in\"}" ; rigCame found .txt ):$( rigCall keeper-myx rig-run-1 Glob "{\"pattern\":\"*.txt\",\"path\":\"$rigWs/WORK/in/sub\"}" ; rigCame found .txt )" found:found
rigAssert "by that grant, as the grant read says it"       "$( rigRun "$rigTmp/read.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-grant-read keeper-myx --session-id rig-run-1 --tool Read --target "$rigWs/WORK/in/a.txt" ; LC_ALL=C sed -n 's/^GRANT: //p' "$rigTmp/read.out" | LC_ALL=C sed -n 1p )|$( rigRun "$rigTmp/read.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-grant-read keeper-myx --session-id rig-run-1 --tool Grep --target "$rigWs/WORK/in" ; LC_ALL=C sed -n 's/^GRANT: //p' "$rigTmp/read.out" | LC_ALL=C sed -n 1p )|$( rigRun "$rigTmp/read.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-grant-read keeper-myx --session-id rig-run-1 --tool Glob --target "$rigWs/WORK/in/sub" ; LC_ALL=C sed -n 's/^GRANT: //p' "$rigTmp/read.out" | LC_ALL=C sed -n 1p )" "task $rigSet|task $rigSet|task $rigSet"
rigAssert "and the member holds the read through it"       "$( rigRun "$rigTmp/holds.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-holds keeper-myx Read "$rigWs/WORK/in/a.txt" --session-id rig-run-1 ; LC_ALL=C grep -E '^(HOLDS|NOT-HOLDS)' "$rigTmp/holds.out" | LC_ALL=C sed -n 1p )" "HOLDS set task $rigSet"
rigAssert "its session index admits the three, for that task" "$( rigHook keeper-myx rig-run-1 Read "$rigWs/WORK/in/a.txt" )|$( rigHook keeper-myx rig-run-1 Grep "$rigWs/WORK/in" )|$( rigHook keeper-myx rig-run-1 Glob "$rigWs/WORK/in/sub" )" "allow task $rigTask|allow task $rigTask|allow task $rigTask"
rigAssert "a Read outside the folder is still refused"     "$( rigCall keeper-myx rig-run-1 Read "{\"file_path\":\"$rigWs/WORK/out/c.txt\"}" ; rigCame read rig-seed ):$( rigCall keeper-myx rig-run-1 Read "{\"file_path\":\"$rigWs/ELSE/e.txt\"}" ; rigCame read rig-seed )" refused:refused
rigAssert "so are a Grep and a Glob outside it, and of the folder above it" \
	"$( rigCall keeper-myx rig-run-1 Grep "{\"pattern\":\"rig-seed\",\"path\":\"$rigWs/WORK/out\",\"output_mode\":\"files_with_matches\"}" ; rigCame found .txt ):$( rigCall keeper-myx rig-run-1 Glob "{\"pattern\":\"*.txt\",\"path\":\"$rigWs/WORK/out\"}" ; rigCame found .txt ):$( rigCall keeper-myx rig-run-1 Grep "{\"pattern\":\"rig-seed\",\"path\":\"$rigWs/WORK\",\"output_mode\":\"files_with_matches\"}" ; rigCame found .txt ):$( rigCall keeper-myx rig-run-1 Glob "{\"pattern\":\"*.txt\",\"path\":\"$rigWs/WORK\"}" ; rigCame found .txt )" refused:refused:refused:refused
rigAssert "nor does the session index admit them"          "$( rigHook keeper-myx rig-run-1 Read "$rigWs/WORK/out/c.txt" )|$( rigHook keeper-myx rig-run-1 Grep "$rigWs/WORK" )" "none|none"
rigAssert "an Edit grant is still no Write grant"          "$( rigCall keeper-myx rig-run-1 Write "{\"file_path\":\"$rigWs/WORK/in/new.txt\",\"content\":\"rig-seed written\\n\"}" ; rigCame wrote 'OK: wrote' ):$( rigRun "$rigTmp/read.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-grant-read keeper-myx --session-id rig-run-1 --tool Write --target "$rigWs/WORK/in/new.txt" ; LC_ALL=C sed -n 's/^GRANT: //p' "$rigTmp/read.out" | LC_ALL=C sed -n 1p )" refused:
rigAssert "another member reads nothing by it"             "$( rigRun "$rigTmp/read.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-grant-read magic-tester --session-id rig-run-1 --tool Read --target "$rigWs/WORK/in/a.txt" ; LC_ALL=C sed -n 's/^GRANT: //p' "$rigTmp/read.out" | LC_ALL=C sed -n 1p )" ""
## The planned allow: a later dispatch of the member that tracks the item carries the set.
rigOwnerBoardWrite running "dispatch-20261012T1400Z-reads-later.md" -- '---\nowner: keeper-myx\n%s\n---\n\n# rig item\n' "status: dispatch-started"$'\n'"session-id: rig-later"$'\n'"tracks: $rigTask"
rigAssert "a later dispatch tracking the item reads by its planned allow" "$( rigRun "$rigTmp/read.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-grant-read keeper-myx --session-id rig-later --tool Read --target "$rigWs/WORK/in/a.txt" ; LC_ALL=C sed -n 's/^GRANT: //p' "$rigTmp/read.out" | LC_ALL=C sed -n 1p ):$( rigCall keeper-myx rig-later Read "{\"file_path\":\"$rigWs/WORK/in/a.txt\"}" ; rigCame read rig-seed ):$( rigCall keeper-myx rig-later Grep "{\"pattern\":\"rig-seed\",\"path\":\"$rigWs/WORK/in\",\"output_mode\":\"files_with_matches\"}" ; rigCame found .txt )" "planned dispatch-20261012T1400Z-reads-later.md:read:found"
rigAssert "and nothing outside it"                         "$( rigRun "$rigTmp/read.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-grant-read keeper-myx --session-id rig-later --tool Read --target "$rigWs/WORK/out/c.txt" ; LC_ALL=C sed -n 's/^GRANT: //p' "$rigTmp/read.out" | LC_ALL=C sed -n 1p ):$( rigCall keeper-myx rig-later Read "{\"file_path\":\"$rigWs/WORK/out/c.txt\"}" ; rigCame read rig-seed )" ":refused"

echo "-- 2. for as long as that grant holds: its item closed, and revoked --"
rigOwnerBoardReady || { echo "⛔ ERROR: the board could not be made ready to be written -- refusing to report a result" >&2 ; exit 1 ; }
mv "$rigData/board/running/$rigTask.md" "$rigData/board/processed/$rigTask.md"
rigAssert "the item closed: the Read, the Grep and the Glob are refused" "$( rigCall keeper-myx rig-run-1 Read "{\"file_path\":\"$rigWs/WORK/in/a.txt\"}" ; rigCame read rig-seed ):$( rigCall keeper-myx rig-run-1 Grep "{\"pattern\":\"rig-seed\",\"path\":\"$rigWs/WORK/in\",\"output_mode\":\"files_with_matches\"}" ; rigCame found .txt ):$( rigCall keeper-myx rig-run-1 Glob "{\"pattern\":\"*.txt\",\"path\":\"$rigWs/WORK/in\"}" ; rigCame found .txt ):$( rigHook keeper-myx rig-run-1 Read "$rigWs/WORK/in/a.txt" )" refused:refused:refused:none
rigOwnerBoardReady || { echo "⛔ ERROR: the board could not be made ready to be written -- refusing to report a result" >&2 ; exit 1 ; }
mv "$rigData/board/processed/$rigTask.md" "$rigData/board/running/$rigTask.md"
rigAssert "control: the item open again, read"             "$( rigCall keeper-myx rig-run-1 Read "{\"file_path\":\"$rigWs/WORK/in/a.txt\"}" ; rigCame read rig-seed )" read
rigRun "$rigTmp/revoke.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-revoke "$rigSet"
rigAssert "the set is revoked"                             "$( cat "$rigTmp/revoke.out.rc" ):$( LC_ALL=C grep -c -x "REVOKED: $rigSet" "$rigTmp/revoke.out" )" 0:1
rigAssert "revoked: the Read is refused, as the Edit is"   "$( rigCall keeper-myx rig-run-1 Read "{\"file_path\":\"$rigWs/WORK/in/a.txt\"}" ; rigCame read rig-seed ):$( rigCall keeper-myx rig-run-1 Edit "{\"file_path\":\"$rigWs/WORK/in/a.txt\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\"}" ; rigCame edited 'OK: replaced' ):$( rigHook keeper-myx rig-run-1 Read "$rigWs/WORK/in/a.txt" )" refused:refused:none

echo "-- 3. a Write passed on for the session reads too, and ends with the session --"
rigRecord rig-coord rig-cow magic-coordinator ""
rigEnv=( MDAT_SPAWN_AGENT=magic-coordinator MDAT_SPAWN_SESSION_ID=rig-coord )
rigRun "$rigTmp/pass.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --pass-permission --team-member magic-coordinator --to keeper-myx --tool Write --target "$rigWs/PASS/in/**" --kind session
rigEnv=()
rigPass="$( LC_ALL=C sed -n 's/^GRANT: session \(pass-[0-9a-f-]*\)$/\1/p' "$rigTmp/pass.out" | LC_ALL=C sed -n 1p )"
[ -n "$rigPass" ] || { cat "$rigTmp/pass.out" >&2 ; { echo "⛔ ERROR: the coordinator's pass was not written -- refusing to report a result" >&2 ; exit 1 ; } ; }
rigAssert "control: the Write it was passed goes through"  "$( rigCall keeper-myx rig-run-1 Write "{\"file_path\":\"$rigWs/PASS/in/new.txt\",\"content\":\"rig-seed written\\n\"}" ; rigCame wrote 'OK: wrote' )" wrote
rigAssert "a Read, a Grep and a Glob inside it are allowed" "$( rigCall keeper-myx rig-run-1 Read "{\"file_path\":\"$rigWs/PASS/in/p.txt\"}" ; rigCame read rig-seed ):$( rigCall keeper-myx rig-run-1 Grep "{\"pattern\":\"rig-seed\",\"path\":\"$rigWs/PASS/in\",\"output_mode\":\"files_with_matches\"}" ; rigCame found .txt ):$( rigCall keeper-myx rig-run-1 Glob "{\"pattern\":\"*.txt\",\"path\":\"$rigWs/PASS/in\"}" ; rigCame found .txt )" read:found:found
rigAssert "by that grant, and by the session index"        "$( rigRun "$rigTmp/read.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-grant-read keeper-myx --session-id rig-run-1 --tool Read --target "$rigWs/PASS/in/p.txt" ; LC_ALL=C sed -n 's/^GRANT: //p' "$rigTmp/read.out" | LC_ALL=C sed -n 1p )|$( rigHook keeper-myx rig-run-1 Read "$rigWs/PASS/in/p.txt" )|$( rigHook keeper-myx rig-run-1 Glob "$rigWs/PASS/in" )" "session $rigPass|allow session $rigPass|allow session $rigPass"
rigAssert "what the coordinator holds beside it was not passed: refused" "$( rigCall keeper-myx rig-run-1 Read "{\"file_path\":\"$rigWs/PASS/out/q.txt\"}" ; rigCame read rig-seed ):$( rigCall keeper-myx rig-run-1 Grep "{\"pattern\":\"rig-seed\",\"path\":\"$rigWs/PASS\",\"output_mode\":\"files_with_matches\"}" ; rigCame found .txt )" refused:refused
rigAssert "a Write grant is no Edit grant"                 "$( rigCall keeper-myx rig-run-1 Edit "{\"file_path\":\"$rigWs/PASS/in/p.txt\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\"}" ; rigCame edited 'OK: replaced' )" refused
{ mkdir -p "$rigWs/.local/agents/sessions/rig-cow" && : > "$rigWs/.local/agents/sessions/rig-cow/ended" ; } || { echo "⛔ ERROR: could not end the rig session -- refusing to report a result" >&2 ; exit 1 ; }
rigAssert "the session ended: the Read is refused, as the Write is" "$( rigCall keeper-myx rig-run-1 Read "{\"file_path\":\"$rigWs/PASS/in/p.txt\"}" ; rigCame read rig-seed ):$( rigCall keeper-myx rig-run-1 Write "{\"file_path\":\"$rigWs/PASS/in/new2.txt\",\"content\":\"rig-seed written\\n\"}" ; rigCame wrote 'OK: wrote' ):$( rigHook keeper-myx rig-run-1 Read "$rigWs/PASS/in/p.txt" )" refused:refused:none
rm -f "$rigWs/.local/agents/sessions/rig-cow/ended"

echo "-- 4. a grant answering one refusal is that one file: its Read is allowed, nothing beside it --"
rigCall keeper-myx rig-run-1 Edit "{\"file_path\":\"$rigWs/ONE/f.txt\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\"}" ; rigCame edited 'OK: replaced' > /dev/null
rigIdF="$( LC_ALL=C sed -n 's/^REFUSAL-ID: \(refusal-[0-9a-f-]*\)$/\1/p' "$rigTmp/call.out" | LC_ALL=C sed -n 1p )"
[ -n "$rigIdF" ] || { echo "⛔ ERROR: the harness gate recorded no refusal for the rig's Edit -- refusing to report a result" >&2 ; exit 1 ; }
rigAssert "the Edit of one file is allowed for the session" "$( rigRun "$rigTmp/open.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-grant-open human-owner --session-id rig-run-1 --refusal-id "$rigIdF" --kind session ; LC_ALL=C sed -n 's/^GRANT: \([a-z]*\) .*$/\1/p' "$rigTmp/open.out" | LC_ALL=C sed -n 1p ):$( rigCall keeper-myx rig-run-1 Edit "{\"file_path\":\"$rigWs/ONE/f.txt\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\"}" ; rigCame edited 'OK: replaced' )" session:edited
rigAssert "a Read of that file is allowed, by that grant"  "$( rigCall keeper-myx rig-run-1 Read "{\"file_path\":\"$rigWs/ONE/f.txt\"}" ; rigCame read rig-seed )|$( rigRun "$rigTmp/read.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-grant-read keeper-myx --session-id rig-run-1 --tool Read --target "$rigWs/ONE/f.txt" ; LC_ALL=C sed -n 's/^GRANT: //p' "$rigTmp/read.out" | LC_ALL=C sed -n 1p )|$( rigHook keeper-myx rig-run-1 Read "$rigWs/ONE/f.txt" )" "read|session $rigIdF|allow session $rigIdF"
rigAssert "the file beside it and its folder are not"      "$( rigCall keeper-myx rig-run-1 Read "{\"file_path\":\"$rigWs/ONE/g.txt\"}" ; rigCame read rig-seed ):$( rigCall keeper-myx rig-run-1 Grep "{\"pattern\":\"rig-seed\",\"path\":\"$rigWs/ONE\",\"output_mode\":\"files_with_matches\"}" ; rigCame found .txt ):$( rigCall keeper-myx rig-run-1 Glob "{\"pattern\":\"*.txt\",\"path\":\"$rigWs/ONE\"}" ; rigCame found .txt )" refused:refused:refused

echo "-- 5. never the other way: a grant to read gives no Edit and no Write --"
rigCall keeper-myx rig-run-1 Read "{\"file_path\":\"$rigWs/RO/r.txt\"}" ; rigCame read rig-seed > /dev/null
rigIdR="$( LC_ALL=C sed -n 's/^REFUSAL-ID: \(refusal-[0-9a-f-]*\)$/\1/p' "$rigTmp/call.out" | LC_ALL=C sed -n 1p )"
[ -n "$rigIdR" ] || { echo "⛔ ERROR: the harness gate recorded no refusal for the rig's Read -- refusing to report a result" >&2 ; exit 1 ; }
rigAssert "the Read of a file is allowed for the session"  "$( rigRun "$rigTmp/open.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-grant-open human-owner --session-id rig-run-1 --refusal-id "$rigIdR" --kind session ; LC_ALL=C sed -n 's/^GRANT: \([a-z]*\) .*$/\1/p' "$rigTmp/open.out" | LC_ALL=C sed -n 1p ):$( rigCall keeper-myx rig-run-1 Read "{\"file_path\":\"$rigWs/RO/r.txt\"}" ; rigCame read rig-seed )" session:read
rigAssert "its Edit and its Write are refused"             "$( rigCall keeper-myx rig-run-1 Edit "{\"file_path\":\"$rigWs/RO/r.txt\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\"}" ; rigCame edited 'OK: replaced' ):$( rigCall keeper-myx rig-run-1 Write "{\"file_path\":\"$rigWs/RO/r.txt\",\"content\":\"rig-seed written\\n\"}" ; rigCame wrote 'OK: wrote' ):$( cat "$rigWs/RO/r.txt" )" "refused:refused:rig-seed RO/r.txt"
rigAssert "nothing grants them, nor does the member hold them" "$( rigRun "$rigTmp/read.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-grant-read keeper-myx --session-id rig-run-1 --tool Edit --target "$rigWs/RO/r.txt" ; LC_ALL=C sed -n 's/^GRANT: //p' "$rigTmp/read.out" | LC_ALL=C sed -n 1p )|$( rigRun "$rigTmp/read.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-grant-read keeper-myx --session-id rig-run-1 --tool Write --target "$rigWs/RO/r.txt" ; LC_ALL=C sed -n 's/^GRANT: //p' "$rigTmp/read.out" | LC_ALL=C sed -n 1p )|$( rigRun "$rigTmp/holds.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-holds keeper-myx Edit "$rigWs/RO/r.txt" --session-id rig-run-1 ; LC_ALL=C grep -E '^(HOLDS|NOT-HOLDS)' "$rigTmp/holds.out" | LC_ALL=C sed -n 1p )|$( rigRun "$rigTmp/holds.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-holds keeper-myx Write "$rigWs/RO/r.txt" --session-id rig-run-1 ; LC_ALL=C grep -E '^(HOLDS|NOT-HOLDS)' "$rigTmp/holds.out" | LC_ALL=C sed -n 1p )" "||NOT-HOLDS|NOT-HOLDS"
rigAssert "nor does the session index admit them"          "$( rigHook keeper-myx rig-run-1 Edit "$rigWs/RO/r.txt" )|$( rigHook keeper-myx rig-run-1 Write "$rigWs/RO/r.txt" )" "none|none"
rigAssert "a Read grant opens no other read tool either"   "$( rigCall keeper-myx rig-run-1 Grep "{\"pattern\":\"rig-seed\",\"path\":\"$rigWs/RO/r.txt\",\"output_mode\":\"files_with_matches\"}" ; rigCame found .txt )" refused

echo "-- 6. an Allow once is one call of its own tool: a Read neither uses it up nor is admitted by it --"
rigCall keeper-myx rig-run-1 Edit "{\"file_path\":\"$rigWs/ONCE/o.txt\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\"}" ; rigCame edited 'OK: replaced' > /dev/null
rigIdO="$( LC_ALL=C sed -n 's/^REFUSAL-ID: \(refusal-[0-9a-f-]*\)$/\1/p' "$rigTmp/call.out" | LC_ALL=C sed -n 1p )"
[ -n "$rigIdO" ] || { echo "⛔ ERROR: the harness gate recorded no refusal for the rig's other Edit -- refusing to report a result" >&2 ; exit 1 ; }
rigAssert "the Edit is allowed once"                       "$( rigRun "$rigTmp/open.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-grant-open human-owner --session-id rig-run-1 --refusal-id "$rigIdO" --kind once ; LC_ALL=C sed -n 's/^GRANT: \([a-z]*\) .*$/\1/p' "$rigTmp/open.out" | LC_ALL=C sed -n 1p )" once
rigAssert "a Read of that file is refused, by the gate and the session index" "$( rigCall keeper-myx rig-run-1 Read "{\"file_path\":\"$rigWs/ONCE/o.txt\"}" ; rigCame read rig-seed ):$( rigRun "$rigTmp/read.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-grant-read keeper-myx --session-id rig-run-1 --tool Read --target "$rigWs/ONCE/o.txt" ; LC_ALL=C sed -n 's/^GRANT: //p' "$rigTmp/read.out" | LC_ALL=C sed -n 1p ):$( rigHook keeper-myx rig-run-1 Read "$rigWs/ONCE/o.txt" )" refused::none
rigAssert "and the Edit still has its one call"            "$( rigCall keeper-myx rig-run-1 Edit "{\"file_path\":\"$rigWs/ONCE/o.txt\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\"}" ; rigCame edited 'OK: replaced' ):$( rigCall keeper-myx rig-run-1 Edit "{\"file_path\":\"$rigWs/ONCE/o.txt\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\"}" ; rigCame edited 'OK: replaced' )" edited:refused

echo "-- 7. a routine's allow reads what it lets its executor edit --"
printf -- '---\nexecutors: magic-tester\nmaintainers: human-owner\naccess-control: magic-tester:allow-write:ROUT/**\n---\n# rig routine\n' > "$rigWs/.local/agents/members/magic-tester/magic-tester.rig-edit.routine.md"
rigRecord rig-rout rig-rout magic-tester "routine: magic-tester.rig-edit.routine.md"
rigAssert "control: its executor holds the Edit, in that routine's session" "$( rigRun "$rigTmp/holds.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-holds magic-tester Edit "$rigWs/ROUT/a.txt" --session-id rig-rout ; LC_ALL=C grep -E '^(HOLDS|NOT-HOLDS)' "$rigTmp/holds.out" | LC_ALL=C sed -n 1p )" "HOLDS routine magic-tester.rig-edit.routine"
rigAssert "and the Read with it"                           "$( rigRun "$rigTmp/holds.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-holds magic-tester Read "$rigWs/ROUT/a.txt" --session-id rig-rout ; LC_ALL=C grep -E '^(HOLDS|NOT-HOLDS)' "$rigTmp/holds.out" | LC_ALL=C sed -n 1p ):$( rigCall magic-tester rig-rout Read "{\"file_path\":\"$rigWs/ROUT/a.txt\"}" ; rigCame read rig-seed ):$( rigCall magic-tester rig-rout Grep "{\"pattern\":\"rig-seed\",\"path\":\"$rigWs/ROUT\",\"output_mode\":\"files_with_matches\"}" ; rigCame found .txt )" "HOLDS routine magic-tester.rig-edit.routine:read:found"
rigAssert "nothing outside it"                             "$( rigRun "$rigTmp/holds.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-holds magic-tester Read "$rigWs/ELSE/e.txt" --session-id rig-rout ; LC_ALL=C grep -E '^(HOLDS|NOT-HOLDS)' "$rigTmp/holds.out" | LC_ALL=C sed -n 1p ):$( rigCall magic-tester rig-rout Read "{\"file_path\":\"$rigWs/ELSE/e.txt\"}" ; rigCame read rig-seed )" "NOT-HOLDS:refused"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ WRITE GRANT READS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'WRITE_GRANT_READS: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
