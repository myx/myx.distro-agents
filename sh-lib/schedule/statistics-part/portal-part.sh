#!/usr/bin/env bash
## portal-part.sh <call> <tier held> -- the part Statistics of the rig portal: the readers --token-stats and --routine-stats of the Dispatcher, called as they are, and their rows as tables. AgentsRigPortalPartCall.exec.include names the contract.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}" "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
MDSC_CMD="statistics-part"
partInput="$( < /dev/stdin )"
partTokens="Runs=number;In=number;Cache read=number;Cache write=number;Out=number"

PartTable(){ ## title, columns, operation, its words... -- one table block; 10 with the reason of the operation
	local tableTitle="$1" tableColumns="$2" tableRow="" tableRows tableReason tableRc=0
	shift 2
	type AgentsToolsDispatcherStats > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.DispatcherStats.decl.include" || return 2
	case "$1" in
		--token-stats) tableRow=tokens ; tableRows="$( AgentsToolsDispatcherStatsTokens "$@" 2>&1 )" || tableRc=$? ;;
		--routine-stats) tableRow=routine ; tableRows="$( AgentsToolsDispatcherStatsRoutines "$@" 2>&1 )" || tableRc=$? ;;
	esac
	if [ "$tableRc" != 0 ] ; then
		tableReason="${tableRows##*$'\n'}" ; tableReason="${tableReason#"$MDSC_CMD: "}" ; tableReason="${tableReason#⛔ ERROR: }"
		[ -n "$tableReason" ] || return 2
		echo "${tableReason#"$1: "}" >&2 ; return 10
	fi
	TABLE_TITLE="$tableTitle" TABLE_ROW="$tableRow" TABLE_COLUMNS="$tableColumns" LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsRigJsonEmit.awk" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsRigRowsTable.awk" <<< "$tableRows"
}

case "${1:-}" in
	home)
		partBlock="$( PartTable "Tokens by member" "Member=text;$partTokens" --token-stats --by member )" || exit $?
		printf '{"blocks":[%s,%s,%s]}' '{"kind":"form","name":"Tokens of the runs","command":"Show","call":"tokens","isFolded":true}' '{"kind":"form","name":"Runs of the routines","command":"Show","call":"routines","isFolded":true}' "$partBlock"
		exit 0
	;;
	tokens) partOperation=--token-stats ;;
	routines) partOperation=--routine-stats ;;
	*) echo "no such call: ${1:-}" >&2 ; exit 2 ;;
esac

partLines="$( HELP_PATH="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/help/Help.DistroAgentsTools.exec.include" HELP_COMMAND=DistroAgentsDispatcher.fn.sh HELP_OPERATION="$partOperation" \
	LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsRigSyntaxFields.awk" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsRigSyntaxWords.awk" <<< "$partInput" )" || exit $?
partWords=( "$partOperation" )
partKey="" partCache="" partShare="" partOption=""
[ -z "$partLines" ] || while IFS= read -r partLine ; do
	partWords+=( "$partLine" )
	case "$partOption:$partLine" in
		--by:*) partKey="$partLine" partOption="" ;;
		:--average) ;;
		:--cache) partCache=";cache hit, %=number" ;;
		:--share) partShare=";share, %=number;of the largest, %=number" ;;
		:*) partOption="$partLine" ;;
		*) partOption="" ;;
	esac
done <<< "$partLines"

if [ "$1" = tokens ] ; then
	partBlock="$( PartTable "Tokens" "$partKey=text;$partTokens$partCache$partShare" "${partWords[@]}" )" || exit $?
else
	partBlock="$( PartTable "Routines" "Routine=text;Runs=number;Succeeded=number;Failed=number;Running=number;Last run=text;Its end=text;Last success=text;In=number;Cache read=number;Cache write=number;Out=number;Members=text" "${partWords[@]}" )" || exit $?
fi
printf '{"blocks":[%s]}' "$partBlock"
