#!/usr/bin/env bash

set -e

## A PATH with no `bash` gets this bash's folder at its end; nothing on the PATH is ever shadowed.
case "$BASH" in /*/bash) command -v bash > /dev/null 2>&1 || { PATH="${PATH:+$PATH:}${BASH%/*}" ; export PATH ; } ;; esac

if [ -z "$MMDAPP" ] || [ ! -d "$MMDAPP" ] ; then
	MMDAPP="$( cd "$( dirname "$0" )" && pwd )" || :
	if [ -z "$MMDAPP" ] ; then
		echo "⛔ ERROR: cannot resolve this console's own directory from '$0'." >&2
		exit 1
	fi
fi

[ -d "$MMDAPP/.local" ] || { echo "⛔ ERROR: expecting '$MMDAPP/.local' directory." >&2 ; exit 1 ; }

MDLT_CONSOLE_ORIGIN="$( . "$MMDAPP/.local/MDLT.settings.env" ; echo "${MDLT_CONSOLE_ORIGIN:-.local}" )"
MDLC_INMODE="${MDLT_CONSOLE_ORIGIN#$MMDAPP/}"
case "$MDLC_INMODE" in
	.local)
		export MDLT_ORIGIN="$MMDAPP/.local"
		export MDLT_OPTION="--run-from-.local"
	;;
	source)
		if [ -f "$MMDAPP/source/myx/myx.distro-agents/sh-lib/harness/AgentsContext.decl.include" ] ; then
			export MDLT_ORIGIN="$MMDAPP/$MDLC_INMODE"
			export MDLT_OPTION="--run-from-source"
		else
			export MDLT_ORIGIN="$MMDAPP/.local"
			export MDLT_OPTION="--run-from-.local"
		fi
	;;
	/*)
		if [ -f "$MDLC_INMODE/myx/myx.distro-agents/sh-lib/harness/AgentsContext.decl.include" ] ; then
			export MDLT_ORIGIN="$MDLC_INMODE"
			export MDLT_OPTION="--run-from-path $MDLT_ORIGIN"
		else
			export MDLT_ORIGIN="$MMDAPP/.local"
			export MDLT_OPTION="--run-from-.local"
		fi
	;;
	*)
		export MDLT_ORIGIN="$MMDAPP/.local"
		export MDLT_OPTION="--run-from-.local"
	;;
esac
if [ ! -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.decl.include" ] ; then
	echo "⛔ ERROR: AgentsContext.SetInputSpec: can't find/detect origin, spec: $MDLT_CONSOLE_ORIGIN, origin: $MDLT_ORIGIN" >&2
	exit 1
fi

cd "$MMDAPP"
export MMDAPP

DAGC_KNOWN_CLIS="copilot copilot-native claude claude-native grok grok-native scaleway"
## Also the --cli-auto scan order, first present wins, so claude-native stays after claude; its binary is `claude`.
DAGC_NONINTERACTIVE_CLIS="copilot copilot-native claude claude-native grok scaleway"
DAGC_CLI="copilot"
DAGC_CLI_GIVEN="false"
DAGC_CLI_AUTO="false"
DAGC_CLI_CONFIGURED="false"
## Where DAGC_CLI came from, for the message the console prints when it cannot start it.
DAGC_CLI_BY="the default"
## A harness leg is a file declaring HARNESS_PROVIDER_NAME, named by its file; MDAT_<NAME>_HARNESS overrides it (MAGIC.md).
DAGC_VENDOR_CLIS="copilot-native claude-native grok-native"
DAGC_LEG_DIR="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness"
## Leg name then its file, a line each, resolved once: the file tested for is the file exec'd.
DAGC_LEG_TABLE=""
for DAGC_LEG_FILE in "$DAGC_LEG_DIR/"Agents*Harness.sh ; do
	[ -f "$DAGC_LEG_FILE" ] || continue
	grep -q '^HARNESS_PROVIDER_NAME=' "$DAGC_LEG_FILE" || continue
	DAGC_LEG_NAME="${DAGC_LEG_FILE##*/}"
	DAGC_LEG_NAME="${DAGC_LEG_NAME#Agents}"
	DAGC_LEG_NAME="${DAGC_LEG_NAME%Harness.sh}"
	[ -n "$DAGC_LEG_NAME" ] || continue
	DAGC_LEG_NAME="$( printf '%s' "$DAGC_LEG_NAME" | LC_ALL=C tr 'ABCDEFGHIJKLMNOPQRSTUVWXYZ' 'abcdefghijklmnopqrstuvwxyz' )"
	DAGC_LEG_LEVER="MDAT_$( printf '%s' "$DAGC_LEG_NAME" | LC_ALL=C tr 'abcdefghijklmnopqrstuvwxyz-' 'ABCDEFGHIJKLMNOPQRSTUVWXYZ_' )_HARNESS"
	DAGC_LEG_OVERRIDE="${!DAGC_LEG_LEVER}"
	if [ -n "$DAGC_LEG_OVERRIDE" ] ; then
		case "$DAGC_LEG_OVERRIDE" in
			.|..)
				echo "⛔ ERROR: DistroAgentsConsole: $DAGC_LEG_LEVER is not a harness filename: $DAGC_LEG_OVERRIDE" >&2
				exit 1
			;;
			/*)
				DAGC_LEG_FILE="$DAGC_LEG_OVERRIDE"
			;;
			*/*)
				echo "⛔ ERROR: DistroAgentsConsole: $DAGC_LEG_LEVER must be a bare filename in $DAGC_LEG_DIR, or an absolute path -- a relative path is refused, because it would resolve against $MMDAPP rather than against anything you named: $DAGC_LEG_OVERRIDE" >&2
				exit 1
			;;
			*)
				DAGC_LEG_FILE="$DAGC_LEG_DIR/$DAGC_LEG_OVERRIDE"
			;;
		esac
		if [ ! -f "$DAGC_LEG_FILE" ] ; then
			echo "⛔ ERROR: DistroAgentsConsole: $DAGC_LEG_LEVER=$DAGC_LEG_OVERRIDE names no such file: $DAGC_LEG_FILE" >&2
			exit 1
		fi
		if [ ! -x "$DAGC_LEG_FILE" ] ; then
			echo "⛔ ERROR: DistroAgentsConsole: $DAGC_LEG_LEVER=$DAGC_LEG_OVERRIDE names a file that is not executable: $DAGC_LEG_FILE" >&2
			exit 1
		fi
	fi
	DAGC_LEG_TABLE="$DAGC_LEG_TABLE$DAGC_LEG_NAME
$DAGC_LEG_FILE
"
done

## A leg's resolved file, rc 1 for no leg; `standard-v1` and `standardv1` both select it, hyphens ignored.
DagcLegFileFor(){
	local legSought="$1" legLine legPending=""
	case " $DAGC_VENDOR_CLIS " in
		*" $legSought "*) return 1 ;;
	esac
	[ -n "$legSought" ] || return 1
	while IFS= read -r legLine ; do
		[ -n "$legLine" ] || continue
		if [ -z "$legPending" ] ; then
			legPending="$legLine"
		else
			if [ "${legPending//-/}" = "${legSought//-/}" ] ; then
				printf '%s\n' "$legLine"
				return 0
			fi
			legPending=""
		fi
	done <<< "$DAGC_LEG_TABLE"
	return 1
}
DagcCliIsLeg(){
	DagcLegFileFor "$1" >/dev/null
}
## --cli-auto's order and the advertised set: the known CLIs, then every other leg, which is non-interactive only.
DAGC_SELECTABLE_CLIS="$DAGC_KNOWN_CLIS"
DAGC_SELECTABLE_NONINTERACTIVE="$DAGC_NONINTERACTIVE_CLIS"
DAGC_LEG_PENDING=""
while IFS= read -r DAGC_LEG_LINE ; do
	[ -n "$DAGC_LEG_LINE" ] || continue
	if [ -z "$DAGC_LEG_PENDING" ] ; then
		DAGC_LEG_PENDING="$DAGC_LEG_LINE"
		continue
	fi
	DAGC_LEG_SELECTABLE="$DAGC_LEG_PENDING"
	DAGC_LEG_PENDING=""
	case " $DAGC_SELECTABLE_NONINTERACTIVE " in
		*" $DAGC_LEG_SELECTABLE "*) ;;
		*) DAGC_SELECTABLE_NONINTERACTIVE="$DAGC_SELECTABLE_NONINTERACTIVE $DAGC_LEG_SELECTABLE" ;;
	esac
	case " $DAGC_SELECTABLE_CLIS " in
		*" $DAGC_LEG_SELECTABLE "*) ;;
		*) DAGC_SELECTABLE_CLIS="$DAGC_SELECTABLE_CLIS $DAGC_LEG_SELECTABLE" ;;
	esac
done <<< "$DAGC_LEG_TABLE"
## A leg has no binary, so a leg in the table is present; a -native name is present by its vendor binary.
DagcCliPresent(){
	if DagcCliIsLeg "$1" ; then
		return 0
	fi
	case "$1" in
		## A -native name is on no PATH: without these arms an installed vendor CLI reads as absent.
		claude-native) command -v claude >/dev/null 2>&1 ;;
		copilot-native) command -v copilot >/dev/null 2>&1 ;;
		grok-native) command -v grok >/dev/null 2>&1 ;;
		*) command -v "$1" >/dev/null 2>&1 ;;
	esac
}
DAGC_MANAGER="false"
while true ; do
	case "$1" in
		--manager)
			DAGC_MANAGER="true"
			shift
		;;
		--cli-auto)
			DAGC_CLI_AUTO="true"
			shift
		;;
		--cli-configured)
			DAGC_CLI_AUTO="true"
			DAGC_CLI_CONFIGURED="true"
			shift
		;;
		--cli)
			if [ -z "$2" ] ; then
				echo "⛔ ERROR: DistroAgentsConsole: --cli requires a value (known: $DAGC_SELECTABLE_CLIS)" >&2
				exit 1
			fi
			DAGC_CLI="$2"
			DAGC_CLI_GIVEN="true"
			DAGC_CLI_BY="--cli"
			shift 2
		;;
		*)
			break
		;;
	esac
done
## --manager opens the screen ahead of any CLI selection; it takes nothing after it and no --non-interactive.
if [ "$DAGC_MANAGER" = "true" ] || { [ "$1" = "--non-interactive" ] && [ "${2:-}" = "--manager" ] ; } ; then
	if [ "$1" = "--non-interactive" ] ; then
		echo "⛔ ERROR: DistroAgentsConsole: --manager starts the manager screen in a terminal, and --non-interactive starts a spawn with none: they cannot be given together. Nothing was started." >&2
		exit 1
	fi
	if [ $# -gt 0 ] ; then
		echo "⛔ ERROR: DistroAgentsConsole: --manager takes nothing after it (got: $1). Nothing was started." >&2
		exit 1
	fi
	DAGC_MANAGER_TOOLS="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
	if [ ! -x "$DAGC_MANAGER_TOOLS" ] ; then
		echo "⛔ ERROR: DistroAgentsConsole: --manager runs the tooling's own --manager, which needs $DAGC_MANAGER_TOOLS to be executable. Nothing was started." >&2
		exit 1
	fi
	exec "$BASH" "$DAGC_MANAGER_TOOLS" --manager
fi
## An interactive start with a terminal and no --cli is the screen too, whatever is configured (MAGIC.md).
if [ "$1" != "--non-interactive" ] && [ "$DAGC_CLI_GIVEN" != "true" ] && [ -t 0 ] && [ -t 1 ] ; then
	DAGC_MANAGER_TOOLS="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
	if [ ! -x "$DAGC_MANAGER_TOOLS" ] ; then
		echo "⛔ ERROR: DistroAgentsConsole: a start on a terminal that names no CLI (no --cli) is the manager screen, which runs the tooling's own --manager and needs $DAGC_MANAGER_TOOLS to be executable. Nothing was started. A vendor CLI's own console is started by its name: --cli <name>." >&2
		exit 1
	fi
	exec "$BASH" "$DAGC_MANAGER_TOOLS" --manager
fi
## --cli-auto takes the tier preset's CLI, else the first installed; --cli-configured stops at the preset, rc 5 for none.
if { [ "$DAGC_CLI_AUTO" = "true" ] || [ "$DAGC_CLI_GIVEN" != "true" ] ; } && ! { [ "$DAGC_CLI_GIVEN" = "true" ] && [ "$1" != "--non-interactive" ] ; } ; then
	DAGC_CLI_GIVEN="false"
	## The spawn proxy's own reading of the CLI; in a subshell, and tested so set -e does not kill on an unreadable scope.
	DAGC_CLI_SERVICE="$( . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.ReviewFlow.decl.include" && AgentsToolsReviewFlowReviewCliResolved "" )" || :
	[ "$DAGC_CLI_SERVICE" != "none" ] || DAGC_CLI_SERVICE=""
	if [ -n "$DAGC_CLI_SERVICE" ] ; then
		# Its name, its non-interactive capability and its presence in PATH are each checked below, at their own use site.
		DAGC_CLI="$DAGC_CLI_SERVICE"
		DAGC_CLI_GIVEN="true"
		DAGC_CLI_BY="SPAWN_TIER_NORMAL"
	elif [ "$DAGC_CLI_CONFIGURED" = "true" ] ; then
		## Every spawn service is named, so the error does not steer the choice.
		echo "⛔ ERROR: DistroAgentsConsole: no tier is set in this workspace (SPAWN_TIER_NORMAL), so no preset names the CLI service a spawn runs on. rc=5 means exactly this -- nothing was chosen to start, which is distinct from rc=1 (something was chosen and could not be started). Spawn an internal agent instead, or choose one of the spawn services and select it with --apply: DistroAgentsTools.fn.sh --owner-setup-claude --apply (this package's own Claude harness), or --owner-setup-claude-native (the vendor claude CLI as installed on this machine), or --owner-setup-copilot, or --owner-setup-copilot-native (the vendor copilot CLI as installed on this machine), or --owner-setup-grok (this package's own xAI Grok harness), or --owner-setup-scaleway." >&2
		exit 5
	else
		for DAGC_AUTO_CLI in $DAGC_SELECTABLE_CLIS ; do
			if [ "$1" == "--non-interactive" ] ; then
				case " $DAGC_SELECTABLE_NONINTERACTIVE " in
					*" $DAGC_AUTO_CLI "*) ;;
					*)
						continue
					;;
				esac
			fi
			if DagcCliPresent "$DAGC_AUTO_CLI" ; then
				DAGC_CLI="$DAGC_AUTO_CLI"
				DAGC_CLI_GIVEN="true"
				DAGC_CLI_BY="the PATH scan"
				break
			fi
		done
		if [ "$DAGC_CLI_GIVEN" != "true" ] && [ "$1" == "--non-interactive" ] ; then
			echo "⛔ ERROR: DistroAgentsConsole: --cli-auto found no supported non-interactive CLI in PATH (tried: $DAGC_SELECTABLE_NONINTERACTIVE)." >&2
			exit 1
		fi
	fi
fi
## A leg's -harness spelling is accepted though only its canonical name is advertised.
case " $DAGC_SELECTABLE_CLIS " in
	*" $DAGC_CLI "*) ;;
	*)
		if ! DagcCliIsLeg "$DAGC_CLI" ; then
			echo "⛔ ERROR: DistroAgentsConsole: unsupported --cli: $DAGC_CLI (known: $DAGC_SELECTABLE_CLIS)" >&2
			exit 1
		fi
	;;
esac
## An interactive start of a leg is the screen, however the leg was chosen; nothing else is started in its place.
if [ "$1" != "--non-interactive" ] && DagcCliIsLeg "$DAGC_CLI" ; then
	DAGC_MANAGER_TOOLS="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
	if [ ! -x "$DAGC_MANAGER_TOOLS" ] ; then
		echo "⛔ ERROR: DistroAgentsConsole: '$DAGC_CLI' is a harness leg (chosen by $DAGC_CLI_BY), and an interactive start of a leg is the manager screen, which runs the tooling's own --manager and needs $DAGC_MANAGER_TOOLS to be executable. Nothing was started." >&2
		exit 1
	fi
	exec "$BASH" "$DAGC_MANAGER_TOOLS" --manager
fi
if [ "$1" == "--non-interactive" ] ; then
	## The leg test too: a leg's other spelling is not in the advertised set.
	case " $DAGC_SELECTABLE_NONINTERACTIVE " in
		*" $DAGC_CLI "*) ;;
		*)
			if ! DagcCliIsLeg "$DAGC_CLI" ; then
				echo "⛔ ERROR: DistroAgentsConsole: --non-interactive is currently supported only for: $DAGC_SELECTABLE_NONINTERACTIVE (got: $DAGC_CLI)." >&2
				exit 1
			fi
		;;
	esac
fi
if [ "$DAGC_CLI_GIVEN" = "true" ] ; then
	DagcCliPresent "$DAGC_CLI" || {
		echo "⛔ ERROR: DistroAgentsConsole: '$DAGC_CLI' CLI not found in PATH -- install it first; it was selected explicitly (--cli, or the preset SPAWN_TIER_NORMAL names), so this does not fall back to a bash session." >&2
		exit 1
	}
elif ! DagcCliPresent "$DAGC_CLI" ; then
	for DAGC_FALLBACK_CLI in $DAGC_SELECTABLE_CLIS ; do
		if [ "$DAGC_FALLBACK_CLI" = "$DAGC_CLI" ] ; then
			continue
		fi
		if [ "$1" == "--non-interactive" ] ; then
			case " $DAGC_SELECTABLE_NONINTERACTIVE " in
				*" $DAGC_FALLBACK_CLI "*) ;;
				*)
					continue
				;;
			esac
		fi
		if DagcCliPresent "$DAGC_FALLBACK_CLI" ; then
			DAGC_CLI="$DAGC_FALLBACK_CLI"
			break
		fi
	done
	DagcCliPresent "$DAGC_CLI" || {
		## console-agents-bashrc.rc prints this reason and forgets it.
		export MDAT_CONSOLE_FALLBACK_REASON="no agent CLI was started: '$DAGC_CLI' and every other known CLI ($DAGC_SELECTABLE_CLIS) was looked for by 'command -v' in PATH and none was found."
		exec bash --rcfile "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/manager/console-agents-bashrc.rc" -i
	}
fi

## The binary exec'd: a leg's table file or a -native name's vendor binary; $DAGC_CLI stays the logical name.
if DagcCliIsLeg "$DAGC_CLI" ; then
	DAGC_CLI_EXEC="$( DagcLegFileFor "$DAGC_CLI" )"
else
	case "$DAGC_CLI" in
		claude-native) DAGC_CLI_EXEC="claude" ;;
		copilot-native) DAGC_CLI_EXEC="copilot" ;;
		grok-native) DAGC_CLI_EXEC="grok" ;;
		*)             DAGC_CLI_EXEC="$DAGC_CLI" ;;
	esac
fi

if command -v myx.common >/dev/null 2>&1 ; then
	MYX_AGENTMCP_TARGET_CWD="$MMDAPP" myx.common setup/agentMcp >/dev/null 2>&1 || :
fi

## Access roots: a flag with a verb takes read and write sets apart; one without takes the install fragment (MAGIC.md).
DAGC_ACCESS_FLAG=""
DAGC_ACCESS_WRITE_FLAG=""
if DagcCliIsLeg "$DAGC_CLI" ; then
	## Every leg reaches the same universal core, which parses these.
	DAGC_ACCESS_FLAG="--access-read-root"
	DAGC_ACCESS_WRITE_FLAG="--access-write-root"
else
	case "$DAGC_CLI" in
		## This vendor flag has no verb: a root granted to read is granted to write.
		copilot|copilot-native|claude|claude-native) DAGC_ACCESS_FLAG="--add-dir" ;;
	esac
fi
DAGC_ACCESS_ARGS=()
DAGC_ACCESS_GUARANTEED=0
DAGC_ACCESS_WILDCARD_TOTAL=0
DAGC_ACCESS_WILDCARD_ADDED=0
if [ -n "$DAGC_ACCESS_FLAG" ] && [ "${MDAT_SPAWN_BARE:-}" != "true" ] ; then
	DAGC_ACCESS_INCLUDE="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/client/AgentsTools.ClientAccessRoots.decl.include"
	if [ ! -f "$DAGC_ACCESS_INCLUDE" ] ; then
		echo "⛔ ERROR: DistroAgentsConsole: the access-root mechanism is missing: $DAGC_ACCESS_INCLUDE -- refusing rather than falling back to a rendered copy of it" >&2
		exit 1
	fi
	. "$DAGC_ACCESS_INCLUDE"
fi
## One append site, so read and write admit a root by one rule.
DagcAccessAppend(){
	type AgentsToolsClientAccessRoots > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/client/AgentsTools.ClientAccessRoots.decl.include"
	case "$( AgentsToolsClientAccessRootTag "$2" )" in
		own|explicit)
			DAGC_ACCESS_ARGS+=( "$1" "$2" )
			DAGC_ACCESS_GUARANTEED=$(( DAGC_ACCESS_GUARANTEED + 1 ))
		;;
		*)
			DAGC_ACCESS_WILDCARD_TOTAL=$(( DAGC_ACCESS_WILDCARD_TOTAL + 1 ))
			if [ -d "$2" ] ; then
				DAGC_ACCESS_ARGS+=( "$1" "$2" )
				DAGC_ACCESS_WILDCARD_ADDED=$(( DAGC_ACCESS_WILDCARD_ADDED + 1 ))
			fi
		;;
	esac
}
## A bare start is no member's and gets no member roots; any other with no member is the coordinator's.
if [ "${MDAT_SPAWN_BARE:-}" = "true" ] ; then
	MDAT_SPAWN_AGENT=""
else
	: "${MDAT_SPAWN_AGENT:=magic-coordinator}"
fi
## Unresolved, the member's own roots drop out of both sets, and a narrower grant looks like a full one.
if [ -n "$MDAT_SPAWN_AGENT" ] && [ -z "${MDAT_SKILLSET_ROOT:-}" ] ; then
	type AgentsToolsMemberWorkspace > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.MemberWorkspace.decl.include"
	type AgentsToolsMemberWorkspaceRoot > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.MemberWorkspace.Root.decl.include"
	AgentsToolsMemberWorkspaceRoot MDAT_SKILLSET_ROOT "$MMDAPP"
	if [ ! -d "$MDAT_SKILLSET_ROOT/$MDAT_SPAWN_AGENT" ] ; then
		DAGC_BROUGHT="$( AgentsToolsMemberWorkspaceSkillsetBring "$MDAT_SPAWN_AGENT" --agent 2> /dev/null )" || :
		[ -z "$DAGC_BROUGHT" ] || MDAT_SKILLSET_ROOT="${DAGC_BROUGHT%%$'\t'*}"
	fi
	export MDAT_SKILLSET_ROOT
fi
if [ "${MDAT_SPAWN_BARE:-}" = "true" ] ; then
	echo "# console: $DAGC_CLI is a bare run: no member, so no roots of one are added" >&2
	## The caller of a bare run may name the only roots it reaches (MDAT_SPAWN_ACCESS_ROOTS, a directory a line, `:ro` after one it only reads). A client that cannot be limited is not started on the wide set instead.
	if [ -n "${MDAT_SPAWN_ACCESS_ROOTS:-}" ] ; then
		[ -n "$DAGC_ACCESS_WRITE_FLAG" ] || { echo "⛔ ERROR: DistroAgentsConsole: $DAGC_CLI cannot be limited to roots, and the caller named some: refusing rather than starting it on the wide set" >&2 ; exit 1 ; }
		while IFS= read -r DAGC_ACCESS_LINE ; do
			case "$DAGC_ACCESS_LINE" in
				/*:ro) DAGC_ACCESS_ARGS+=( "$DAGC_ACCESS_FLAG" "${DAGC_ACCESS_LINE%:ro}" ) ;;
				/*) DAGC_ACCESS_ARGS+=( "$DAGC_ACCESS_FLAG" "$DAGC_ACCESS_LINE" "$DAGC_ACCESS_WRITE_FLAG" "$DAGC_ACCESS_LINE" ) ;;
			esac
		done <<< "$MDAT_SPAWN_ACCESS_ROOTS"
	fi
elif [ -n "$DAGC_ACCESS_WRITE_FLAG" ] ; then
	## The tooling by name, as every other caller of the access-root include has it.
	if ! type DistroAgentsTools >/dev/null 2>&1 ; then
		DistroAgentsTools(){ "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "$@" ; }
	fi
	## Granted directory roots only; captured with its status, so a failed producer refuses the spawn, never a short set.
	type AgentsToolsClientAccessRoots > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/client/AgentsTools.ClientAccessRoots.decl.include"
	if ! DAGC_ACCESS_ROOTS="$( AgentsToolsClientAccessMemberRoots "$MMDAPP" "$MDAT_SPAWN_AGENT" read 2>&1 )" ; then
		echo "⛔ ERROR: DistroAgentsConsole: the access-root set could not be computed, refusing rather than starting $DAGC_CLI on a partial set: $DAGC_ACCESS_ROOTS" >&2
		exit 1
	fi
	if ! DAGC_ACCESS_WRITE_ROOTS="$( AgentsToolsClientAccessMemberRoots "$MMDAPP" "$MDAT_SPAWN_AGENT" write 2>&1 )" ; then
		echo "⛔ ERROR: DistroAgentsConsole: the write-root set could not be computed, refusing rather than starting $DAGC_CLI on a partial set: $DAGC_ACCESS_WRITE_ROOTS" >&2
		exit 1
	fi
	while IFS= read -r DAGC_ACCESS_LINE ; do
		case "$DAGC_ACCESS_LINE" in /*) DagcAccessAppend "$DAGC_ACCESS_FLAG" "$DAGC_ACCESS_LINE" ;; esac
	done <<< "$DAGC_ACCESS_ROOTS"
	while IFS= read -r DAGC_ACCESS_LINE ; do
		case "$DAGC_ACCESS_LINE" in /*) DagcAccessAppend "$DAGC_ACCESS_WRITE_FLAG" "$DAGC_ACCESS_LINE" ;; esac
	done <<< "$DAGC_ACCESS_WRITE_ROOTS"
	## The sandbox is not named here: the harness adds it after the system text, which keeps the input cache (MAGIC.md).
	DAGC_MEMBER_SET="unresolved" ; [ -z "${MDAT_SKILLSET_ROOT:-}" ] || DAGC_MEMBER_SET="resolved"
	echo "# console: $DAGC_CLI access roots: $DAGC_ACCESS_GUARANTEED install-guaranteed + $DAGC_ACCESS_WILDCARD_ADDED of $DAGC_ACCESS_WILDCARD_TOTAL live-checked candidates existed, added; member set $DAGC_MEMBER_SET" >&2
elif [ -n "$DAGC_ACCESS_FLAG" ] ; then
	## Per member from the grants index, read-only places included; the install fragment serves where that fails.
	DAGC_ACCESS_BY_MEMBER=""
	type AgentsToolsClientAccessRoots > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/client/AgentsTools.ClientAccessRoots.decl.include"
	if DAGC_ACCESS_ROOTS="$( AgentsToolsClientAccessMemberRoots "$MMDAPP" "$MDAT_SPAWN_AGENT" read 2>/dev/null )" ; then
		DAGC_ACCESS_BY_MEMBER="$MDAT_SPAWN_AGENT"
		while IFS= read -r DAGC_ACCESS_LINE ; do
			case "$DAGC_ACCESS_LINE" in /*) DagcAccessAppend "$DAGC_ACCESS_FLAG" "$DAGC_ACCESS_LINE" ;; esac
		done <<< "$DAGC_ACCESS_ROOTS"
		echo "# console: $DAGC_CLI $DAGC_ACCESS_FLAG for $MDAT_SPAWN_AGENT: $DAGC_ACCESS_GUARANTEED install-guaranteed + $DAGC_ACCESS_WILDCARD_ADDED of $DAGC_ACCESS_WILDCARD_TOTAL live-checked candidates existed, added" >&2
	else
		echo "🙋 WARNING: DistroAgentsConsole: the roots $MDAT_SPAWN_AGENT is granted could not be read off the grants index, so $DAGC_CLI gets the install fragment instead" >&2
	fi
	DAGC_ACCESS_FRAGMENT="$MMDAPP/.claude/copilot-add-dir.fragment"
	if [ -z "$DAGC_ACCESS_BY_MEMBER" ] && [ -f "$DAGC_ACCESS_FRAGMENT" ] ; then
		while IFS= read -r DAGC_ACCESS_LINE ; do
			[ -n "$DAGC_ACCESS_LINE" ] || continue
			case "$DAGC_ACCESS_LINE" in
				--add-dir)
					## Old two-line format's marker; its path is the untagged arm below.
					continue
				;;
				own$'\t'/*|explicit$'\t'/*)
					DAGC_ACCESS_ARGS+=( "$DAGC_ACCESS_FLAG" "${DAGC_ACCESS_LINE#*$'\t'}" )
					DAGC_ACCESS_GUARANTEED=$(( DAGC_ACCESS_GUARANTEED + 1 ))
				;;
				wildcard$'\t'/*)
					DAGC_ACCESS_WILDCARD_PATH="${DAGC_ACCESS_LINE#*$'\t'}"
					DAGC_ACCESS_WILDCARD_TOTAL=$(( DAGC_ACCESS_WILDCARD_TOTAL + 1 ))
					if [ -d "$DAGC_ACCESS_WILDCARD_PATH" ] ; then
						DAGC_ACCESS_ARGS+=( "$DAGC_ACCESS_FLAG" "$DAGC_ACCESS_WILDCARD_PATH" )
						DAGC_ACCESS_WILDCARD_ADDED=$(( DAGC_ACCESS_WILDCARD_ADDED + 1 ))
					fi
				;;
				/*)
					## No recorded provenance, so never trusted unconditionally.
					DAGC_ACCESS_WILDCARD_TOTAL=$(( DAGC_ACCESS_WILDCARD_TOTAL + 1 ))
					if [ -d "$DAGC_ACCESS_LINE" ] ; then
						DAGC_ACCESS_ARGS+=( "$DAGC_ACCESS_FLAG" "$DAGC_ACCESS_LINE" )
						DAGC_ACCESS_WILDCARD_ADDED=$(( DAGC_ACCESS_WILDCARD_ADDED + 1 ))
					fi
				;;
			esac
		done < "$DAGC_ACCESS_FRAGMENT"
		if [ "$DAGC_ACCESS_GUARANTEED" -gt 0 ] || [ "$DAGC_ACCESS_WILDCARD_TOTAL" -gt 0 ] ; then
			echo "# console: $DAGC_CLI $DAGC_ACCESS_FLAG: $DAGC_ACCESS_GUARANTEED install-guaranteed + $DAGC_ACCESS_WILDCARD_ADDED of $DAGC_ACCESS_WILDCARD_TOTAL live-checked candidates existed, added" >&2
		fi
	fi
	## No verb on this flag: both halves alike, input/ read-only by its mode; the sandbox root stays ungranted.
	if [ -n "${MDAT_SPAWN_SANDBOX_ROOT:-}" ] ; then
		DagcAccessAppend "$DAGC_ACCESS_FLAG" "$MDAT_SPAWN_SANDBOX_ROOT/input"
		DagcAccessAppend "$DAGC_ACCESS_FLAG" "$MDAT_SPAWN_SANDBOX_ROOT/output"
	fi
fi

## The CLI's stored credentials into the environment only: never argv or log, and never an empty value.
if DagcCliIsLeg "$DAGC_CLI" ; then
	## The names come from the leg's own HARNESS_CREDENTIAL_NAMES, the declaration its refusal reads.
	DAGC_CLI_CREDENTIALS="$( LC_ALL=C awk -F= '
		$1 == "HARNESS_CREDENTIAL_NAMES" {
			sub( /^[^=]*=/, "", $0 )
			gsub( /[^A-Za-z0-9_]/, " ", $0 )
			credentialCount = split( $0, credentialParts, " " )
			credentialNames = ""
			for ( credentialIndex = 1 ; credentialIndex <= credentialCount ; credentialIndex ++ ) {
				if ( credentialParts[ credentialIndex ] !~ /^[A-Z][A-Z0-9_]*$/ ) { continue ; }
				if ( credentialNames != "" ) { credentialNames = credentialNames " " ; }
				credentialNames = credentialNames credentialParts[ credentialIndex ]
			}
			print credentialNames
			exit
		}
	' "$DAGC_CLI_EXEC" )" || DAGC_CLI_CREDENTIALS=""
	if [ -z "$DAGC_CLI_CREDENTIALS" ] ; then
		echo "🙋 WARNING: DistroAgentsConsole: harness leg '$DAGC_CLI' declares no HARNESS_CREDENTIAL_NAMES in $DAGC_CLI_EXEC -- this spawn exports no credential for it, and the leg's own refusal is what a caller will see" >&2
	fi
else
	## A vendor CLI takes no credential of ours: it runs on the machine's own sign-in.
	DAGC_CLI_CREDENTIALS=""
fi
for DAGC_CREDENTIAL_NAME in $DAGC_CLI_CREDENTIALS ; do
	type AgentsToolsConfigOption > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.ConfigOption.decl.include" || exit 1
	## Tested, not bare: set -e would kill the console on an unreadable scope.
	DAGC_CREDENTIAL_VALUE="$( AgentsToolsConfigOption magic-team --select "$DAGC_CREDENTIAL_NAME" 2>/dev/null )" || :
	[ -n "$DAGC_CREDENTIAL_VALUE" ] || continue
	export "$DAGC_CREDENTIAL_NAME=$DAGC_CREDENTIAL_VALUE"
done

## A leg's models: the parent's are dropped and the preset's exported; none named leaves the leg its own.
DagcHarnessModelExport(){
	type AgentsToolsConfigOption > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.ConfigOption.decl.include" || return 1
	local DAGC_MODEL_NAME DAGC_MODEL_VALUE
	for DAGC_MODEL_NAME in HARNESS_MODEL_LIGHT HARNESS_MODEL_MAIN ; do
		unset "$DAGC_MODEL_NAME"
		DAGC_MODEL_VALUE="$( AgentsToolsConfigOption magic-team --select "$DAGC_MODEL_NAME" 2>/dev/null )" || :
		[ -z "$DAGC_MODEL_VALUE" ] || export "$DAGC_MODEL_NAME=$DAGC_MODEL_VALUE"
	done
	return 0
}
## PRESET_INPUT_CACHE_TIME of the preset, 5m or 1h; none exported is the provider's 5m.
DagcHarnessCacheTimeExport(){
	type AgentsToolsConfigOption > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.ConfigOption.decl.include" || return 1
	local DAGC_CACHE_TIME DAGC_IMAGES
	unset HARNESS_INPUT_CACHE_TIME HARNESS_MODEL_TAKES_IMAGES
	DAGC_CACHE_TIME="$( AgentsToolsConfigOption magic-team --select HARNESS_INPUT_CACHE_TIME 2>/dev/null )" || :
	[ -z "$DAGC_CACHE_TIME" ] || export "HARNESS_INPUT_CACHE_TIME=$DAGC_CACHE_TIME"
	DAGC_IMAGES="$( AgentsToolsConfigOption magic-team --select HARNESS_MODEL_TAKES_IMAGES 2>/dev/null )" || :
	[ -z "$DAGC_IMAGES" ] || export "HARNESS_MODEL_TAKES_IMAGES=$DAGC_IMAGES"
	return 0
}
## PRESET_CONTEXT_MAX_SIZE of the preset: the token count at which a leg summarises and starts a fresh one.
DagcHarnessContextExport(){
	type AgentsToolsConfigOption > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.ConfigOption.decl.include" || return 1
	local DAGC_CONTEXT_SIZE
	unset PRESET_CONTEXT_MAX_SIZE
	DAGC_CONTEXT_SIZE="$( AgentsToolsConfigOption magic-team --select PRESET_CONTEXT_MAX_SIZE 2>/dev/null )" || :
	[ -z "$DAGC_CONTEXT_SIZE" ] || export "PRESET_CONTEXT_MAX_SIZE=$DAGC_CONTEXT_SIZE"
	return 0
}
## PRESET_EFFORT of the preset, exported as HARNESS_EFFORT; none exported sends no effort.
DagcHarnessEffortExport(){
	type AgentsToolsConfigOption > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.ConfigOption.decl.include" || return 1
	local DAGC_EFFORT
	unset HARNESS_EFFORT
	## The effort the board item of this spawn names (MDAT_SPAWN_EFFORT) wins over the preset's.
	[ -z "${MDAT_SPAWN_EFFORT:-}" ] || { export "HARNESS_EFFORT=$MDAT_SPAWN_EFFORT" ; return 0 ; }
	DAGC_EFFORT="$( AgentsToolsConfigOption magic-team --select HARNESS_EFFORT 2>/dev/null )" || :
	[ -z "$DAGC_EFFORT" ] || export "HARNESS_EFFORT=$DAGC_EFFORT"
	return 0
}
## PRESET_ENDPOINT_URL of the preset; a parent's is dropped, since it would move a leg off its own.
DagcHarnessEndpointExport(){
	type AgentsToolsConfigOption > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.ConfigOption.decl.include" || return 1
	local DAGC_ENDPOINT_URL
	unset HARNESS_ENDPOINT_URL
	DAGC_ENDPOINT_URL="$( AgentsToolsConfigOption magic-team --select HARNESS_ENDPOINT_URL 2>/dev/null )" || :
	[ -z "$DAGC_ENDPOINT_URL" ] || export "HARNESS_ENDPOINT_URL=$DAGC_ENDPOINT_URL"
	return 0
}
if DagcCliIsLeg "$DAGC_CLI" ; then
	DagcHarnessModelExport
	DagcHarnessCacheTimeExport
	DagcHarnessContextExport
	DagcHarnessEffortExport
	DagcHarnessEndpointExport
fi

## The probe only adds a key or warns, never refuses: MAGIC.md, "Claude sign-in".
if [ "$DAGC_CLI" = "claude-native" ] && case "$( claude auth status </dev/null 2>/dev/null | LC_ALL=C tr -d ' \t' )" in *'"loggedIn":false'*) true ;; *) false ;; esac ; then
	if [ "$1" == "--non-interactive" ] ; then
		type AgentsToolsConfigOption > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.ConfigOption.decl.include" || exit 1
		for DAGC_CREDENTIAL_NAME in ANTHROPIC_API_KEY CLAUDE_CODE_OAUTH_TOKEN ; do
			DAGC_CREDENTIAL_VALUE="$( AgentsToolsConfigOption magic-team --select "$DAGC_CREDENTIAL_NAME" 2>/dev/null )" || :
			[ -n "$DAGC_CREDENTIAL_VALUE" ] || continue
			export "$DAGC_CREDENTIAL_NAME=$DAGC_CREDENTIAL_VALUE"
			echo "# DistroAgentsConsole: claude reports itself not signed in, so the configured $DAGC_CREDENTIAL_NAME is used for this spawn" >&2
			break
		done
	else
		echo "🙋 WARNING: DistroAgentsConsole: claude reports itself not signed in -- sign in with /login once it starts" >&2
	fi
fi

## The proxy's session uuid joins hooks to its record; a CLI with no flag for it is warned about.
DAGC_SESSION_ID_ARGS=()
if [ -n "$MDAT_SPAWN_SESSION_ID" ] ; then
	## Resume continues the same transcript: claude by --resume, a leg from its kept context, else it refuses.
	if [ "${MDAT_SPAWN_RESUME:-false}" = "true" ] ; then
		case "$DAGC_CLI" in
			claude|claude-native)
				DAGC_SESSION_ID_ARGS=( --resume "$MDAT_SPAWN_SESSION_ID" )
			;;
			*)
				## A harness CLI resumes from the context its session kept (context.jsonl in the sandbox the proxy exported, else in the one the store names), the same transcript, not a new one.
				type AgentsToolsSessionStorePaths > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStore.Paths.decl.include"
				AgentsToolsSessionStorePathsSpawnedStoreDirInto DAGC_SPAWNED_STORE "${MMDAPP:-}"
				DAGC_RESUME_CONTEXT="${MDAT_SPAWN_SANDBOX_ROOT:-$DAGC_SPAWNED_STORE/$MDAT_SPAWN_SESSION_ID}/context.jsonl"
				if [ -n "${MMDAPP:-}" ] && [ -s "$DAGC_RESUME_CONTEXT" ] ; then
					export MDAT_HARNESS_RESUME_CONTEXT="$DAGC_RESUME_CONTEXT"
				else
					## The first failure is said: the harness's `.refused`, else the record's `end-reason`, else the log's last fault line.
					DagcResumeWhy=""
					for DAGC_RESUME_REFUSED in "${MDAT_SPAWN_SANDBOX_ROOT:-${MMDAPP:-}/.local/agents/spawned}/$MDAT_SPAWN_SESSION_ID/$MDAT_SPAWN_SESSION_ID.refused" \
						"${MDAT_SPAWN_SANDBOX_ROOT:-${MMDAPP:-}/.local/agents/spawned}/$MDAT_SPAWN_SESSION_ID.refused" ; do
						[ ! -s "$DAGC_RESUME_REFUSED" ] || IFS= read -r DagcResumeWhy < "$DAGC_RESUME_REFUSED" || :
						[ -z "$DagcResumeWhy" ] || break
					done
					DAGC_RESUME_RECORD="${MDAT_SPAWN_SANDBOX_ROOT:-${MMDAPP:-}/.local/agents/spawned}/$MDAT_SPAWN_SESSION_ID/$MDAT_SPAWN_SESSION_ID.spawn.md"
					[ -n "$DagcResumeWhy" ] || DagcResumeWhy="$( LC_ALL=C awk '$0 == "---" { if ( ++fenceCount > 1 ) { exit ; } ; next ; } fenceCount == 1 && index( $0, "end-reason: " ) == 1 { print substr( $0, 13 ) ; exit ; }' "$DAGC_RESUME_RECORD" 2>/dev/null )"
					## The console's own refusal lands in that log too, and is never read as the cause.
					if [ -z "$DagcResumeWhy" ] ; then
						DAGC_RESUME_LOG="$( LC_ALL=C awk '$0 == "---" { if ( ++fenceCount > 1 ) { exit ; } ; next ; } fenceCount == 1 && index( $0, "output-file: " ) == 1 { print substr( $0, 14 ) ; exit ; }' "$DAGC_RESUME_RECORD" 2>/dev/null )"
						[ ! -s "$DAGC_RESUME_LOG" ] || DagcResumeWhy="$( LC_ALL=C awk '( index( $0, "⛔ ERROR" ) > 0 || $0 ~ /: line [0-9]+: / ) && index( $0, "MDAT_SPAWN_RESUME is true" ) == 0 { faultLine = $0 ; } END { print faultLine ; }' "$DAGC_RESUME_LOG" 2>/dev/null )"
					fi
					echo "⛔ ERROR: DistroAgentsConsole: MDAT_SPAWN_RESUME is true but '$DAGC_CLI' has no --resume flag and no kept context at $DAGC_RESUME_CONTEXT -- refusing rather than starting a session that would look resumed and is not one. Why the run ended: ${DagcResumeWhy:-nothing recorded a reason for its end}" >&2
					exit 1
				fi
			;;
		esac
	## A review return forks the old native session under this spawn's id; only the vendor claude binary can.
	elif [ -n "${MDAT_SPAWN_RESUME_FROM:-}" ] ; then
		case "$DAGC_CLI" in
			claude|claude-native)
				if [ "$DAGC_CLI_EXEC" = "claude" ] ; then
					DAGC_SESSION_ID_ARGS=( --resume "$MDAT_SPAWN_RESUME_FROM" --fork-session --session-id "$MDAT_SPAWN_SESSION_ID" )
				fi
			;;
		esac
		if [ ${#DAGC_SESSION_ID_ARGS[@]} -eq 0 ] ; then
			echo "⛔ ERROR: DistroAgentsConsole: MDAT_SPAWN_RESUME_FROM is set but '$DAGC_CLI' is not the vendor claude binary, which alone can resume it -- refusing, so the caller starts a new process" >&2
			exit 1
		fi
	elif DagcCliIsLeg "$DAGC_CLI" || [ "$DAGC_CLI" = "claude" ] || [ "$DAGC_CLI" = "claude-native" ] || [ "$DAGC_CLI" = "copilot" ] || [ "$DAGC_CLI" = "copilot-native" ] ; then
		DAGC_SESSION_ID_ARGS=( --session-id "$MDAT_SPAWN_SESSION_ID" )
	else
		echo "🙋 WARNING: DistroAgentsConsole: MDAT_SPAWN_SESSION_ID is set but '$DAGC_CLI' has no --session-id flag -- this spawn runs without it, and its dispatch record will not join the agent's own session" >&2
	fi
fi

## The member name is checked by an enumerated set, never a range, before it enters JSON or a path (MAGIC.md).
DAGC_AGENT_ARGS=()
if [ -n "$MDAT_SPAWN_AGENT" ] ; then
	case "$MDAT_SPAWN_AGENT" in
		''|.|..)
			echo "⛔ ERROR: DistroAgentsConsole: MDAT_SPAWN_AGENT is not a bare member name: $MDAT_SPAWN_AGENT" >&2
			exit 1
		;;
	esac
	DAGC_AGENT_CHECK_REST="$MDAT_SPAWN_AGENT"
	while [ -n "$DAGC_AGENT_CHECK_REST" ] ; do
		DAGC_AGENT_CHECK_CHAR="${DAGC_AGENT_CHECK_REST%"${DAGC_AGENT_CHECK_REST#?}"}"
		DAGC_AGENT_CHECK_REST="${DAGC_AGENT_CHECK_REST#?}"
		case "$DAGC_AGENT_CHECK_CHAR" in
			a|b|c|d|e|f|g|h|i|j|k|l|m|n|o|p|q|r|s|t|u|v|w|x|y|z) ;;
			A|B|C|D|E|F|G|H|I|J|K|L|M|N|O|P|Q|R|S|T|U|V|W|X|Y|Z) ;;
			0|1|2|3|4|5|6|7|8|9) ;;
			-|_|.) ;;
			*)
				echo "⛔ ERROR: DistroAgentsConsole: MDAT_SPAWN_AGENT is not a bare member name: $MDAT_SPAWN_AGENT" >&2
				exit 1
			;;
		esac
	done
	if DagcCliIsLeg "$DAGC_CLI" ; then
		DAGC_AGENT_ARGS=( --agent "$MDAT_SPAWN_AGENT" )
	else
		case "$DAGC_CLI" in
			## claude-native runs the claude binary, so it takes claude's arm.
			claude|claude-native)
				DAGC_AGENTS_JSON="\"$MDAT_SPAWN_AGENT\":{\"description\":\"magic-team member $MDAT_SPAWN_AGENT\",\"prompt\":\"You are $MDAT_SPAWN_AGENT, a magic-team member. Read your own skill files before acting.\"}"
				## Session participants are agent types too, checked as one string before any is split into JSON.
				case "${MDAT_SPAWN_PARTICIPANTS:-}" in
					*[!a-zA-Z0-9_.\ -]*)
						echo "⛔ ERROR: DistroAgentsConsole: MDAT_SPAWN_PARTICIPANTS is not a list of bare member names: $MDAT_SPAWN_PARTICIPANTS" >&2
						exit 1
					;;
				esac
				for DAGC_PARTICIPANT in ${MDAT_SPAWN_PARTICIPANTS:-} ; do
					case "$DAGC_PARTICIPANT" in
						.|..)
							echo "⛔ ERROR: DistroAgentsConsole: MDAT_SPAWN_PARTICIPANTS is not a list of bare member names: $MDAT_SPAWN_PARTICIPANTS" >&2
							exit 1
						;;
						"$MDAT_SPAWN_AGENT") continue ;;
					esac
					DAGC_AGENTS_JSON="$DAGC_AGENTS_JSON,\"$DAGC_PARTICIPANT\":{\"description\":\"magic-team member $DAGC_PARTICIPANT\",\"prompt\":\"You are $DAGC_PARTICIPANT, a magic-team member. Read your own skill files before acting.\"}"
				done
				DAGC_AGENT_ARGS=(
					--agents "{$DAGC_AGENTS_JSON}"
					--agent "$MDAT_SPAWN_AGENT"
				)
			;;
			copilot)
				if [ -f "$HOME/.copilot/agents/$MDAT_SPAWN_AGENT.agent.md" ] ; then
					DAGC_AGENT_ARGS=( --agent "$MDAT_SPAWN_AGENT" )
				else
					echo "🙋 WARNING: DistroAgentsConsole: MDAT_SPAWN_AGENT is set but ~/.copilot/agents/$MDAT_SPAWN_AGENT.agent.md does not exist yet -- this spawn runs without --agent, and its hooks report the generic agent type rather than $MDAT_SPAWN_AGENT" >&2
				fi
			;;
			*)
				echo "🙋 WARNING: DistroAgentsConsole: MDAT_SPAWN_AGENT is set but '$DAGC_CLI' has no --agent/--agents flag -- this spawn runs without them, and its hooks report the generic agent type rather than $MDAT_SPAWN_AGENT" >&2
			;;
		esac
	fi
fi
## Taken: the session's own tools start further spawns from this environment, and none of them is for these participants.
unset MDAT_SPAWN_PARTICIPANTS

## claude -p is silent, so its stream goes through awk; backgrounded, not a pipeline, so the proxy can kill its PID.
DagcResumeEventTee(){
	local firstLine=""
	IFS= read -r firstLine || [ -n "$firstLine" ] || return 0
	case "$firstLine" in
		'{'*) : > "$MDAT_SPAWN_RESUME_EVENT_MARKER" ;;
	esac
	printf '%s\n' "$firstLine"
	cat
}
DagcRunClaudeStreaming(){
	type AgentsToolsConfigOption > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.ConfigOption.decl.include" || return 1
	local progressAwkPath streamAwkPath claudePid awkPid claudeStatus
	## Order matters: the formatter calls progressLineSafe() and does not define it.
	progressAwkPath="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/core/AgentsProgressLineSafe.awk"
	streamAwkPath="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsClaudeStreamJsonFormat.awk"
	## The transcript writer runs ahead of the formatter, which exits on the result line.
	local transcriptAwkArgs=()
	[ ! -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/transcript/AgentsSessionTranscriptFormat.awk" ] \
		|| [ ! -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsClaudeStreamJsonTranscript.awk" ] \
		|| transcriptAwkArgs=( -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/transcript/AgentsSessionTranscriptFormat.awk" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsClaudeStreamJsonTranscript.awk" )
	## A resume marks its first event, so a failure before it is told from a run.
	if [ -n "${MDAT_SPAWN_RESUME_EVENT_MARKER:-}" ] ; then
		exec 3> >( DagcResumeEventTee | LC_ALL=C awk -f "$progressAwkPath" ${transcriptAwkArgs[@]+"${transcriptAwkArgs[@]}"} -f "$streamAwkPath" )
	else
		exec 3> >( LC_ALL=C awk -f "$progressAwkPath" ${transcriptAwkArgs[@]+"${transcriptAwkArgs[@]}"} -f "$streamAwkPath" )
	fi
	awkPid=$!
	## $DAGC_CLI_EXEC is the binary; the preset's main model goes to it as --model.
	local DAGC_VENDOR_MODEL="" DAGC_VENDOR_MODEL_ARGS=()
	DAGC_VENDOR_MODEL="$( AgentsToolsConfigOption magic-team --select HARNESS_MODEL_MAIN 2>/dev/null )" || :
	[ -z "$DAGC_VENDOR_MODEL" ] || DAGC_VENDOR_MODEL_ARGS=( --model "$DAGC_VENDOR_MODEL" )
	"$DAGC_CLI_EXEC" --verbose --output-format stream-json ${DAGC_VENDOR_MODEL_ARGS[@]+"${DAGC_VENDOR_MODEL_ARGS[@]}"} ${DAGC_ACCESS_ARGS[@]+"${DAGC_ACCESS_ARGS[@]}"} ${DAGC_SESSION_ID_ARGS[@]+"${DAGC_SESSION_ID_ARGS[@]}"} ${DAGC_AGENT_ARGS[@]+"${DAGC_AGENT_ARGS[@]}"} ${DAGC_PROMPT_ARGS[@]+"${DAGC_PROMPT_ARGS[@]}"} "$1" >&3 &
	claudePid=$!
	## Trapped at once; the variable is emptied once waited for, as the pid may then be another's.
	trap '[ -n "$claudePid" ] && kill -TERM "$claudePid" 2>/dev/null' TERM INT
	exec 3>&-
	claudeStatus=0
	wait "$claudePid" || claudeStatus=$?
	while kill -0 "$claudePid" 2>/dev/null ; do
		claudeStatus=0
		wait "$claudePid" || claudeStatus=$?
	done
	claudePid=""
	wait "$awkPid" 2>/dev/null || :
	exit "$claudeStatus"
}

## copilot's memory tools stay hidden, as one token: the variadic spelling would swallow the arguments after it.
DAGC_POLICY_ARGS=()
if [ "$DAGC_CLI" = "copilot-native" ] ; then
	DAGC_POLICY_ARGS=( "--excluded-tools=store_memory,vote_memory" )
fi

if [ "$1" == "--non-interactive" ] ; then
	shift
	## No human answers this run, so the harness gates it as unattended.
	export MDAT_SESSION_UNATTENDED=true
	## A leg reads its prompt as trailing words, so it takes no -p; `--` closes claude's options.
	if DagcCliIsLeg "$DAGC_CLI" ; then
		DAGC_NONINTERACTIVE_PERM_FLAGS="" ; DAGC_PROMPT_ARGS=()
		type AgentsToolsConfigOption > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.ConfigOption.decl.include" || exit 1
		## Unset leaves the harness its own default tier.
		DAGC_HARNESS_TIER="$( AgentsToolsConfigOption magic-team --select SPAWN_HARNESS_TIER 2>/dev/null )" || :
		[ -z "$DAGC_HARNESS_TIER" ] || DAGC_PROMPT_ARGS=( --tier "$DAGC_HARNESS_TIER" )
	else
		case "$DAGC_CLI" in
			copilot|copilot-native)  DAGC_NONINTERACTIVE_PERM_FLAGS="--allow-all-tools" ; DAGC_PROMPT_ARGS=( -p ) ;;
			## claude-native takes no arm: the default is claude's shape, under either of its names.
			*)        DAGC_NONINTERACTIVE_PERM_FLAGS="" ; DAGC_PROMPT_ARGS=( -p -- ) ;;
		esac
	fi
	## The launch signal, on its own channel: the stdout line below shares a stream with the agent's own output.
	[ -z "$MDAT_SPAWN_LAUNCH_MARKER" ] || printf '%s\n' "$DAGC_CLI" > "$MDAT_SPAWN_LAUNCH_MARKER"
	## Gated on the vendor binary: `claude` is also a leg, which would read the streaming flags as its prompt.
	if [ $# -gt 0 ] ; then
		echo "DISTRO_CONSOLE_EXEC=$DAGC_CLI"
		if [ "$DAGC_CLI_EXEC" = "claude" ] ; then
			DagcRunClaudeStreaming "$*"
		fi
		exec "$DAGC_CLI_EXEC" $DAGC_NONINTERACTIVE_PERM_FLAGS ${DAGC_POLICY_ARGS[@]+"${DAGC_POLICY_ARGS[@]}"} ${DAGC_ACCESS_ARGS[@]+"${DAGC_ACCESS_ARGS[@]}"} ${DAGC_SESSION_ID_ARGS[@]+"${DAGC_SESSION_ID_ARGS[@]}"} ${DAGC_AGENT_ARGS[@]+"${DAGC_AGENT_ARGS[@]}"} ${DAGC_PROMPT_ARGS[@]+"${DAGC_PROMPT_ARGS[@]}"} "$*"
	fi
	echo "DISTRO_CONSOLE_EXEC=$DAGC_CLI"
	if [ "$DAGC_CLI_EXEC" = "claude" ] ; then
		DagcRunClaudeStreaming "$( cat )"
	fi
	exec "$DAGC_CLI_EXEC" $DAGC_NONINTERACTIVE_PERM_FLAGS ${DAGC_POLICY_ARGS[@]+"${DAGC_POLICY_ARGS[@]}"} ${DAGC_ACCESS_ARGS[@]+"${DAGC_ACCESS_ARGS[@]}"} ${DAGC_SESSION_ID_ARGS[@]+"${DAGC_SESSION_ID_ARGS[@]}"} ${DAGC_AGENT_ARGS[@]+"${DAGC_AGENT_ARGS[@]}"} ${DAGC_PROMPT_ARGS[@]+"${DAGC_PROMPT_ARGS[@]}"} "$( cat )"
fi

echo "DISTRO_CONSOLE_EXEC=$DAGC_CLI"
exec "$DAGC_CLI_EXEC" ${DAGC_POLICY_ARGS[@]+"${DAGC_POLICY_ARGS[@]}"} ${DAGC_ACCESS_ARGS[@]+"${DAGC_ACCESS_ARGS[@]}"} ${DAGC_SESSION_ID_ARGS[@]+"${DAGC_SESSION_ID_ARGS[@]}"} ${DAGC_AGENT_ARGS[@]+"${DAGC_AGENT_ARGS[@]}"} "$@"
