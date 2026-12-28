#!/usr/bin/env bash
## Behavioural check: the librarian's standing write on the skills of the team this machine holds (AgentsToolsGrantsMemberSkills, AgentsTools.Grants.decl.include). magic-librarian may edit every .md file of a team member's skill of the machine's skills folder in HOME, where that skill is machine-local (a real folder there) or a link there into the source tree of the workspace it runs from, and it is never asked for these files one by one: each Edit or Write there is held, shown to the human-owner and applied when he approves (AgentsTools.InternOpChange.exec.include; AgentsChangeApprovalCheck.test.sh proves the holding itself), and a read is admitted as any read.
## Which files it covers is what this check proves: a covered call is held, never refused and never applied here, decided on the real file (the same file reached through the HOME link, through .local/agents/members or by its path under source gets the same answer); only .md files, only a member's skill, never the reference-only identity record; a skill linked into another workspace's source, a link out of this one's and every other member are asked as today; the folders are resolved by the grants index builder once and a call is checked against its rows, so a skill added or relinked later is seen at the next call, and a machine whose HOME holds .agents/skills only works the same; a call decided by this standing access is told from every other (agentsGrantsCheckFrom ending `:skillset`, rc 4 for an Edit or Write held for approval ahead of every standing row, a read admitted).
## Proved through the real paths: served Edit, Write and Read calls decided by the harness gate, what the member holds (`--intern-op-permission-holds`), the grant read, and the session index (the native client's hook, which answers nothing for a call that is held). Offline: HOME, the workspaces and the team data are this rig's own; a Slack-shaped fake curl is first on PATH, which takes the prompt of a held change, and no request leaves the box.
set -u
## Brace expansion splits the JSON a call carries inside "$( … )", on bash 3.2.
set +B
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
for rigHarness in "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsUniversalHarness.sh ; do break ; done
for rigHook in "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/allow-granted-native-tool.sh ; do break ; done
for rigFile in "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.Grants.decl.include ; do break ; done

for rigFile in "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "$rigHarness" "$rigHook" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/change-approval.curl.stub.sh" "$rigFile" ; do
	[ -f "$rigFile" ] || { echo "⛔ ERROR: not found at the origin this workspace resolves: $rigFile -- refusing to report a result" >&2 ; exit 1 ; }
done
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
## The rig lies under .local/temp, never under .local/agents/scratch/, whose workspaces the places root list drops, so its workspaces would hold no skillset row.
rigTurn="$( rigTempDir AgentsLibrarianSkillsCheck )" || exit 1
rm -rf -- "$rigTurn"
rigTmp="$( mktemp -d "${MMDAPP%/}/.local/temp/agents-librarian-skills-check.XXXXXX" )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$#" = 3 ] && [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
mkdir -p "$rigTmp/bin" "$rigTmp/slack"
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/change-approval.curl.stub.sh" "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl" || { echo "⛔ ERROR: could not install the fake curl -- refusing to report a result" >&2 ; exit 1 ; }

## The machine: ws-main, the workspace the librarian runs from, and ws-other beside it, each holding members' skills in its source; HOME holds the machine's skills folder.
rigHome="$rigTmp/home"
rigMain="$rigTmp/ws-main"
rigData="$rigTmp/data"
rigSkills="$rigHome/.claude/skills"
rigHere="$rigMain/source/rig/rig-proj/skillset"
rigThere="$rigTmp/ws-other/source/rig/rig-proj/skillset"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigOwnerWs="$rigTmp/ws" rigOwnerData="$rigData" rigOwnerHome="$rigHome" rigOwnerSkills="$rigSkills"
mkdir -p "$rigSkills" "$rigHere" "$rigThere" "$rigMain/.local/agents/members" "$rigMain/.local/.agents" "$rigMain/source/rig/rig-proj/not-a-skillset/keeper-here"
## The team bot and the human-owner's account: who shows a held change, and to whom.
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigMain/.local/.agents/magic-team.agent.env"
## A member's skill: its SKILL.md, its own <name>.basic.md, an .md file at its top and one deeper, and a file that is no .md.
rigSkill(){ ## folder, name, status line (may be empty)
	mkdir -p "$1/reference" "$1/resources"
	printf -- '---\nname: %s\ndescription: rig member\n%s---\n' "$2" "${3:+$3
}" > "$1/SKILL.md"
	printf 'rig\n' > "$1/$2.basic.md"
	printf 'rig-seed armed\n' > "$1/$2.armed.md"
	printf 'rig-seed notes\n' > "$1/reference/notes.md"
	printf 'rig-seed mark\n' > "$1/resources/mark.txt"
}
for rigName in magic-librarian magic-tester keeper-here ; do
	rigSkill "$rigHere/$rigName" "$rigName" ""
	ln -s "$rigHere/$rigName" "$rigSkills/$rigName"
	ln -s "$rigHere/$rigName" "$rigMain/.local/agents/members/$rigName"
done
## Its own folder is the librarian's already, every file of it, as every acting member's is.
printf 'magic-librarian:ws-main:member:Edit(/%s/magic-librarian/**)\n' "$rigHere" > "$rigMain/.local/agents/permissions.registry"
rigSkill "$rigHere/human-owner" human-owner "status: reference-only"
ln -s "$rigHere/human-owner" "$rigSkills/human-owner"
ln -s "$rigHere/human-owner" "$rigMain/.local/agents/members/human-owner"
## A skill of another workspace, linked from HOME into that workspace's source; and one whose HOME link names a folder under this workspace's source that is itself a link out of it.
rigSkill "$rigThere/keeper-other" keeper-other ""
ln -s "$rigThere/keeper-other" "$rigSkills/keeper-other"
rigSkill "$rigThere/keeper-out" keeper-out ""
ln -s "$rigThere/keeper-out" "$rigHere/keeper-out"
ln -s "$rigHere/keeper-out" "$rigSkills/keeper-out"
## A machine-local skill: a real folder of the HOME skills folder. And a real folder there that is no member's.
rigSkill "$rigSkills/keeper-local" keeper-local ""
mkdir -p "$rigSkills/vendor-skill"
printf -- '---\nname: vendor-skill\ndescription: rig-seed, not a member\n---\n' > "$rigSkills/vendor-skill/SKILL.md"
## Files that are no member's skill: an .md elsewhere in source, one in a skillset folder no member holds, one under a folder whose path only holds the word.
printf 'rig-seed notes\n' > "$rigMain/source/rig/rig-proj/notes.md"
mkdir -p "$rigHere/draft"
printf 'rig-seed draft\n' > "$rigHere/draft/draft.md"
printf 'rig-seed word\n' > "$rigMain/source/rig/rig-proj/not-a-skillset/keeper-here/x.md"

rigRunHome="$rigHome"
## One served call as one member's run, as the MCP server makes it; its output in call.out. Every call asks for its own answer with `sync`: past the tool's window (AgentsHarnessToolWindow.decl.include) the harness returns a handle instead, and a held or refused call's decision is in the answer the tool itself gives.
rigCall(){ ## member, session, tool, argument object
	( cd "$rigMain" && printf '%s' "$4" | env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigRunHome" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigMain" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" MDAT_SPAWN_AGENT="$1" MDAT_SPAWN_SESSION_ID="$2" \
		RIG_SCENARIO="$rigTmp/slack" RIG_CURL_LOG="$rigTmp/slack/curl.log" \
		bash "$rigHarness" --intern-tool "$3" ) > "$rigTmp/call.out" 2> "$rigTmp/call.err"
}
## What the last served call came to: `refused` by a gate, `held` for approval, else the word given when its output holds the text given.
rigCame(){ ## word, text
	case "$( < "$rigTmp/call.out" )" in
		*'not in the allowed access-root set'*|*'not in the allowed write-root set'*) printf 'refused' ;;
		'HELD: this change to '*' is held for the approval of the human-owner, and nothing is written yet.'*) printf 'held' ;;
		*"$2"*) printf '%s' "$1" ;;
		*) printf 'other:%s' "$( LC_ALL=C sed -n 1p "$rigTmp/call.out" )" ;;
	esac
}
## One operation of the tooling in ws-main, clean env; stdout in out.
rigOp(){ ## op and arguments...
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigRunHome" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigMain" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_DATA_ROOT="$rigData" RIG_TMP="$rigTmp" bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$HOME" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$0" "$@"
		' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "$@" > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null
}
rigHolds(){ ## member, tool, path -- the HOLDS or NOT-HOLDS line
	rigOp --intern-op-permission-holds "$1" "$2" "$3" --session-id "s-$1"
	LC_ALL=C grep -m 1 -E '^(HOLDS|NOT-HOLDS)' "$rigTmp/out"
}
rigGrantRead(){ ## member, tool, path -- what grants that call, as its GRANT line says it, or empty
	rigOp --intern-op-permission-grant-read "$1" --session-id "s-$1" --tool "$2" --target "$3"
	sed -n '/^GRANT: /{s///p;q;}' "$rigTmp/out"
}
## The native client's PreToolUse hook asked about an Edit, as one member's run, deciding by the session index alone: `allow <what admitted it>`, `none` when no row does, else `deny`.
rigHookEdit(){ ## member, path
	printf '{"session_id":"s-%s","cwd":"%s","hook_event_name":"PreToolUse","tool_name":"Edit","tool_input":{"file_path":"%s","old_string":"a","new_string":"b"}}' "$1" "$rigMain" "$2" > "$rigTmp/hook.in"
	local hookOut="$( env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigRunHome" PATH=/usr/bin:/bin:/usr/sbin:/sbin MMDAPP="$rigMain" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDAT_SPAWN_AGENT="$1" MDAT_SPAWN_SESSION_ID="s-$1" bash "$rigHook" < "$rigTmp/hook.in" 2> "$rigTmp/hook.err" )"
	case "$hookOut" in
		'') printf 'none' ;;
		*'"permissionDecision": "allow"'*) printf 'allow %s' "$( printf '%s\n' "$hookOut" | LC_ALL=C sed -n "s/.*\"permissionDecisionReason\": \"granted to $1: \\(.*\\)\"\$/\\1/p" )" ;;
		*) printf 'deny' ;;
	esac
}
## The check itself, as the harness gate and the hook call it: its rc, what admitted the call, the origin of that row, and whether it is the librarian's standing write on a skill file.
rigCheck(){ ## member, tool, path
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigRunHome" PATH=/usr/bin:/bin:/usr/sbin:/sbin MMDAPP="$rigMain" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" RIG_MEMBER="$1" RIG_TOOL="$2" RIG_PATH="$3" bash -c '
		. "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.Grants.decl.include || exit 97
		AgentsToolsGrantsSessionEnsure "$MMDAPP" "$RIG_MEMBER" "s-$RIG_MEMBER" "" "" "$MDLT_ORIGIN/myx/myx.distro-agents/skillset" || exit 96
		checkRc=0 ; checkSkill=no
		AgentsToolsGrantsSessionCheck "$RIG_TOOL" "$RIG_PATH" "s-$RIG_MEMBER" "$MMDAPP" || checkRc=$?
		case "$agentsGrantsCheckFrom" in ?*:skillset) checkSkill=yes ;; esac
		printf "%s|%s|%s|%s" "$checkRc" "$agentsGrantsCheckLayer" "$agentsGrantsCheckFrom" "$checkSkill"
	' 2> "$rigTmp/check.err"
}
## The folders whose .md files the grants index gives the librarian to write by approval, sorted, the rig tree written T, a `;` after each.
rigRows(){
	LC_ALL=C awk -F'\t' '$1 == "magic-librarian" && $2 == "approve" && $3 ~ /\/\*\*\.md$/ { print substr( $3, 1, length( $3 ) - 6 ) ; }' "$rigMain/.local/agents/grants.index" 2> /dev/null \
		| LC_ALL=C sed "s|$rigTmp|T|" | LC_ALL=C sort | LC_ALL=C tr '\n' ';'
}

echo "-- a skill the machine links into this workspace's source: its .md files, by any path --"
rigFile="keeper-here/keeper-here.armed.md"
rigAssert "the Edit is held for approval, by its path under source" "$( rigCall magic-librarian "s-magic-librarian" Edit "{\"file_path\":\"$rigHere/$rigFile\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\",\"sync\":true}" ; rigCame edited 'OK: replaced' )" held
rigAssert "through the HOME link"                             "$( rigCall magic-librarian "s-magic-librarian" Edit "{\"file_path\":\"$rigSkills/$rigFile\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\",\"sync\":true}" ; rigCame edited 'OK: replaced' )" held
rigAssert "through the workspace's member link, a file deeper in the skill" "$( rigCall magic-librarian "s-magic-librarian" Edit "{\"file_path\":\"$rigMain/.local/agents/members/keeper-here/reference/notes.md\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\",\"sync\":true}" ; rigCame edited 'OK: replaced' )" held
rigAssert "a new .md file there is held too, through the link, and not written" "$( rigCall magic-librarian "s-magic-librarian" Write "{\"file_path\":\"$rigSkills/keeper-here/new-note.md\",\"content\":\"rig-seed written\\n\",\"sync\":true}" ; rigCame wrote 'OK: wrote' ):$( [ -e "$rigHere/keeper-here/new-note.md" ] && printf there || printf none )" "held:none"
rigAssert "nothing is applied before he approves: the files are as they were" "$( < "$rigHere/$rigFile" ):$( < "$rigHere/keeper-here/reference/notes.md" )" "rig-seed armed:rig-seed notes"
rigAssert "reading follows from editing"                      "$( rigCall magic-librarian "s-magic-librarian" Read "{\"file_path\":\"$rigSkills/$rigFile\",\"sync\":true}" ; rigCame read rig-seed )" read
rigAssert "it is the librarian's standing access by approval: never asked for and never refused, read as its own, and not held to pass on" \
	"$( rigHolds magic-librarian Edit "$rigHere/$rigFile" )|$( rigGrantRead magic-librarian Edit "$rigHere/$rigFile" )|$( rigHolds magic-librarian Read "$rigHere/$rigFile" )|$( grep -c 'REFUSAL-ID' "$rigTmp/call.out" )" "NOT-HOLDS||HOLDS standing|0"
rigAssert "the session index admits no write of it at once, by the link or by the real path: the native client's call goes on to be held" "$( rigHookEdit magic-librarian "$rigSkills/$rigFile" )|$( rigHookEdit magic-librarian "$rigHere/$rigFile" )" "none|none"
rigAssert "the index builder prepared the folders: the acting members linked here, and the machine-local one" "$( rigRows )" "T/home/.claude/skills/keeper-local;T/ws-main/source/rig/rig-proj/skillset/keeper-here;T/ws-main/source/rig/rig-proj/skillset/magic-librarian;T/ws-main/source/rig/rig-proj/skillset/magic-tester;"

echo "-- a machine-local skill: a real folder of the HOME skills folder --"
rigAssert "its .md file is held for approval, and so is a new one" "$( rigCall magic-librarian "s-magic-librarian" Edit "{\"file_path\":\"$rigSkills/keeper-local/keeper-local.armed.md\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\",\"sync\":true}" ; rigCame edited 'OK: replaced' ):$( rigCall magic-librarian "s-magic-librarian" Write "{\"file_path\":\"$rigSkills/keeper-local/reference/new.md\",\"content\":\"rig-seed written\\n\",\"sync\":true}" ; rigCame wrote 'OK: wrote' )" held:held
rigAssert "its standing access by approval, read as its own"  "$( rigHolds magic-librarian Write "$rigSkills/keeper-local/reference/new.md" )|$( rigHolds magic-librarian Read "$rigSkills/keeper-local/keeper-local.armed.md" )" "NOT-HOLDS|HOLDS standing"

echo "-- only .md files, only a member's skill, never the identity record --"
rigAssert "a file there that is no .md is refused, linked or machine-local" "$( rigCall magic-librarian "s-magic-librarian" Edit "{\"file_path\":\"$rigHere/keeper-here/resources/mark.txt\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\",\"sync\":true}" ; rigCame edited 'OK: replaced' ):$( rigCall magic-librarian "s-magic-librarian" Write "{\"file_path\":\"$rigSkills/keeper-here/tool.sh\",\"content\":\"rig-seed written\\n\",\"sync\":true}" ; rigCame wrote 'OK: wrote' ):$( rigCall magic-librarian "s-magic-librarian" Edit "{\"file_path\":\"$rigSkills/keeper-local/resources/mark.txt\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\",\"sync\":true}" ; rigCame edited 'OK: replaced' )" refused:refused:refused
rigAssert "an .md elsewhere in the source tree is refused"    "$( rigCall magic-librarian "s-magic-librarian" Edit "{\"file_path\":\"$rigMain/source/rig/rig-proj/notes.md\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\",\"sync\":true}" ; rigCame edited 'OK: replaced' )" refused
rigAssert "an .md in a skillset folder no member holds"       "$( rigCall magic-librarian "s-magic-librarian" Edit "{\"file_path\":\"$rigHere/draft/draft.md\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\",\"sync\":true}" ; rigCame edited 'OK: replaced' )" refused
rigAssert "an .md whose path only holds the word"             "$( rigCall magic-librarian "s-magic-librarian" Edit "{\"file_path\":\"$rigMain/source/rig/rig-proj/not-a-skillset/keeper-here/x.md\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\",\"sync\":true}" ; rigCame edited 'OK: replaced' )" refused
rigAssert "a real folder in HOME that is no member's skill"   "$( rigCall magic-librarian "s-magic-librarian" Edit "{\"file_path\":\"$rigSkills/vendor-skill/SKILL.md\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\",\"sync\":true}" ; rigCame edited 'OK: replaced' )" refused
rigAssert "the reference-only identity record, by its path and by the link" "$( rigCall magic-librarian "s-magic-librarian" Write "{\"file_path\":\"$rigHere/human-owner/human-owner.armed.md\",\"content\":\"rig-seed written\\n\",\"sync\":true}" ; rigCame wrote 'OK: wrote' ):$( rigCall magic-librarian "s-magic-librarian" Write "{\"file_path\":\"$rigSkills/human-owner/human-owner.armed.md\",\"content\":\"rig-seed written\\n\",\"sync\":true}" ; rigCame wrote 'OK: wrote' )" refused:refused

echo "-- a skill linked into another workspace's source is asked as today --"
rigAssert "by its real path and through the HOME link: refused" "$( rigCall magic-librarian "s-magic-librarian" Edit "{\"file_path\":\"$rigThere/keeper-other/keeper-other.armed.md\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\",\"sync\":true}" ; rigCame edited 'OK: replaced' ):$( rigCall magic-librarian "s-magic-librarian" Edit "{\"file_path\":\"$rigSkills/keeper-other/keeper-other.armed.md\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\",\"sync\":true}" ; rigCame edited 'OK: replaced' )" refused:refused
rigAssert "it is not held, and the refusal is recorded to ask by" "$( rigHolds magic-librarian Edit "$rigThere/keeper-other/keeper-other.armed.md" ):$( grep -c '^REFUSAL-ID: refusal-' "$rigTmp/call.out" )" "NOT-HOLDS:1"
rigAssert "a HOME link to a folder under this source that is itself a link out of it: the real file decides" \
	"$( rigCall magic-librarian "s-magic-librarian" Edit "{\"file_path\":\"$rigSkills/keeper-out/keeper-out.armed.md\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\",\"sync\":true}" ; rigCame edited 'OK: replaced' ):$( rigCall magic-librarian "s-magic-librarian" Edit "{\"file_path\":\"$rigHere/keeper-out/keeper-out.armed.md\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\",\"sync\":true}" ; rigCame edited 'OK: replaced' ):$( rigCall magic-librarian "s-magic-librarian" Edit "{\"file_path\":\"$rigThere/keeper-out/keeper-out.armed.md\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\",\"sync\":true}" ; rigCame edited 'OK: replaced' )" refused:refused:refused

echo "-- any other member on the same files is refused as today --"
rigAssert "the linked skill, by its path and by the link; the machine-local one" "$( rigCall magic-tester "s-magic-tester" Edit "{\"file_path\":\"$rigHere/$rigFile\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\",\"sync\":true}" ; rigCame edited 'OK: replaced' ):$( rigCall magic-tester "s-magic-tester" Edit "{\"file_path\":\"$rigSkills/$rigFile\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\",\"sync\":true}" ; rigCame edited 'OK: replaced' ):$( rigCall magic-tester "s-magic-tester" Edit "{\"file_path\":\"$rigSkills/keeper-local/keeper-local.armed.md\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\",\"sync\":true}" ; rigCame edited 'OK: replaced' )" refused:refused:refused
rigAssert "nor does it hold them"                             "$( rigHolds magic-tester Edit "$rigHere/$rigFile" ):$( rigHookEdit magic-tester "$rigHere/$rigFile" )" "NOT-HOLDS:none"

echo "-- the machine changes: a skill added in HOME, and one relinked elsewhere --"
## A second on, so the HOME skills folder is newer than the grants index built before.
sleep 1
rigSkill "$rigSkills/keeper-late" keeper-late ""
rigAssert "a machine-local skill added since is the librarian's at its next call" "$( rigCall magic-librarian "s-magic-librarian" Edit "{\"file_path\":\"$rigSkills/keeper-late/keeper-late.armed.md\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\",\"sync\":true}" ; rigCame edited 'OK: replaced' )" held
sleep 1
rm -f "$rigSkills/keeper-here"
rigSkill "$rigThere/keeper-here" keeper-here ""
ln -s "$rigThere/keeper-here" "$rigSkills/keeper-here"
rigAssert "a skill the machine now links elsewhere is asked: its new target, and the folder it left" "$( rigCall magic-librarian "s-magic-librarian" Edit "{\"file_path\":\"$rigSkills/$rigFile\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\",\"sync\":true}" ; rigCame edited 'OK: replaced' ):$( rigCall magic-librarian "s-magic-librarian" Edit "{\"file_path\":\"$rigHere/$rigFile\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\",\"sync\":true}" ; rigCame edited 'OK: replaced' )" refused:refused

echo "-- a call decided by this standing access is told from every other --"
rigAssert "an Edit of a linked skill's .md: held for approval, origin skillset" "$( rigCheck magic-librarian Edit "$rigHere/magic-tester/magic-tester.armed.md" )" "4|approve standing|ws-main:skillset|yes"
rigAssert "of a machine-local skill's .md: the same"         "$( rigCheck magic-librarian Write "$rigSkills/keeper-local/reference/new.md" )" "4|approve standing|ws-main:skillset|yes"
rigAssert "of its own skill's .md too, though its own folder would admit it: no standing row comes ahead of the approval" "$( rigCheck magic-librarian Edit "$rigHere/magic-librarian/magic-librarian.armed.md" )" "4|approve standing|ws-main:skillset|yes"
rigAssert "and through the served tool: its own skill's .md is held, never written at once" "$( rigCall magic-librarian "s-magic-librarian" Edit "{\"file_path\":\"$rigHere/magic-librarian/magic-librarian.armed.md\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\",\"sync\":true}" ; rigCame edited 'OK: replaced' ):$( < "$rigHere/magic-librarian/magic-librarian.armed.md" )" "held:rig-seed armed"
rigAssert "a read of a skill's .md is admitted by the same standing access" "$( rigCheck magic-librarian Read "$rigHere/magic-tester/magic-tester.armed.md" )" "0|standing|ws-main:skillset|yes"
rigAssert "another file of its own folder is its own folder's, not this" "$( rigCheck magic-librarian Edit "$rigHere/magic-librarian/resources/mark.txt" )" "0|standing|ws-main:member|no"
rigAssert "the floor is the floor's"                           "$( rigCheck magic-librarian Write "$rigMain/.local/temp/x.txt" )" "0|floor|floor|no"
rigAssert "a call nothing admits has no origin"               "$( rigCheck magic-librarian Edit "$rigThere/keeper-other/keeper-other.armed.md" )|$( rigCheck magic-tester Edit "$rigHere/magic-tester/magic-tester.armed.md" )" "1|||no|1|||no"
## The session index holds the session's own rows alone (-v commonApart=1), so the origin of the librarian's standing rows is read in the grants index.
rigAssert "the grants index carries the origin of each row"    "$( for rigIndexFile in "$rigMain"/.local/agents/grants.index* ; do [ -f "$rigIndexFile" ] && awk -F'\t' '$1 == "magic-librarian" && $2 == "read" && $6 == "ws-main:skillset" { hitCount++ ; } END { print hitCount + 0 ; }' "$rigIndexFile" ; done )" 4

echo "-- a machine whose HOME holds .agents/skills only --"
rigRunHome="$rigTmp/home-agents"
rigSkill "$rigRunHome/.agents/skills/keeper-agents" keeper-agents ""
rigAssert "its machine-local skill is the librarian's"       "$( rigCall magic-librarian "s-magic-librarian" Edit "{\"file_path\":\"$rigRunHome/.agents/skills/keeper-agents/keeper-agents.armed.md\",\"old_string\":\"rig-seed\",\"new_string\":\"rig-seed edited\",\"sync\":true}" ; rigCame edited 'OK: replaced' ):$( rigRows )" "held:T/home-agents/.agents/skills/keeper-agents;"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ LIBRARIAN SKILLS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'LIBRARIAN_SKILLS: OK (%d assertions, offline, rig HOME only)\n' "$rigPassCount"
