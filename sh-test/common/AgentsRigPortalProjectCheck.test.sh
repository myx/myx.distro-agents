#!/usr/bin/env bash
## AgentsRigPortalProjectCheck -- a limited project waits in the inbox of the Hub, and the owner of the rig reads and approves it there. Run on a scratch workspace with a limited project and a trusted one. Held:
##   1. the entry stands for tier-owner alone, while the project waits or has changed, and a read of the projects that fails is a failed read of the rig
##   2. what the owner reads of it, and nobody else
##   3. the tier of the signed-in person decides, and not the account the Hub runs under, here that of the human-owner; the digest shown is the one approved
##   4. the list of the projects, and an approval taken back
## Offline; only the rig’s own trees are written.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" ] || rigRefuse "the tool program is not at the origin this workspace resolves"
. "$rigPackage/sh-test/check-fixtures/rig-distro-workspace.include.sh" || exit 1
rigTmp="$( rigDistroTmp AgentsRigPortalProjectCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	[ $# = 3 ] || rigRefuse "an assertion of $# words: $1"
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigPath="$( rigDistroPath )" || rigRefuse "no myx.common on PATH, which the source scan needs"
rigPython="$( PATH="$rigPath" command -v python3 )" || rigRefuse "this machine has no python3"
rigWs="$rigTmp/ws"
rigDistroWorkspace "$rigWs" farm || rigRefuse "the scratch workspace could not be made"
mkdir -p "$rigTmp/home" "$rigTmp/data" "$rigTmp/bin" "$rigWs/.local/agents/members/keeper-x" "$rigWs/.local/temp" || exit 1
## a python3 that makes no digest while the file `no-digest` is there
printf '#!/bin/sh\ncase "$*" in *AgentsContactsProjectDigest.py*) [ ! -e "%s" ] || exit 1 ;; esac\nexec "%s" "$@"\n' "$rigTmp/no-digest" "$rigPython" > "$rigTmp/bin/python3" && chmod +x "$rigTmp/bin/python3" || exit 1
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\nMDAT_ACCESS_PROJECTS=farm/web-trust\n' "$( id -un )" > "$rigWs/.local/.agents/magic-team.agent.env"
printf '%s\n' '---' 'name: keeper-x' 'description: rig member' '---' > "$rigWs/.local/agents/members/keeper-x/SKILL.md"
printf 'rig\n' > "$rigWs/.local/agents/members/keeper-x/keeper-x.basic.md"
for rigProject in lim trust ; do
	rigDistroProject "$rigWs" farm "web-$rigProject" "Declares: magic-team:access:data/access.list magic-team:part:$rigProject:data/portal"$'\n' && mkdir -p "$rigWs/source/farm/web-$rigProject/data/portal" || rigRefuse "the project web-$rigProject could not be made"
	printf 'feature\t%s-see\ttier-client\ttier-admin\tSee "it"\tSees\nrole:%s-hand\tprovides\tfeature:%s-see\n' "$rigProject" "$rigProject" "$rigProject" > "$rigWs/source/farm/web-$rigProject/data/access.list"
	printf 'part\tThe part\tline\ncall\tadd\twrite\t%s-see\nabout\tadd\tAdd one\n' "$rigProject" > "$rigWs/source/farm/web-$rigProject/data/portal/part.list"
	printf 'echo "{}"\n' > "$rigWs/source/farm/web-$rigProject/data/portal/part.sh"
done
cd "$rigWs" || exit 1
rigEnv=( env -i MDAT_SCHEDULE_THREAD=off MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:$rigPath" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" )
rigRecord(){ ## the operation, its words...
	"${rigEnv[@]}" MDAT_RIG_CALL_MEMBER=keeper-x bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" "$@" > "$rigTmp/contacts.out" 2>&1 || rigRefuse "$1 failed: $( < "$rigTmp/contacts.out" )"
}
rigRecord --collect-organisation --id acme --name "Acme Works"
for rigPerson in boss:tier-owner amy:tier-admin hal:tier-client ; do
	rigRecord --collect-contact --id "${rigPerson%%:*}" --name "${rigPerson%%:*}" --organisation acme --tier "${rigPerson#*:}" --reached-by keeper-x
done
rigPick(){ ## a Python expression over `frame`, the JSON on stdin: its value as text
	"$rigPython" -I -B -c 'import json, sys ; frame = json.load(sys.stdin) ; print(eval(sys.argv[1]), end="")' "$1" 2>&1
}
rigInbox(){ ## the entries of a project in the model: account, name, note
	"${rigEnv[@]}" bash "$rigPackage/sh-lib/rig/AgentsRigPortalModel.sh" 2> "$rigTmp/model.err" < /dev/null | rigPick '" ".join("/".join((row["id"], row["account"], row["name"], row["note"])) for row in frame["inbox"] if row["kind"] == "project") or "none"'
}
rigTool(){ ## command, account, tier the frame says, the arguments: the answer
	"${rigEnv[@]}" bash "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" "$1" 2> "$rigTmp/tool.err" <<< "{\"person\":{\"account\":\"$2\",\"name\":\"$2\",\"tier\":\"$3\"},\"role\":\"\",\"keywordRole\":\"\",\"arguments\":$4}"
}
rigRefused(){ ## command, account, tier, arguments: the status, and the reason of a refusal
	local refusedStatus=0
	rigTool "$@" > /dev/null || refusedStatus=$?
	[ "$refusedStatus" = 0 ] && printf 0 || printf '%s %s' "$refusedStatus" "$( tail -1 "$rigTmp/tool.err" )"
}
rigRows='" ".join(" ".join((row["mark"], *row["row"])) + "|" for row in frame["arguments"]["rows"])'

echo "-- 1. the entry in the inbox --"
rigWaits="project:farm:web-lim/boss/farm/web-lim/waiting"
rigAssert "a project that waits stands in the inbox of the owner alone, and a trusted one in none" "$( rigInbox )" "$rigWaits"
touch "$rigTmp/no-digest"
rigAssert "where the projects cannot be read the rig is not read, and it is said" "$( "${rigEnv[@]}" bash "$rigPackage/sh-lib/rig/AgentsRigPortalModel.sh" 2> "$rigTmp/model.err" < /dev/null ; echo "$?" ) $( grep -c 'the rig could not be read' "$rigTmp/model.err" )" "2 1"
rm "$rigTmp/no-digest"

echo "-- 2. what is read of it --"
rigRead="$( rigTool project-read boss tier-owner '{"project":"farm/web-lim"}' )"
rigDigest="$( rigPick 'frame["arguments"]["digest"]' <<< "$rigRead" )"
rigAssert "the owner reads its state and the digest of its files" "$( rigPick 'frame["command"], frame["arguments"]["project"], frame["arguments"]["state"], len(frame["arguments"]["digest"]), frame["arguments"]["fault"]' <<< "$rigRead" )" "('project', 'farm/web-lim', 'waiting', 64, '')"
rigAssert "and what it declares, all of it new" "$( rigPick "$rigRows" <<< "$rigRead" )" 'new feature lim-see tier-client tier-admin See "it" Sees| new role lim-hand provides feature:lim-see| new part lim The part | new call lim add write lim-see Add one|'
rigAssert "an admin reads nothing, whatever tier the frame says" "$( rigRefused project-read amy tier-owner '{"project":"farm/web-lim"}' )" "1 the approval of a project is for the owner of the rig"
rigAssert "a trusted project is none to approve" "$( rigRefused project-read boss tier-owner '{"project":"farm/web-trust"}' )" "1 no such project waits for an approval"
rigAssert "nor is one nobody has" "$( rigRefused project-read boss tier-owner '{"project":"farm/none"}' )" "1 no such project waits for an approval"

echo "-- 3. the approval --"
rigApproval="{\"project\":\"farm/web-lim\",\"digest\":\"$rigDigest\"}"
for rigPerson in amy hal ; do
	rigAssert "$rigPerson approves nothing, though the account of the Hub is that of the human-owner" "$( rigRefused project-approve "$rigPerson" tier-owner "$rigApproval" ) $( rigInbox )" "1 the approval of a project is for the owner of the rig $rigWaits"
done
## bash 3.2 expands the braces of a JSON text written inside a quoted substitution, so it stands in a variable
rigOther="{\"project\":\"farm/web-lim\",\"digest\":\"${rigDigest%?}x\"}"
rigAssert "another digest than that of the files now is refused" "$( rigRefused project-approve boss tier-owner "$rigOther" ) $( rigInbox )" "1 the files of the project changed since you read them $rigWaits"
rigAssert "the owner approves, and the entry is gone" "$( rigRefused project-approve boss tier-owner "$rigApproval" ) $( rigInbox )" "0 none"
rigAssert "the record names the person" "$( cut -f 1,3 "$rigTmp/data/contacts/access-projects.list" | tr '\t' ' ' )" "farm/web-lim contact:boss"
printf 'echo "{ }"\n' > "$rigWs/source/farm/web-lim/data/portal/part.sh"
rigAssert "a program changed: the entry is back, and says so" "$( rigInbox )" "${rigWaits%waiting}changed"
rigAssert "every row of it is kept" "$( rigTool project-read boss tier-owner '{"project":"farm/web-lim"}' | rigPick 'frame["arguments"]["state"], {row["mark"] for row in frame["arguments"]["rows"]}' )" "('changed', {'kept'})"

echo "-- 4. the list, and an approval taken back --"
rigAssert "the owner lists the limited projects" "$( rigTool project-read boss tier-owner '{}' | rigPick 'frame["command"], [(row["project"], row["state"], row["who"], len(row["when"]) > 9) for row in frame["arguments"]["items"]]' )" "('projects', [('farm/web-lim', 'changed', 'contact:boss', True)])"
rigAssert "an admin takes no approval back" "$( rigRefused project-drop amy tier-owner '{"project":"farm/web-lim"}' )" "1 the approval of a project is for the owner of the rig"
rigAssert "the owner does, and it waits again" "$( rigRefused project-drop boss tier-owner '{"project":"farm/web-lim"}' ) $( rigInbox )" "0 $rigWaits"
rigAssert "one that is not there cannot be taken back" "$( rigRefused project-drop boss tier-owner '{"project":"farm/web-lim"}' )" "1 there is no approval of that project"

printf 'AgentsRigPortalProjectCheck: %s passed, %s failed\n' "$rigPasses" "$rigFails"
[ "$rigFails" = 0 ]
