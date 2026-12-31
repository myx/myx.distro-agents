#!/usr/bin/env bash
## AgentsRigPortalSessionCheck -- a session paused, resumed, spoken to, stopped and killed from the rig portal, run on a scratch rig: whose name each act carries, and what is refused.
## The cases are in AgentsRigPortalSessionCheck.py, beside this file. This part makes the scratch rig through the stores’ own writers. Offline.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" ] || rigRefuse "the tool program is not at the origin this workspace resolves"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigPortalSessionCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigAgents="$rigTmp/ws/.local/agents"
rigHost="$( hostname -s 2> /dev/null )" ; [ -n "$rigHost" ] || rigHost="unknown"
mkdir -p "$rigTmp/ws/.local/.agents" "$rigAgents/members/keeper-x" "$rigAgents/spawned" "$rigAgents/pending" "$rigAgents/sessions" "$rigTmp/ws/.local/temp" "$rigTmp/home" "$rigTmp/bin" "$rigTmp/data" || exit 1
## the account that runs the portal is nobody’s: a kill must not take its name
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=somebody-else\n' > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
printf '%s\n' '---' 'name: keeper-x' 'description: rig member' '---' > "$rigAgents/members/keeper-x/SKILL.md"
printf 'rig\n' > "$rigAgents/members/keeper-x/keeper-x.basic.md"
## no process of this machine is seen, and nothing is sent
printf '#!/bin/sh\nexit 0\n' > "$rigTmp/bin/ps" && printf '#!/bin/sh\nexit 7\n' > "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/ps" "$rigTmp/bin/curl" || rigRefuse "the stand-ins for ps and curl could not be made"
cd "$rigTmp/ws" || exit 1
rigEnv=( env -i MDAT_SCHEDULE_THREAD=off MDAT_COMMS_READER=off MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:$PATH" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" )

## The text of a spawn record is on stdin. The writer stands in a file, so no quoting layer sits between.
cat > "$rigTmp/session-write.sh" <<'RIGWRITE'
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStore.Write.decl.include" || exit 1
AgentsSpawnRecordWrite "$1" "$1" || exit 1
RIGWRITE
rigSession(){ ## run, session id, status, one more header line or nothing
	mkdir -p "$rigAgents/spawned/$1" "$rigAgents/sessions/$2"
	printf -- '---\nsession-id: %s\nspawn-id: %s\nhost: %s\nworkspace: ws\nowner: keeper-x\nstatus: %s\nstarted-at: 2026-11-20 10:00 +0200\n%s---\n\n# Spawn session: %s\n' "$2" "$1" "$rigHost" "$3" "${4:+$4$'\n'}" "$2" \
		| "${rigEnv[@]}" bash "$rigTmp/session-write.sh" "$1" > /dev/null 2> "$rigTmp/session.err" || rigRefuse "the session $2 could not be written: $( < "$rigTmp/session.err" )"
}
rigSession box1 s-one spawn-started
rigSession box2 s-two spawn-succeeded
## the founding run of a session has its id, and box3 joined it
rigSession s-three s-three spawn-succeeded
rigSession box3 s-three spawn-failed
rigSession s-four s-four spawn-started "run-process: $$ pid:$$"
printf 'The hall is dark\n' | "${rigEnv[@]}" bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionChat.decl.include" && AgentsToolsSessionChatAppend s-one keeper-x all - local own' > /dev/null 2> "$rigTmp/chat.err" || rigRefuse "the conversation could not be written: $( < "$rigTmp/chat.err" )"

rigContacts(){ ## the operation, its words... -- as the owner of the rig, who gives a tier
	"${rigEnv[@]}" SUDO_USER=somebody-else bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" "$@" > "$rigTmp/contacts.out" 2>&1 || rigRefuse "$1 $3 failed: $( < "$rigTmp/contacts.out" )"
}
rigContacts --collect-organisation --id acme --name "Acme Works"
rigContacts --collect-contact --id boss --name "The Owner" --organisation acme --tier tier-owner --owner yes --reached-by keeper-x
rigContacts --collect-contact --id vice --name "The Second" --organisation acme --tier tier-owner --reached-by keeper-x
rigSession box5 s-five spawn-started
rigSession box6 s-six spawn-started
for rigTo in keeper-y human-owner ; do
	printf 'Which lamp first?\n' | "${rigEnv[@]}" bash "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-pending-reply-open keeper-x --to "$rigTo" --session-id box5 --address-to "$rigTo" --kind question > "$rigTmp/ask-$rigTo" 2> "$rigTmp/ask.err" || rigRefuse "the question to $rigTo could not be written: $( < "$rigTmp/ask.err" )"
done

"${rigEnv[@]}" python3 -B "$rigPackage/sh-test/common/AgentsRigPortalSessionCheck.py" "$rigPackage" "$rigTmp"
