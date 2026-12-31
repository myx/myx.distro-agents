#!/usr/bin/env bash
## AgentsRigPortalQuestionCheck -- a question answered in the rig portal, run on a scratch rig: who is offered which answers, whose word an answer is, and what the record keeps.
## The cases are in AgentsRigPortalQuestionCheck.py, beside this file. This part makes the scratch rig through the stores’ own writers. Offline.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" ] || rigRefuse "the tool program is not at the origin this workspace resolves"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigPortalQuestionCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/ws/.local/.agents" "$rigTmp/ws/.local/agents/members/keeper-x" "$rigTmp/ws/.local/temp" "$rigTmp/home" "$rigTmp/bin" "$rigTmp/data" || exit 1
## the account that runs the portal is nobody’s: an answer must not take its name
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=somebody-else\n' > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
printf '%s\n' '---' 'name: keeper-x' 'description: rig member' '---' > "$rigTmp/ws/.local/agents/members/keeper-x/SKILL.md"
printf 'rig\n' > "$rigTmp/ws/.local/agents/members/keeper-x/keeper-x.basic.md"
printf '#!/bin/sh\nexit 7\n' > "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl" || rigRefuse "the stand-in for curl could not be made"
cd "$rigTmp/ws" || exit 1
rigEnv=( env -i MDAT_SCHEDULE_THREAD=off MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:$PATH" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" )

rigContacts(){ ## the operation, its words... -- as the owner of the rig, who gives a tier
	"${rigEnv[@]}" SUDO_USER=somebody-else bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" "$@" > "$rigTmp/contacts.out" 2>&1 || rigRefuse "$1 $3 failed: $( < "$rigTmp/contacts.out" )"
}
rigContacts --collect-organisation --id acme --name "Acme Works"
rigContacts --collect-contact --id boss --name "The Owner" --organisation acme --tier tier-owner --owner yes --reached-by keeper-x
rigContacts --collect-contact --id vice --name "The Second" --organisation acme --tier tier-owner --reached-by keeper-x
rigContacts --collect-contact --id fake --name "Only Marked" --organisation acme --tier tier-admin --owner yes --reached-by keeper-x
rigContacts --collect-contact --id ada --name "Ada Contact" --organisation acme --reached-by keeper-x
rigContacts --collect-contact --id sid --name "Kept Out" --organisation acme --tier tier-owner --suspended yes --reached-by keeper-x

rigAsk(){ ## file for the id, addressee, further words of the open... -- the question on stdin
	local askFile="$1" askTo="$2"
	shift 2
	"${rigEnv[@]}" bash "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-pending-reply-open keeper-x --to "$askTo" --session-id s-one --address-to "$askTo" "$@" > "$rigTmp/$askFile" 2> "$rigTmp/ask.err" || rigRefuse "the question $askFile could not be written: $( < "$rigTmp/ask.err" )"
}
rigOptions=$'- keep: keep the "old" file\n- drop: drop it'
printf 'Which address do you prefer?\n' | rigAsk ask-words ada --kind question
printf 'Keep it?\n' | rigAsk ask-one human-owner --kind decision --options "$rigOptions"
printf 'What goes?\n' | rigAsk ask-many human-owner --kind question --select many --options "$rigOptions"
printf 'Is it so?\n' | rigAsk ask-readback human-owner --kind readback
printf 'Is the change good?\n' | rigAsk ask-review human-owner --kind review
. "$rigPackage/sh-test/check-fixtures/rig-owner-writes.include.sh" || rigRefuse "the fixture that writes a board is missing"
. "$rigPackage/sh-test/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the fixture that ends control threads is missing"
trap 'rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
rigOwnerWs="$rigTmp/ws" rigOwnerData="$rigTmp/data" rigOwnerHome="$rigTmp/home"
rigOwnerBoardReady || rigRefuse "the board could not be made ready to be written"
for rigVerdict in accept return reject ; do
	printf -- '---\ntype: task\nowner: keeper-x\nreview-by: human-owner\n---\n\n# Work to %s\n' "$rigVerdict" | rigOwnerBoardPut review "task-20261120T0800Z-$rigVerdict.md" || rigRefuse "the item to $rigVerdict could not be written"
	printf 'Is this work good?\n' | rigAsk "ask-$rigVerdict" human-owner --kind review --item "task-20261120T0800Z-$rigVerdict"
done
printf 'Grant this to ada?\n' | rigAsk ask-foreign ada --kind permission
printf 'Still wanted?\n' | rigAsk ask-old human-owner --kind decision --options "$rigOptions"
printf 'Which colour?\n' | rigAsk ask-colour ada --kind question
printf 'To a member\n' | rigAsk ask-member keeper-x --kind question
printf 'Who prunes the trees?\n' | rigAsk ask-pass human-owner --kind decision --options "$rigOptions"
printf 'Which day is best?\n' | rigAsk ask-back ada --kind question
printf 'May it write there?\n' | rigAsk ask-grant human-owner --kind permission
printf 'May the run end?\n' | rigAsk ask-authority human-owner --kind permission --store questions --request-of keeper-x-1 --requester keeper-x --requester-run - --request-mode wait --request-what "end the run"

"${rigEnv[@]}" python3 -B "$rigPackage/sh-test/common/AgentsRigPortalQuestionCheck.py" "$rigPackage" "$rigTmp"
