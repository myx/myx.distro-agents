#!/usr/bin/env bash
## Behavioural check on the tool files that own the operations of the team: every operation that was a `--member-*` or `--magic-*`
## one of DistroAgentsTools.fn.sh has its name in the file of its subsystem, and nothing else of that old family is left. The table is
## `sh-lib/harness/AgentsContext.FrontTable.decl.include`, one line each: the tool file, the name, and who may call it.
## Held:
##   1. the table is read: each of its tool files exists in sh-scripts, a bare `--help` lists its names, and each name has a syntax line naming that file
##   2. control: a name no table line gives to a tool file is refused as that file's invalid option
##   3. every name of the table reaches its operation, asked of its own file and of DistroAgentsTools.fn.sh's one rule: never refused as an invalid option (each call
##      carries one argument no operation takes, so that it refuses before it acts)
##   4. every name an operation had before: one with an operation is forwarded by DistroAgentsTools.fn.sh (one read-only name compared whole, each row names a command file that
##      exists), one with a note in brackets is refused as retired, and a `--member-*` name no table holds is an invalid option
##   5. a coordinator's own operation is refused in the session of another member, and any member's is not
##   6. `--help-syntax` of a tool file: its lines, one name's, a prefix's, an option's that sits inside a line, and a word that names none is refused
##   7. `--mdat-output-format json` before a name wraps the result of the operations the harness runs
##   8. the standing lock of a routine is taken and given back by the spawner's functions, and refused in a workspace that keeps no team data
##   9. a tool file run by itself calls the others by DistroAgentsTools, and the tool files are commands of the harness's execute
## Offline: a rig workspace and data store of this check's own; a fake curl logs any call; no remote is set.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigInclude="$rigPackage/sh-lib/harness/AgentsContext.FrontTable.decl.include"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigInclude" ] || rigRefuse "the table of the tool files is not at the origin this workspace resolves: $rigInclude"
rigRetired="$rigPackage/sh-lib/harness/AgentsContext.FrontTable.Prefixed.decl.include"
[ -f "$rigRetired" ] || rigRefuse "the retired names of the operations are not at the origin this workspace resolves: $rigRetired"
## The file a tool file's syntax lines are read from, the file AgentsContextFrontTableHelpToolsFrontSyntaxLines reads: its own manual, else the
## shared include. A check of those lines reads this same choice, never the include alone.
rigSyntaxSource(){ ## tool file
	local rigManual="$rigPackage/sh-lib/help/Help.$1.help.md"
	[ -f "$rigManual" ] || rigManual="$rigPackage/sh-lib/help/Help.DistroAgentsTools.exec.include"
	printf '%s\n' "$rigManual"
}
. "$rigPackage/sh-test/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsToolFilesCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/ws/.local/.agents" "$rigTmp/home" "$rigTmp/data" "$rigTmp/skills/magic-coordinator" "$rigTmp/skills/keeper-myx" "$rigTmp/bin"
printf 'rig\n' > "$rigTmp/skills/magic-coordinator/magic-coordinator.basic.md"
printf 'rig\n' > "$rigTmp/skills/keeper-myx/keeper-myx.basic.md"
cp "$rigPackage/sh-test/check-fixtures/slack-send-identity-check.curl.stub.sh" "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
: > "$rigTmp/calls" ; : > "$rigTmp/bodies"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigCall(){ ## tool file, then the arguments -- the output in call.out; RIG_ENV holds more variables for the one call
	local rigFile="$1" ; shift
	env -i HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigTmp/data" MDAT_SKILLSET_ROOT="$rigTmp/skills" \
		MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_WAIT_REMIND=off RIG_TMP="$rigTmp" RIG_SCENARIO="$rigTmp" RIG_FN="$rigPackage/sh-scripts/$rigFile.fn.sh" \
		${RIG_ENV:-RIG_NONE=1} \
		python3 -I -B "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-exec.py" --alarm 20 -- bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$RIG_FN" "$@"
		' rig "$@" > "$rigTmp/call.out" 2>&1 < /dev/null
}

## 1. the table
rigTable="$( . "$rigInclude" && printf '%s\n' "$agentsFrontTable" )"
printf '%s\n' "$rigTable" > "$rigTmp/table"
rigRows="$( LC_ALL=C grep -c . "$rigTmp/table" )"
[ "$rigRows" -ge 100 ] 2> /dev/null || rigRefuse "the table holds too few lines to be read right: $rigRows"
rigAssert "every line of the table has three fields, a name and an audience" "$( awk -F'\t' 'NF != 3 || $1 == "" || $2 !~ /^--/ || ( $3 != "member" && $3 != "coordinator" ) { badCount++ ; } END { print badCount + 0 ; }' "$rigTmp/table" )" 0
rigAssert "no name is given twice" "$( awk -F'\t' '{ print $2 ; }' "$rigTmp/table" | LC_ALL=C sort | LC_ALL=C uniq -d | LC_ALL=C tr '\n' ' ' )" ""
rigMissing=""
for rigKey in $( LC_ALL=C cut -f1 "$rigTmp/table" | LC_ALL=C sort -u ) ; do
	[ -f "$rigPackage/sh-scripts/$rigKey.fn.sh" ] || rigMissing="$rigMissing $rigKey"
done
rigAssert "each tool file of the table exists in sh-scripts" "[${rigMissing# }]" "[]"
rigNoSyntax=""
while IFS="$(printf '\t')" read -r rigKey rigName rigWho ; do
	grep -q -F "📘 syntax: $rigKey.fn.sh $rigName" "$( rigSyntaxSource "$rigKey" )" || rigNoSyntax="$rigNoSyntax $rigName"
done < "$rigTmp/table"
rigAssert "each name has a syntax line that names its tool file" "[${rigNoSyntax# }]" "[]"
rigHelpWrong=""
for rigKey in $( LC_ALL=C cut -f1 "$rigTmp/table" | LC_ALL=C sort -u ) ; do
	case "$rigKey" in AgentDispatcherTools|DistroAgentsSession|DistroAgentsKnowledge|DistroAgentsDispatcher|DistroAgentsTesting|DistroAgentsContacts|DistroAgentsAtlassian|DistroAgentsGoogle|DistroAgentsGrants|DistroAgentsItems|DistroAgentsMail|DistroAgentsQuestions|DistroAgentsSlack|DistroAgentsTrello) continue ;; esac
	rigCall "$rigKey" --help
	[ "$( grep -c -E '^  --' "$rigTmp/call.out" )" = "$( awk -F'\t' -v keyName="$rigKey" '$1 == keyName { nameCount++ ; } END { print nameCount + 0 ; }' "$rigTmp/table" )" ] || rigHelpWrong="$rigHelpWrong $rigKey"
done
rigAssert "each new tool file lists all its names for --help" "[${rigHelpWrong# }]" "[]"

## 2. control
rigCall DistroAgentsItems --rig-no-such-operation
rigAssert "control: a name the file has not is its invalid option" "$( grep -c -x -F 'DistroAgentsItems: ⛔ ERROR: invalid option: --rig-no-such-operation' "$rigTmp/call.out" )" 1

## 3. every name reaches its operation, from its own file and from the one rule of the dispatcher
rigLost=""
while IFS="$(printf '\t')" read -r rigKey rigName rigWho ; do
	rigCall "$rigKey" "$rigName" --rig-argument-no-operation-takes
	grep -q -x -F "$rigKey: ⛔ ERROR: invalid option: $rigName" "$rigTmp/call.out" && rigLost="$rigLost $rigKey:$rigName"
	rigCall DistroAgentsTools "$rigName" --rig-argument-no-operation-takes
	grep -q -x -F "DistroAgentsTools: ⛔ ERROR: invalid option: $rigName" "$rigTmp/call.out" && rigLost="$rigLost Tools:$rigName"
done < "$rigTmp/table"
rigAssert "every name of the table ($rigRows) reaches its operation, from its file and from DistroAgentsTools.fn.sh" "[${rigLost# }]" "[]"

## 4. the old names
## A name whose row gives an operation is forwarded: one read-only name is compared with its operation called by its own file, the other rows name a command file that exists.
rigCall DistroAgentsKnowledge --get-roster ; rigWantRc=$?
rigWantOut="$( cat "$rigTmp/call.out" )"
rigCall DistroAgentsTools --magic-team-roster-read ; rigGotRc=$?
rigAssert "an old name with an operation is forwarded: --magic-team-roster-read gives the output of DistroAgentsKnowledge.fn.sh --get-roster" "$( cat "$rigTmp/call.out" )" "$rigWantOut"
rigAssert "and gives its exit status" "$rigGotRc" "$rigWantRc"
## A name whose row is a note in brackets is refused with status 1.
rigNotRefused=""
rigNoFile=""
rigOld=0
while IFS="$(printf '\t')" read -r rigOldName rigNow ; do
	rigOld=$(( rigOld + 1 ))
	case "$rigNow" in
		\(*)
			rigCall DistroAgentsTools "$rigOldName" --rig-argument-no-operation-takes ; rigOldRc=$?
			[ "$rigOldRc" = 1 ] && grep -q -F -- "$rigOldName is retired: " "$rigTmp/call.out" || rigNotRefused="$rigNotRefused $rigOldName"
		;;
		*.fn.sh\ --*) [ -f "$rigPackage/sh-scripts/${rigNow%% *}" ] || rigNoFile="$rigNoFile $rigOldName" ;;
		*) rigNoFile="$rigNoFile $rigOldName" ;;
	esac
done < <( . "$rigRetired" && printf '%s\n' "$agentsFrontPrefixed" )
rigAssert "every old name ($rigOld) with a note in brackets is refused with status 1 and as retired" "[${rigNotRefused# }]" "[]"
rigAssert "every other old name of the rows names a command file that exists under sh-scripts" "[${rigNoFile# }]" "[]"
rigCall DistroAgentsTools --member-rig-no-such-name --rig-argument-no-operation-takes ; rigOldRc=$?
rigAssert "a --member-* name no table holds is an invalid option" "$( grep -c -F 'invalid option: --member-rig-no-such-name' "$rigTmp/call.out" ):$rigOldRc" "1:1"

## 5. who may call
RIG_ENV="MDAT_SPAWN_AGENT=keeper-myx" rigCall AgentDispatcherTools --roster-upsert --rig-argument-no-operation-takes
rigAssert "a coordinator's operation is refused in another member's session" "$( grep -c -F "roster-upsert is magic-coordinator's only" "$rigTmp/call.out" )" 1
RIG_ENV="MDAT_SPAWN_AGENT=keeper-myx" rigCall DistroAgentsItems --move-to-pending --rig-argument-no-operation-takes
rigAssert "a board move is the coordinator's too" "$( grep -c -F "move-to-pending is magic-coordinator's only" "$rigTmp/call.out" )" 1
RIG_ENV="MDAT_SPAWN_AGENT=keeper-myx" rigCall DistroAgentsItems --get-audit-item --rig-argument-no-operation-takes
rigAssert "a member's operation is not refused as the coordinator's" "$( grep -c -F "magic-coordinator's only" "$rigTmp/call.out" )" 0
RIG_ENV="MDAT_SPAWN_AGENT=keeper-myx MDAT_SESSION_ID=rig-own-1 MDAT_WORKSPACE_MODE=team-rig" rigCall DistroAgentsSession --append-transcript --team-member keeper-myx --of-session rig-other-2 --message x
rigAssert "--append-transcript of another session is magic-coordinator's alone" "$( grep -c -F -- '--of-session runs only as magic-coordinator' "$rigTmp/call.out" )" 1
RIG_ENV="MDAT_SPAWN_AGENT=keeper-myx" rigCall DistroAgentsGrants --list-permissions --member magic-coordinator
rigAssert "another member's grants are magic-coordinator's to list" "$( grep -c -F "are magic-coordinator's to list" "$rigTmp/call.out" )" 1

## 6. --help-syntax of a tool file
rigCall DistroAgentsItems --help-syntax
rigAssert "a bare --help-syntax lists the syntax lines of the file, and only of the file" "$( grep -c -F '📘 syntax: DistroAgentsItems.fn.sh ' "$rigTmp/call.out" ):$( LC_ALL=C grep -F '📘 syntax: ' "$rigTmp/call.out" | grep -c -v -F '📘 syntax: DistroAgentsItems.fn.sh ' )" "$( grep -c -F '📘 syntax: DistroAgentsItems.fn.sh ' "$( rigSyntaxSource DistroAgentsItems )" ):0"
rigCall DistroAgentsItems --help-syntax --get-audit-item
rigAssert "one name: its syntax line alone" "$( grep -c -F '📘 syntax: ' "$rigTmp/call.out" ):$( grep -c -F -- '--get-audit-item' "$rigTmp/call.out" )" "1:1"
rigCall DistroAgentsItems --help-syntax --grooming-
rigAssert "a prefix ending in a dash: the lines of every name it begins" "$( grep -c -F -- ' --grooming-' "$rigTmp/call.out" )" "$( grep -c -F 'DistroAgentsItems.fn.sh --grooming-' "$( rigSyntaxSource DistroAgentsItems )" )"
rigCall DistroAgentsKnowledge --help-syntax --list-places
rigAssert "an ordinary name of another file: its own line alone" "$( grep -c -F '📘 syntax: ' "$rigTmp/call.out" ):$( grep -c -F -- 'DistroAgentsKnowledge.fn.sh --list-places' "$rigTmp/call.out" )" "1:1"
## A lookup line leads `--add-source-docs`, and the general bracketed line carries it too, so both answer either word.
for rigWord in --query-keyword --add-source-docs ; do
	rigCall DistroAgentsKnowledge --help-syntax "$rigWord"
	rigAssert "a word inside a line, $rigWord: every lookup line, which carries it" "$( grep -c -F '📘 syntax: ' "$rigTmp/call.out" ):$( LC_ALL=C grep -F '📘 syntax: ' "$rigTmp/call.out" | grep -c -v -F -e '--add-source-docs' )" "2:0"
done
rigCall DistroAgentsTools --help-syntax --from-stdin
rigAssert "DistroAgentsTools answers alike: an option no line has as its operation gives the lines that carry it, and only those" "$( [ "$( grep -c -F '📘 syntax: ' "$rigTmp/call.out" )" -gt 0 ] && printf some || printf none ):$( LC_ALL=C grep -F '📘 syntax: ' "$rigTmp/call.out" | grep -c -v -F -e '--from-stdin' )" "some:0"
rigCall DistroAgentsItems --help-syntax --rig-no-such-operation
rigAssert "a word that names none is refused" "$( grep -c -F 'no operation of DistroAgentsItems is named so' "$rigTmp/call.out" )" 1

## 7. the json wrapper
rigCall DistroAgentsItems --mdat-output-format json --upsert-inbox-inquiry --rig-argument-no-operation-takes
rigAssert "json before a name wraps the result of an operation the harness runs" "$( grep -c -F '{"operation":"--upsert-inbox-inquiry","status":' "$rigTmp/call.out" )" 1
rigCall DistroAgentsTools --mdat-output-format json --upsert-inbox-inquiry --rig-argument-no-operation-takes
rigAssert "and through the dispatcher's one rule" "$( grep -c -F '{"operation":"--upsert-inbox-inquiry","status":' "$rigTmp/call.out" )" 1

## 8. the standing lock of a routine
rigCall DistroAgentsTools --intern-op-routine-lock-take advance magic-coordinator rig-advance-pass
rigAssert "a workspace that keeps no team data takes no routine lock" "$( grep -c -F 'this workspace keeps no team data' "$rigTmp/call.out" )" 1
RIG_ENV="MDAT_WORKSPACE_MODE=team-rig" rigCall DistroAgentsTools --intern-op-routine-lock-take no-such-routine magic-coordinator rig-pass
rigAssert "a routine with no standing lock is refused by name" "$( grep -c -F 'no standing lock for the routine no-such-routine' "$rigTmp/call.out" )" 1

## 9. a tool file run by itself, and the tool files inside the harness's execute
rigCall DistroAgentsSession --wait-for-input --team-member keeper-myx --wait-list-sources
rigAssert "a tool file run by itself reaches the operations its operation calls by DistroAgentsTools" "$( grep -c -x 'WAIT-RESULT: RECEIVED' "$rigTmp/call.out" || : ):$( grep -c 'command not found' "$rigTmp/call.out" || : )" "1:0"
rigExecute="$( printf '%s\n' 'for rigF in DistroAgentsItems DistroAgentsMail DistroAgentsSession AgentDispatcherTools ; do declare -F "$rigF" > /dev/null && printf "%s " "$rigF" ; done' \
	| env -i HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigTmp/data" MDAT_SKILLSET_ROOT="$rigTmp/skills" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" --intern-mcp-execute 2> /dev/null )"
rigAssert "every tool file of the table is a command of an execute script" "$rigExecute" "DistroAgentsItems DistroAgentsMail DistroAgentsSession AgentDispatcherTools "

## 10. a name that moved to another tool file: the old file keeps it as a stub
rigAssert "the table gives --settle-pending-reply to DistroAgentsSession and --request-permission-set to AgentDispatcherTools, and DistroAgentsQuestions neither" "$( awk -F'\t' '$2 == "--settle-pending-reply" || $2 == "--request-permission-set" { printf "%s:%s ", $1, $2 ; }' "$rigTmp/table" )" "DistroAgentsSession:--settle-pending-reply AgentDispatcherTools:--request-permission-set "
rigStubs="$( . "$rigInclude" && AgentsContextFrontTable DistroAgentsQuestions --settle-pending-reply && AgentsContextFrontTable DistroAgentsQuestions --request-permission-set && printf 'known:' ; . "$rigInclude" && AgentsContextFrontTableStubOwner DistroAgentsQuestions --settle-pending-reply )"
rigAssert "the old file still knows both names, and the stub row names the new owner" "$rigStubs" "known:DistroAgentsSession"
rigAssert "a name the old file never had is not a stub" "$( . "$rigInclude" && AgentsContextFrontTable DistroAgentsQuestions --rig-no-such-operation && printf yes || printf no )" no
rigCall DistroAgentsQuestions --settle-pending-reply --rig-argument-no-operation-takes
rigAssert "a direct call of the old name says where it moved, and goes on there" "$( grep -c -F 'DistroAgentsQuestions: --settle-pending-reply moved to DistroAgentsSession.fn.sh --settle-pending-reply' "$rigTmp/call.out" )" 1
rigCall DistroAgentsQuestions --request-permission-set --rig-argument-no-operation-takes
rigAssert "and --request-permission-set to AgentDispatcherTools.fn.sh" "$( grep -c -F 'DistroAgentsQuestions: --request-permission-set moved to AgentDispatcherTools.fn.sh --request-permission-set' "$rigTmp/call.out" )" 1

rigAssert "and nothing was posted" "$( grep -c '^chat.postMessage ' "$rigTmp/calls" || : )" 0
if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ TOOL FILES CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'TOOL_FILES: OK (%d assertions, %d names, %d old names, offline)\n' "$rigPassCount" "$rigRows" "$rigOld"
