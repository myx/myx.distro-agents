#!/usr/bin/env bash
## AgentsRigPortalModel.sh -- the model program of the rig portal (AgentsRigPortalApi.py names the contract): prints the whole model of this rig as one JSON object. It changes nothing.
## It runs as the account of the console, outside every member’s session. A read that fails ends it with 2, so the API keeps the last whole model.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}" "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
MDSC_CMD="rig-portal-model"
## The rows of every read, in one process. A function, because the includes keep their names in the caller’s `local` scope and read its arguments.
ModRows(){ ## --model
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.UseAgentsTools.exec.include" || return 1
	type AgentsToolsContactsQuery > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsQuery.decl.include"
	AgentsToolsContactsQuery --all-contacts || return 1
	AgentsToolsContactsQueryIndex address "" "" "" "" || return 1
	AgentsToolsContactsQueryAllOrganisations --all-organisations || return 1
	type AgentsToolsContactsProductMap > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsProductMap.decl.include"
	local modMap
	modMap="$( AgentsToolsContactsProductMapRead --product-map )" || return 1
	printf '%s\n' "$modMap"
	AgentsToolsContactsProductSessions --product-sessions --map-from-stdin <<< "$modMap" || return 1
	set -- --manager-team-member-list
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/manager/AgentsTools.ManagerTeamMember.decl.include" || return 1
	type AgentsToolsManagerSessionRows > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/manager/AgentsTools.ManagerSessionRows.decl.include"
	local modSessions modKind modSession
	modSessions="$( AgentsToolsManagerSessionRows --manager-session-list active )" || return 1
	printf '%s\n' "$modSessions"
	type AgentsToolsSessionStore > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStore.decl.include" || return 1
	while IFS=$'\t' read -r modKind modSession _ ; do
		[ "$modKind" != session ] || ! AgentsToolsSessionStoreSessionMarked "$modSession" paused || printf 'pause\t%s\n' "$modSession"
	done <<< "$modSessions"
	set -- --read-pending-reply magic-coordinator --any-owner
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/questions/AgentsTools.OpReadPendingReply.exec.include" || return 1
	local modRow contactsProjectsKnown="" contactsProjectsDeclared="" contactsProjectsRows=""
	type AgentsToolsContactsProjects > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsProjects.decl.include" || return 1
	## the source tooling reads names that may be unset
	set +u
	AgentsToolsContactsProjects || return 1
	while IFS= read -r modRow ; do
		[ -z "$modRow" ] || printf 'access-project\t%s\n' "$modRow"
	done <<< "$contactsProjectsRows"
	[ ! -e "$MMDAPP/.local/agents/mdci-daemon-disabled.flag" ] || printf 'notice\tteam-disabled\n'
}
modRows="$( ModRows --model )" || { echo "⛔ ERROR: $MDSC_CMD: the rig could not be read" >&2 ; exit 2 ; }
printf '%s\n' "$modRows" | LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsRigJsonEmit.awk" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsRigPortalModel.awk"
