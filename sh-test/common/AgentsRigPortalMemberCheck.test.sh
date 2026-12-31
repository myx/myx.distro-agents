#!/usr/bin/env bash
## AgentsRigPortalMemberCheck -- the page of a team member in the Hub: who it is, what it may touch and its files, and the text of one file. No setting, no folder it is set up in and no file outside its own is ever sent. On a scratch rig, offline.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" ] || rigRefuse "the tool program is not at the origin this workspace resolves"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigPortalMemberCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigSkills="$rigWs/.local/agents/members"
mkdir -p "$rigTmp/data/board" "$rigTmp/home/.agents/magic-team" "$rigWs/.local/.agents" "$rigSkills/magic-coordinator" "$rigSkills/keeper-x/reference" || exit 1
for rigName in magic-coordinator keeper-x ; do
	printf -- '---\nname: %s\nstatus: active\ninvocation_mode: auto\ndescription: Looks after the "farm" and its halls.\n---\n\n# %s\n' "$rigName" "$rigName" > "$rigSkills/$rigName/SKILL.md"
	printf -- '---\nmaintainers: rig\n---\n\n- **Domain**: the farm,\n  and the hall beside it\n- **Reports to**: the coordinator\n' > "$rigSkills/$rigName/$rigName.basic.md"
	printf '# rig armed\n' > "$rigSkills/$rigName/$rigName.armed.md"
	printf '%s\t%s\tsource-symlink\tmyx/pkg/skillset/%s\t%s\n' "$rigName" "$rigWs" "$rigName" "$rigSkills/$rigName" >> "$rigTmp/home/.agents/magic-team/members.registry"
done
printf '# Halls\n\nSay "open" first.\n' > "$rigSkills/keeper-x/reference/halls.md"
printf 'a\000b' > "$rigSkills/keeper-x/reference/mark.bin"
printf 'the text of another place\n' > "$rigTmp/outside.md"
printf 'gone-far\t/nowhere\tsource-symlink\tmyx/pkg/skillset/gone-far\t/nowhere/source/myx/pkg/skillset/gone-far\n' >> "$rigTmp/home/.agents/magic-team/members.registry"
printf 'ws\t%s\n' "$rigWs" > "$rigTmp/home/.agents/magic-team/directories.registry"
printf 'JIRA_API_TOKEN=rig-secret-of-keeper-x\n' > "$rigWs/.local/.agents/keeper-x.agent.env"
cd "$rigWs" || exit 1

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigAsk(){ ## command, its arguments as JSON
	rigStatus=0
	rigAnswer="$( printf '{"person": {"account": "ada", "tier": "tier-admin"}, "role": "", "arguments": %s}\n' "$2" \
		| env -i MDAT_SCHEDULE_THREAD=off MDAT_COMMS_READER=off MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
			MDAT_DATA_ROOT="$rigTmp/data" bash "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" "$1" 2> "$rigTmp/err" )" || rigStatus=$?
}
rigPick(){ ## a Python expression over `frameData`, the answer as it was parsed
	printf '%s' "$rigAnswer" | python3 -c 'import json, sys; frameData = json.load(sys.stdin); recordData = frameData["arguments"]; print(eval(sys.argv[1]))' "$1" 2>&1 | tail -n 1
}

rigAsk member-read '{"name": "keeper-x"}'
rigAssert "a member answers with its page" "$rigStatus $( rigPick '[frameData["command"], sorted(recordData), recordData["name"], recordData["state"]]' )" "0 ['member-record', ['facts', 'files', 'grants', 'name', 'state'], 'keeper-x', 'active']"
rigAssert "what it is for comes first, then what it says of itself, whole" "$( rigPick 'recordData["facts"]' )" "[{'name': '', 'text': 'Looks after the \"farm\" and its halls.'}, {'name': 'Domain', 'text': 'the farm, and the hall beside it'}, {'name': 'Reports to', 'text': 'the coordinator'}]"
rigAssert "its files, by name, with which of them can be read" "$( rigPick '[(fileData["name"], fileData["bytes"] > 0, fileData["isText"]) for fileData in recordData["files"]]' )" "[('SKILL.md', True, True), ('keeper-x.armed.md', True, True), ('keeper-x.basic.md', True, True), ('reference/halls.md', True, True), ('reference/mark.bin', True, False)]"
rigAssert "each thing it may touch says what it covers, how far and where that comes from" "$( rigPick '[len(recordData["grants"]) > 0, sorted({tuple(sorted(grantData)) for grantData in recordData["grants"]})]' )" "[True, [('access', 'covers', 'ends', 'from', 'kind')]]"
rigAssert "no setting of it is sent, and not where it is set up" "$( printf '%s' "$rigAnswer" | grep -c -e 'rig-secret' -e JIRA_API_TOKEN -e '"setting' -e 'skillset-path' )" "0"

rigAsk member-file-read '{"name": "keeper-x", "file": "reference/halls.md"}'
rigAssert "one file is read whole" "$rigStatus $rigAnswer" '0 {"command":"member-text","arguments":{"name":"keeper-x","file":"reference/halls.md","text":"# Halls\n\nSay \"open\" first."}}'
rigAsk member-file-read '{"name": "keeper-x", "file": "reference/mark.bin"}'
rigAssert "a file that is no text is refused" "$rigStatus $( tail -n 1 "$rigTmp/err" )" "1 this file is no text"
for rigFile in ../magic-coordinator/SKILL.md "$rigTmp/outside.md" nothing.md ; do
	rigAsk member-file-read "{\"name\": \"keeper-x\", \"file\": \"$rigFile\"}"
	rigAssert "a file that is none of its own is refused: ${rigFile##*/}" "$rigStatus $( tail -n 1 "$rigTmp/err" )" "1 no such file"
done
for rigName in nobody-here ../keeper-x --full "" ; do
	rigAsk member-read "{\"name\": \"$rigName\"}"
	rigAssert "no member of that name: '$rigName'" "$rigStatus $( tail -n 1 "$rigTmp/err" )" "1 no such member"
	rigAsk member-file-read "{\"name\": \"$rigName\", \"file\": \"SKILL.md\"}"
	rigAssert "and none of its files: '$rigName'" "$rigStatus $( tail -n 1 "$rigTmp/err" )" "1 no such member"
done
rigAsk member-read '{"name": "gone-far"}'
rigAssert "a member of a workspace that is not here says so" "$rigStatus $( tail -n 1 "$rigTmp/err" )" "1 this member is set up in a workspace that cannot be reached"

echo "AgentsRigPortalMemberCheck: $rigPasses passed, $rigFails failed"
[ "$rigFails" = 0 ]
