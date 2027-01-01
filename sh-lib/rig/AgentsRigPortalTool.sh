#!/usr/bin/env bash
## AgentsRigPortalTool.sh <command> -- the tool program of the rig portal (AgentsRigPortalApi.py names the contract): one JSON object {"person", "arguments"} on stdin, one frame {"command", "arguments"} on stdout.
## The API has checked the tier of the person, and that the device or the group is one the person sees. Exit 1 refuses, with the reason on stderr, and any other failure is not told to the person.
##   try-manage   the opened session: its state and who takes part, from tier-admin its checklists, and for tier-owner alone the end of its transcript
##   session-open the same of a session by its `id`, one that is closed too (AgentsRigPortalSessionOpen.exec.include)
##   knowledge-search   the documents the person may read, by words (AgentsRigPortalSearch.exec.include)
##   talk-search        what was said in the sessions of the rig, by words, for tier-owner of the team or of the project (AgentsRigPortalTalk.exec.include)
##   help-search        the commands of the tooling, by their name or the words of their help (AgentsRigPortalHelpSearch.exec.include)
##   help-read          the help of one such command, with its syntax (AgentsRigPortalHelpRead.exec.include)
##   manual-list        the projects that have a manual of a kind, for users or for maintainers (AgentsRigPortalManualList.exec.include)
##   manual-read        one such manual, as it is (AgentsRigPortalManualRead.exec.include)
##   dashboard-read     the panels of the Dashboard that the tier of the person may see, with their figures (AgentsRigPortalDashboard.exec.include)
##   chart-read         one chart of the Dashboard after the settings the person asks for, with what may be asked (AgentsRigPortalChart.exec.include)
##   plan-list          the epics and the plans of the team, with the state of each and what is open in it (AgentsRigPortalPlanList.exec.include)
##   plan-read          the text of one of them (AgentsRigPortalPlanRead.exec.include)
##   routine-list       the routines the members carry, and whether each can be started (AgentsRigPortalRoutineList.exec.include)
##   routine-read       the text of one of them, with who its places can take (AgentsRigPortalRoutineRead.exec.include)
##   member-read        one team member: what it is for, what it may touch, and its files (AgentsRigPortalMemberRead.exec.include)
##   member-file-read   the text of one of those files (AgentsRigPortalMemberFileRead.exec.include)
##   schedule-read      when the team works, what holds now, and who is away (AgentsRigPortalScheduleRead.exec.include)
##   service-start      a stopped service of the panel Services is started (AgentsRigPortalServiceStart.exec.include)
##   schedule-flag      a vacation of a member or an overtime, set up to a moment or ended (AgentsRigPortalScheduleFlag.exec.include)
##   schedule-times     the work time and the weekend of the team, set (AgentsRigPortalScheduleTimes.exec.include)
##   place-list         the workspaces and the folders of the machine that the tooling knows by name (AgentsRigPortalPlaceList.exec.include)
##   place-read         one such place, with what stands in it, its members and its commands (AgentsRigPortalPlaceRead.exec.include)
##   deploy-list        the projects of the workspace that name a host to deploy to (AgentsRigPortalDeployList.exec.include)
##   deploy-read        what a deploy of one such project stands on, its settings by name alone (AgentsRigPortalDeployRead.exec.include)
##   deploy-start       one deploy of such a project after the plan that was read, as a task under the name of the person (AgentsRigPortalDeployStart.exec.include)
##   deploy-sync        the source of one such project pulled from its repository, where the uncommitted work is what the person was shown (AgentsRigPortalDeploySync.exec.include)
##   deploy-setting-set one setting of such a project given a new value in its source, where the file is the one that was read (AgentsRigPortalDeploySettingSet.exec.include)
##   deploy-host-check  whether one host that such a project names answers by ssh, asked now (AgentsRigPortalDeployHostCheck.exec.include)
##   routing-read       the routers of the workspace, and of one what an apply of its structure file would change, by name alone (AgentsRigPortalRoutingRead.exec.include)
##   routing-apply      that file applied to one router after the plan that was read, as a task under the name of the person (AgentsRigPortalRoutingApply.exec.include)
##   build-start        the ingest, the index or the whole build, as a task under the name of the person (AgentsRigPortalBuildStart.exec.include)
##   dispatch-read      the board items the person may see, by state (AgentsRigPortalDispatch.exec.include)
##   dispatch-open      the text of one board item, from tier-admin of the team or of its product (AgentsRigPortalDispatchOpen.exec.include)
##   dispatch-ask       planned work asked for, its order or its end, left with the coordinator (AgentsRigPortalDispatchAsk.exec.include)
##   question-ask       a question asked of the team, left with the coordinator (AgentsRigPortalQuestionAsk.exec.include)
##   asks-read          what the person asked the team and what came of it, the newest first (AgentsRigPortalAsks.exec.include)
##   ask-seen           the person has read the answer to an ask of theirs (AgentsRigPortalAskSeen.exec.include)
##   stuck-read         what stands still that the person may see, a row for each cause, and what waits for it (AgentsRigPortalStuck.exec.include)
##   runs-read          the last runs the person may see, by how they ended, first the ones that failed lately (AgentsRigPortalRuns.exec.include)
##   closed-read        the closed sessions the person may see, a page of the closed index, the newest first (AgentsRigPortalClosed.exec.include)
##   product-read       what a product is and how its work stands, in numbers (AgentsRigPortalProduct.exec.include)
##   stop-plan          the runs a stop of one session would reach, looked at and not done (AgentsRigPortalStopPlan.exec.include)
##   parts-read         the parts that projects offer to the portal, those the person may open (AgentsRigPortalParts.exec.include)
##   part-call          one call of one part (AgentsRigPortalPartCall.exec.include)
##   tasks-read, task-output, task-stop   the tasks of the rig, the output of one, and its end under the name of the person (AgentsRigPortalTasks.exec.include)
##   account-keys       the keys registered for the person, and for nobody else (AgentsRigPortalKeys.exec.include)
##   account-save, account-key-add, account-key-drop, drop-account   the own name and language, an own key, the own account (AgentsRigPortalAccountSave, …AccountKey, …PersonDrop.exec.include)
##   person-read, person-save, person-drop   a contact for its box, added or changed, and its access taken away (AgentsRigPortalPersonRead, …PersonSave, …PersonDrop.exec.include)
##   person-keyword     one keyword given to a contact or a role, or taken away (AgentsRigPortalPersonKeyword.exec.include)
##   person-suspend     a contact kept out of every sign-in, or let in again (AgentsRigPortalPersonSuspend.exec.include)
##   person-grants, person-grant-drop   the standing permissions of a contact, and one of them taken back (AgentsRigPortalPersonGrants, …PersonGrantDrop.exec.include)
##   person-access      what a contact has or a role brings, and the way each came, the own for anyone (AgentsRigPortalPersonAccess.exec.include)
##   access-holders     everyone who has one keyword, and each way it came (AgentsRigPortalAccessHolders.exec.include)
##   keyword-plan       what one keyword would change for a person or a role, given or taken, looked at and not done (AgentsRigPortalKeywordPlan.exec.include)
##   project-read, project-approve, project-drop   the limited projects and what one declares, its approval for the digest shown, and that taken back (AgentsRigPortalProject.exec.include)
##   look-at, look-check   the person whose Hub the one who asks looks at, and the same again for the API, which is not logged (AgentsRigPortalLookAt.exec.include)
##   question-read, question-answer, question-dismiss, question-pass   the answers a question takes, and one answer, a dismissal or its passing on under the name of the person it was put to (AgentsRigPortalQuestionAnswer.exec.include)
##   question-words     words to search by for a question, of the local model (AgentsRigPortalQuestionWords.exec.include)
##   outside-search     what Jira or Confluence holds on some words (AgentsRigPortalOutside.exec.include)
##   outside-read       one task of Jira or one page of Confluence, with its text (AgentsRigPortalOutsideRead.exec.include)
##   outside-picture    one picture of such a document (AgentsRigPortalOutsidePicture.exec.include)
##   outside-sites      the addresses of the rig’s own Jira and Confluence (AgentsRigPortalOutsideSites.exec.include)
##   execute-action     a session started, spoken to, paused, resumed, stopped or started again under the name of the person (AgentsRigPortalSessionAct.exec.include)
##   access-request-drop, feature-request, feature-request-drop, person-request-drop   done by the API, which tells it here for the log
## A command that writes takes its author from `person`, which the API fills from the signed-in session, never from the arguments.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}" "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
MDSC_CMD="rig-portal-tool"
toolInput="$( < /dev/stdin )"
## The rows of one session. A function, because the includes keep their names in the caller’s `local` scope and read its arguments.
ToolSessionRows(){ ## session id, tier
	local rowsId="$1" rowsTier="$2"
	set -- --manager-session-read --session-id "$rowsId"
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.UseAgentsTools.exec.include" || return 1
	type AgentsToolsManagerSessionRows > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/manager/AgentsTools.ManagerSessionRows.decl.include"
	AgentsToolsManagerSessionRowsReadRows --manager-session-read "$rowsId" || return 1
	case "$rowsTier" in tier-owner|tier-admin) ;; *) return 0 ;; esac
	AgentsToolsManagerSessionRowsChecklistRows "$rowsId" || return 1
	[ "$rowsTier" = tier-owner ] || return 0
	set -- --manager-session-transcript-read --session-id "$rowsId" --tail 60
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/manager/AgentsTools.OpManagerSessionTranscriptRead.exec.include" || return 1
}
## A function, because the include of a command keeps its names in a `local` scope. Its 1 refuses with a reason, and its 2 is a fault.
ToolInclude(){ ## the command as an operation, its include
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/$2"
}
## A command that writes, with its lines in the log (LocalToolsPartsLog). `-` for the include is what the API has done already.
ToolWrite(){ ## its include, the command, the argument that says for whom or for what or `-`, those that say what of it
	local writeFile="$1" writeCommand="$2" writeWhom="" writeLine="" writeText writeStart writePerson writeRole writeAnswer="" writeState=done writeRc=0
	writeStart="$( date -u +%Y-%m-%dT%H:%M:%SZ )"
	type AgentsToolsRigPortalField > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigPortalField.decl.include"
	[ "${3:--}" = - ] || writeWhom="$( AgentsToolsRigPortalField "arguments.$3" )"
	for writeText in "${@:4}" ; do
		writeText="$( AgentsToolsRigPortalField "arguments.$writeText" )"
		writeLine+="${writeText:+ $writeText}"
	done
	## the answers of the others, where the act waited for them
	writeText="$( AgentsToolsRigPortalField answers )"
	case "$writeText" in *\ *) writeLine+=" [$writeText]" ;; esac
	## who answers the request of another is the one who acts
	writePerson="$( AgentsToolsRigPortalField actor.account )" writeRole="$( AgentsToolsRigPortalField actor.role )"
	if [ -z "$writePerson" ] ; then
		writePerson="$( AgentsToolsRigPortalField person.account )" writeRole="$( AgentsToolsRigPortalField keywordRole )"
		[ -n "$writeRole" ] || writeRole="$( AgentsToolsRigPortalField role )"
	fi
	type LocalToolsPartsLog > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/parts/LocalTools.PartsLog.include"
	if [ "$writeFile" != - ] ; then
		LocalToolsPartsLog asked "$writeStart" "$writePerson" "$writeRole" - "$writeCommand" "$writeWhom" "${writeLine# }" || return 2
		writeAnswer="$( ToolInclude "--$writeCommand" "$writeFile" )" || writeRc=$?
		case "$writeRc:$writeAnswer" in
			0:'{"command":"person-request","arguments":{"state":"refused"'*|1:*) writeState=refused ;;
			0:'{"command":"person-request"'*) writeState=waits ;;
			0:*) ;;
			*) writeState=failed ;;
		esac
	fi
	LocalToolsPartsLog "$writeState" "$writeStart" "$writePerson" "$writeRole" - "$writeCommand" "$writeWhom" "${writeLine# }" || return 2
	[ -z "$writeAnswer" ] || printf '%s\n' "$writeAnswer"
	return "$writeRc"
}
case "${1:-}" in
	knowledge-search) ToolInclude --knowledge-search AgentsRigPortalSearch.exec.include ;;
	talk-search) ToolInclude --talk-search AgentsRigPortalTalk.exec.include ;;
	help-search) ToolInclude --help-search AgentsRigPortalHelpSearch.exec.include ;;
	help-read) ToolInclude --help-read AgentsRigPortalHelpRead.exec.include ;;
	manual-list) ToolInclude --manual-list AgentsRigPortalManualList.exec.include ;;
	manual-read) ToolInclude --manual-read AgentsRigPortalManualRead.exec.include ;;
	dashboard-read) ToolInclude --dashboard-read AgentsRigPortalDashboard.exec.include ;;
	chart-read) ToolInclude --chart-read AgentsRigPortalChart.exec.include ;;
	plan-list) ToolInclude --plan-list AgentsRigPortalPlanList.exec.include ;;
	plan-read) ToolInclude --plan-read AgentsRigPortalPlanRead.exec.include ;;
	routine-list) ToolInclude --routine-list AgentsRigPortalRoutineList.exec.include ;;
	routine-read) ToolInclude --routine-read AgentsRigPortalRoutineRead.exec.include ;;
	member-read) ToolInclude --member-read AgentsRigPortalMemberRead.exec.include ;;
	member-file-read) ToolInclude --member-file-read AgentsRigPortalMemberFileRead.exec.include ;;
	schedule-read) ToolInclude --schedule-read AgentsRigPortalScheduleRead.exec.include ;;
	service-start) ToolWrite AgentsRigPortalServiceStart.exec.include "$1" service ;;
	schedule-flag) ToolWrite AgentsRigPortalScheduleFlag.exec.include "$1" member flag act until ;;
	schedule-times) ToolWrite AgentsRigPortalScheduleTimes.exec.include "$1" - start until days weekend ;;
	place-list) ToolInclude --place-list AgentsRigPortalPlaceList.exec.include ;;
	place-read) ToolInclude --place-read AgentsRigPortalPlaceRead.exec.include ;;
	deploy-list) ToolInclude --deploy-list AgentsRigPortalDeployList.exec.include ;;
	deploy-read) ToolInclude --deploy-read AgentsRigPortalDeployRead.exec.include ;;
	deploy-start) ToolWrite AgentsRigPortalDeployStart.exec.include "$1" name way ;;
	deploy-sync) ToolWrite AgentsRigPortalDeploySync.exec.include "$1" name ;;
	deploy-setting-set) ToolWrite AgentsRigPortalDeploySettingSet.exec.include "$1" name setting ;;
	deploy-host-check) ToolWrite AgentsRigPortalDeployHostCheck.exec.include "$1" name ;;
	routing-read) ToolInclude --routing-read AgentsRigPortalRoutingRead.exec.include ;;
	routing-apply) ToolWrite AgentsRigPortalRoutingApply.exec.include "$1" name ;;
	subsystem-list) ToolInclude --subsystem-list AgentsRigPortalSubsystemList.exec.include ;;
	subsystem-read) ToolInclude --subsystem-read AgentsRigPortalSubsystemRead.exec.include ;;
	subsystem-run) ToolWrite AgentsRigPortalSubsystemRun.exec.include "$1" name act ;;
	build-start) ToolWrite AgentsRigPortalBuildStart.exec.include "$1" - way ;;
	question-words) ToolInclude --question-words AgentsRigPortalQuestionWords.exec.include ;;
	outside-search) ToolInclude --outside-search AgentsRigPortalOutside.exec.include ;;
	outside-read) ToolInclude --outside-read AgentsRigPortalOutsideRead.exec.include ;;
	outside-picture) ToolInclude --outside-picture AgentsRigPortalOutsidePicture.exec.include ;;
	outside-sites) ToolInclude --outside-sites AgentsRigPortalOutsideSites.exec.include ;;
	dispatch-read) ToolInclude --dispatch-read AgentsRigPortalDispatch.exec.include ;;
	dispatch-open) ToolInclude --dispatch-open AgentsRigPortalDispatchOpen.exec.include ;;
	dispatch-ask) ToolWrite AgentsRigPortalDispatchAsk.exec.include "$1" item ask ;;
	stuck-read) ToolInclude --stuck-read AgentsRigPortalStuck.exec.include ;;
	runs-read) ToolInclude --runs-read AgentsRigPortalRuns.exec.include ;;
	closed-read) ToolInclude --closed-read AgentsRigPortalClosed.exec.include ;;
	product-read) ToolInclude --product-read AgentsRigPortalProduct.exec.include ;;
	stop-plan) ToolInclude --stop-plan AgentsRigPortalStopPlan.exec.include ;;
	kill-plan) ToolInclude --kill-plan AgentsRigPortalKillPlan.exec.include ;;
	parts-read) ToolInclude --parts-read AgentsRigPortalParts.exec.include ;;
	part-call) ToolInclude --part-call AgentsRigPortalPartCall.exec.include ;;
	tasks-read|task-output) ToolInclude "--$1" AgentsRigPortalTasks.exec.include ;;
	task-stop) ToolWrite AgentsRigPortalTasks.exec.include "$1" task ;;
	question-read) ToolInclude --question-read AgentsRigPortalQuestionAnswer.exec.include ;;
	question-answer|question-dismiss) ToolWrite AgentsRigPortalQuestionAnswer.exec.include "$1" question ;;
	question-pass) ToolWrite AgentsRigPortalQuestionAnswer.exec.include "$1" question person ;;
	question-ask) ToolWrite AgentsRigPortalQuestionAsk.exec.include "$1" ;;
	asks-read) ToolInclude --asks-read AgentsRigPortalAsks.exec.include ;;
	ask-seen) ToolInclude --ask-seen AgentsRigPortalAskSeen.exec.include ;;
	execute-action) ToolWrite AgentsRigPortalSessionAct.exec.include "$1" device action member run kind also routine ;;
	account-keys) ToolInclude --account-keys AgentsRigPortalKeys.exec.include ;;
	account-save) ToolWrite AgentsRigPortalAccountSave.exec.include "$1" ;;
	account-key-add) ToolWrite AgentsRigPortalAccountKey.exec.include "$1" - name ;;
	account-key-drop) ToolWrite AgentsRigPortalAccountKey.exec.include "$1" - key ;;
	person-read) ToolInclude --person-read AgentsRigPortalPersonRead.exec.include ;;
	person-access) ToolInclude --person-access AgentsRigPortalPersonAccess.exec.include ;;
	access-holders) ToolInclude --access-holders AgentsRigPortalAccessHolders.exec.include ;;
	keyword-plan) ToolInclude --keyword-plan AgentsRigPortalKeywordPlan.exec.include ;;
	project-read) ToolInclude --project-read AgentsRigPortalProject.exec.include ;;
	project-approve) ToolWrite AgentsRigPortalProject.exec.include "$1" project digest ;;
	project-drop) ToolWrite AgentsRigPortalProject.exec.include "$1" project ;;
	look-at) ToolWrite AgentsRigPortalLookAt.exec.include "$1" person ;;
	look-check) ToolInclude --look-check AgentsRigPortalLookAt.exec.include ;;
	person-save) ToolWrite AgentsRigPortalPersonSave.exec.include "$1" id tier name ;;
	person-keyword) ToolWrite AgentsRigPortalPersonKeyword.exec.include "$1" id act keyword ;;
	person-drop) ToolWrite AgentsRigPortalPersonDrop.exec.include "$1" id ;;
	person-grants) ToolInclude --person-grants AgentsRigPortalPersonGrants.exec.include ;;
	person-grant-drop) ToolWrite AgentsRigPortalPersonGrantDrop.exec.include "$1" id tool target ;;
	person-suspend) ToolWrite AgentsRigPortalPersonSuspend.exec.include "$1" id act ;;
	drop-account) ToolWrite AgentsRigPortalPersonDrop.exec.include "$1" ;;
	access-request-drop) ToolWrite - "$1" address ;;
	feature-request) ToolWrite - "$1" - feature ;;
	feature-request-drop|person-request-drop) ToolWrite - "$1" id keyword ;;
	try-manage|session-open)
		type AgentsToolsRigPortalField > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigPortalField.decl.include"
		case "$1" in
			session-open)
				toolDevice="$( AgentsToolsRigPortalField arguments.id )"
				case "$toolDevice" in ''|[.-]*|*[!A-Za-z0-9._-]*) echo "no such session" >&2 ; exit 1 ;; esac
				toolTier="$( ToolInclude --session-open AgentsRigPortalSessionOpen.exec.include )" || exit $?
			;;
			*)
				toolDevice="$( AgentsToolsRigPortalField arguments.device )"
				case "$toolDevice" in ''|.*|*[!A-Za-z0-9._-]*) echo "no such device" >&2 ; exit 1 ;; esac
				toolTier="$( AgentsToolsRigPortalField person.tier )"
			;;
		esac
		toolRows="$( ToolSessionRows "$toolDevice" "$toolTier" )" || {
			type AgentsToolsSessionStore > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStore.decl.include" || exit 2
			AgentsToolsSessionStoreSessionKnown "$toolDevice" || { echo "nothing is kept of this session any more" >&2 ; exit 1 ; }
			echo "⛔ ERROR: $MDSC_CMD: the session $toolDevice could not be read" >&2
			exit 2
		}
		printf '%s\n' "$toolRows" | LC_ALL=C awk -v sessionId="$toolDevice" -v viewerTier="$toolTier" \
			-f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsRigJsonEmit.awk" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsRigPortalSessionView.awk"
	;;
	*) echo "this rig does not take that command yet" >&2 ; exit 1 ;;
esac
