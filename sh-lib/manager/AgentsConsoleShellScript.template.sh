#!/usr/bin/env bash

set -e

## Where the PATH holds no `bash`, the directory of the bash this runs in goes at its END, once, so every child
## that names `bash` finds this one; where one is found nothing changes, and nothing on the PATH is ever shadowed.
case "$BASH" in /*/bash) command -v bash > /dev/null 2>&1 || { PATH="${PATH:+$PATH:}${BASH%/*}" ; export PATH ; } ;; esac

if [ -z "$MMDAPP" ] || [ ! -d "$MMDAPP" ] ; then
	MMDAPP="$( ( cd "$( dirname "$0" )" && pwd ) )" || MMDAPP=""
	if [ -z "$MMDAPP" ] ; then
		echo "⛔ ERROR: cannot resolve this console's own directory from '$0'." >&2
		exit 1
	fi
fi

[ -d "$MMDAPP/.local" ] || ( echo "⛔ ERROR: expecting '$MMDAPP/.local' directory." >&2 && exit 1 )

MDLT_CONSOLE_ORIGIN="$( ( \
	. "$MMDAPP/.local/MDLT.settings.env" ; \
	echo "${MDLT_CONSOLE_ORIGIN:-.local}" \
) )"
MDLC_INMODE="${MDLT_CONSOLE_ORIGIN#$MMDAPP/}"
case "$MDLC_INMODE" in
	.local)
		export MDLT_ORIGIN="$MMDAPP/.local"
		export MDLT_OPTION="--run-from-.local"
	;;
	source)
		if [ -f "$MMDAPP/source/myx/myx.distro-agents/sh-lib/harness/AgentsContext.include" ] ; then
			export MDLT_ORIGIN="$MMDAPP/$MDLC_INMODE"
			export MDLT_OPTION="--run-from-source"
		else
			export MDLT_ORIGIN="$MMDAPP/.local"
			export MDLT_OPTION="--run-from-.local"
		fi
	;;
	/*)
		if [ -f "$MDLC_INMODE/myx/myx.distro-agents/sh-lib/harness/AgentsContext.include" ] ; then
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
if [ ! -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.include" ] ; then
	echo "⛔ ERROR: AgentsContext.SetInputSpec: can't find/detect origin, spec: $MDLT_CONSOLE_ORIGIN, origin: $MDLT_ORIGIN" >&2
	exit 1
fi

cd "$MMDAPP"
export MMDAPP

DAGC_KNOWN_CLIS="copilot copilot-native claude claude-native grok grok-native scaleway"
## claude-native is the VENDOR claude CLI under its own name. It is listed
## after claude deliberately: this string is also the --cli-auto scan order,
## and the scan takes the first PRESENT one, so a machine carrying the vendor
## binary must not have claude-native selected ahead of claude by accident.
## Its binary is `claude`, not its own name -- see DagcCliPresent() and the
## DAGC_CLI_EXEC case below, which are the two places that difference lives.
## scaleway added here on a real, live-confirmed round-trip through this
## console itself (--cli scaleway --non-interactive, end to end) -- not
## speculatively. It has no interactive shape at all (no real binary, no
## REPL; the harness runs one request/response tool-calling cycle and
## exits), which is exactly why it belongs in this list and nowhere else:
## grok-native is the opposite case (a real interactive binary, not yet proven
## non-interactive), scaleway is proven non-interactive and categorically
## cannot be the other thing. See MAGIC.md.
DAGC_NONINTERACTIVE_CLIS="copilot copilot-native claude claude-native grok scaleway"
DAGC_CLI="copilot"
DAGC_CLI_GIVEN="false"
DAGC_CLI_AUTO="false"
DAGC_CLI_CONFIGURED="false"
## Where DAGC_CLI came from, for the message the console prints when it cannot start it.
DAGC_CLI_BY="the default"
## ---- harness legs, one mechanism for every provider ---------------------
## A harness leg is a FILE, not a name in a list. sh-lib/harness/Agents<Name>Harness.sh
## IS the leg <name>: it declares one provider's endpoint, models, wire and
## credential names, then execs the universal core which holds the logic.
## Adding a leg -- deepseek, or any future one -- is adding that one file, and
## no name in this console changes.
##
## What marks a file as a leg is that it DECLARES HARNESS_PROVIDER_NAME. The
## core only reads that variable, so the same glob that finds every leg leaves
## the core out by a property of the file rather than by its name.
##
## The leg's filename IS its selection name: `claude`, `copilot`, `grok` and `scaleway`
## each select this package's own harness leg for that service. DAGC_VENDOR_CLIS
## is the complement -- the names that mean the vendor's own CLI, which is what
## `-native` says. It wins over leg resolution, so a leg can never shadow a
## vendor name, and none of the seven names in this file needs an arm of its own
## anywhere below.
##
## MDAT_<NAME>_HARNESS, per leg, points that one leg at a different file: one
## workspace runs a candidate implementation while every other workspace
## sharing this same MDLT_ORIGIN tree keeps the default, which is what makes a
## candidate testable for real without promoting it everywhere at once.
## MDAT_SCALEWAY_HARNESS is that variable for the scaleway leg and is
## unchanged; its name is now derived, so a new leg gets the same lever free.
##
## Two accepted shapes for that value, and why only these:
##  - a bare filename (no '/'), taken from this package's own sh-lib/harness/ -- the
##    normal case, since the harness variants worth selecting ship there. A
##    value with no slash in it cannot traverse anywhere, so it needs no
##    containment check of its own.
##  - an absolute path, for a candidate harness still being developed outside
##    the package tree. Deliberately allowed rather than confined to sh-lib/harness/:
##    the point of this variable is trying an implementation before it is
##    promoted, and that work does not always happen inside the package.
## A relative path containing '/' is refused rather than resolved, since it
## would silently resolve against $MMDAPP (this script cd's there above) --
## not against anything the caller writing "../x/harness.sh" meant.
##
## Whichever shape it takes, the file must exist and be executable, checked
## here at the top so a bad value fails on its own name. Otherwise it would
## surface far downstream: as an exec "not found", or -- worse, because it is
## silent -- as that leg reported absent by DagcCliPresent() and quietly
## skipped by --cli-auto, which is indistinguishable from it simply not being
## installed. An unset variable reaches none of this.
DAGC_VENDOR_CLIS="copilot-native claude-native grok-native"
DAGC_LEG_DIR="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness"
## Leg name, then its resolved file, one per line. Resolved ONCE here, so every
## later site -- presence, exec, access flag, credential names, prompt shape --
## reads the SAME path that was checked for. Presence-checking one file while
## exec'ing another is exactly how a console reports a CLI as available and
## then fails to start it.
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

## The one place a name becomes a leg: prints that leg's resolved file, or
## returns 1 for every name that is not one. Name and file are two lines rather
## than one delimited line, because a path may legally contain any separator a
## single line would have to choose.
## BOTH SPELLINGS OF A CLI SERVICE'S NAME SELECT ITS LEG: the table names a leg
## by its file, lowercased with no hyphen (`standardv1`), while the CLI services
## list and --spawn-cli-service carry the service's own name (`standard-v1`). A
## preset is a user's named configuration and names its service by that name.
## A name is matched with its hyphens taken out on both sides, so neither
## spelling misses the leg and no arm below lists spellings of its own.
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
## The auto-scan order, and the set this console advertises. DAGC_KNOWN_CLIS
## above stays the explicit ranking, unchanged and still mirrored by
## AgentsTools.Owner.include; every discovered leg not already named there is
## appended AFTER it, so a new leg joins --cli-auto at the tail without an edit
## and no existing name moves position.
## Every leg is non-interactive-capable and interactive-incapable, by
## construction: no binary, no REPL, one request/response tool-calling cycle to
## completion and exit. So the same append builds the non-interactive set,
## whose vendor-CLI half stays DAGC_NONINTERACTIVE_CLIS, unchanged.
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
## A leg has no real binary at all -- `command -v scaleway` can never succeed on
## any machine, and nor can any other leg's name -- so every presence check for
## one goes through its file instead, exactly as `--owner-setup-scaleway`'s own
## install-probe already had to (a file test, not a PATH lookup; see
## AgentsTools.Owner.include and MAGIC.md). The leg table is built from files
## that exist, so membership IS presence.
DagcCliPresent(){
	if DagcCliIsLeg "$1" ; then
		return 0
	fi
	case "$1" in
		## claude-native's BINARY is `claude`; its own name is on no PATH. Without
		## this arm the default below would run `command -v claude-native`, find
		## nothing, and report the vendor CLI absent on a machine where it is
		## installed -- which --cli-auto reads as "not installed" and skips
		## silently, indistinguishable from it really being missing.
		claude-native) command -v claude >/dev/null 2>&1 ;;
		copilot-native) command -v copilot >/dev/null 2>&1 ;;
		grok-native) command -v grok >/dev/null 2>&1 ;;
		*) command -v "$1" >/dev/null 2>&1 ;;
	esac
}
## Every bash console this file opens goes through here, so each one says why.
## console-agents-bashrc.rc prints the reason and forgets it.
DagcExecBashConsole(){ ## the reason this is a bash console and not an agent CLI
	export MDAT_CONSOLE_FALLBACK_REASON="$1"
	exec bash --rcfile "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/manager/console-agents-bashrc.rc" -i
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
## --manager starts the manager screen in place of any agent CLI, whatever CLI service is
## configured: nothing of a CLI is selected or started for it, so it is taken here, ahead of
## the selection. It runs the tooling's own --manager, which says why where the screen
## cannot start (no terminal, a Python with no curses module). It is no spawn and takes
## nothing after it: with --non-interactive, in either order, it is refused.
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
## THE DEFAULT OF AN INTERACTIVE START is the manager screen as well, in every setup, one whose
## CLI service is a vendor CLI among them: a start that is no spawn (no --non-interactive),
## names no CLI (no --cli) and has a terminal on its input and on its output, which is the
## screen's own test of one. --cli-auto and --cli-configured name no CLI, so Agents
## --start-console, which puts --cli-auto first, opens the screen as a plain start does. A
## vendor's own console is started only where it is named: --cli claude-native here, Agents
## --start-console --cli claude-native there. Taken here, ahead of the selection, as --manager
## is: the screen needs no CLI, so nothing of one is read, and a setup with no service, or with
## one that cannot start, opens it too. Words after the flags are not handed on, as for a leg
## below. With no terminal this is not taken and the start goes on as it always did: the
## selection, then the leg's screen entry, which says in one line that it needs a terminal, or
## the vendor CLI that is configured.
if [ "$1" != "--non-interactive" ] && [ "$DAGC_CLI_GIVEN" != "true" ] && [ -t 0 ] && [ -t 1 ] ; then
	DAGC_MANAGER_TOOLS="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
	if [ ! -x "$DAGC_MANAGER_TOOLS" ] ; then
		echo "⛔ ERROR: DistroAgentsConsole: a start on a terminal that names no CLI (no --cli) is the manager screen, which runs the tooling's own --manager and needs $DAGC_MANAGER_TOOLS to be executable. Nothing was started. A vendor CLI's own console is started by its name: --cli <name>." >&2
		exit 1
	fi
	exec "$BASH" "$DAGC_MANAGER_TOOLS" --manager
fi
# --cli-auto takes the CLI service of the preset the tier names, where a tier is set, else the first installed known CLI.
# --cli-configured takes the same preset and stops there: no tier, or no CLI service in its preset, means no external CLI
# was chosen, which is a different answer from "none could be started" and is reported as rc=5 so a caller can branch on it.
## An explicit --cli on an interactive start is the person's own choice and is honoured: it skips this block,
## which would otherwise replace it with the tier's preset or the scan whenever --cli-auto came first
## (Agents --start-console always puts it first). A spawn (--non-interactive) takes the block as before.
if { [ "$DAGC_CLI_AUTO" = "true" ] || [ "$DAGC_CLI_GIVEN" != "true" ] ; } && ! { [ "$DAGC_CLI_GIVEN" = "true" ] && [ "$1" != "--non-interactive" ] ; } ; then
	DAGC_CLI_GIVEN="false"
	## Read by the one function the spawn proxy resolves a spawn's CLI with before its
	## event-track start post (AgentsReviewCliResolved, AgentsTools.ReviewFlow.include), so
	## the CLI that post names and the one started here are one reading; `none` is unset.
	## In a subshell, so nothing it defines stays here. Tested, not bare: set -e would kill
	## the console on an unreadable scope instead of falling through to the scan below.
	DAGC_CLI_SERVICE="$( . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.ReviewFlow.include" && AgentsReviewCliResolved "" )" || DAGC_CLI_SERVICE=""
	[ "$DAGC_CLI_SERVICE" != "none" ] || DAGC_CLI_SERVICE=""
	if [ -n "$DAGC_CLI_SERVICE" ] ; then
		# Its name, its non-interactive capability and its presence in PATH are each checked below, at their own use site.
		DAGC_CLI="$DAGC_CLI_SERVICE"
		DAGC_CLI_GIVEN="true"
		DAGC_CLI_BY="SPAWN_TIER_NORMAL"
	elif [ "$DAGC_CLI_CONFIGURED" = "true" ] ; then
		## Every spawn service is named, not one of them. This error reaches a
		## workspace that has chosen NOTHING yet, so naming a single flag steers
		## that choice by whichever name an error string happened to carry --
		## a policy nobody decided, expressed as an example. The reader picks.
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
## One membership test over the computed set, rather than a literal arm listing
## every provider: the set already carries every vendor CLI and every leg, and
## a leg's own -harness spelling is accepted here even though only its canonical
## name is advertised above.
case " $DAGC_SELECTABLE_CLIS " in
	*" $DAGC_CLI "*) ;;
	*)
		if ! DagcCliIsLeg "$DAGC_CLI" ; then
			echo "⛔ ERROR: DistroAgentsConsole: unsupported --cli: $DAGC_CLI (known: $DAGC_SELECTABLE_CLIS)" >&2
			exit 1
		fi
	;;
esac
## An interactive launch (no --non-interactive) of a harness leg (claude, copilot, grok,
## scaleway) starts the manager screen, however the leg was chosen: by the tier's preset,
## by --cli or by the PATH scan. A leg has no interactive shape of its own, and every
## session is interactive through Slack, so the console keeps no interactive root session:
## the root session is one more session, started from the screen as any other. The screen
## is run exactly as --manager runs it, by the tooling's own --manager, which says
## why in one line and ends with status 1 where it cannot start (no terminal, a Python
## with no curses module): no root harness, no vendor binary and no bash console is
## started in its place. Words after the flags are not handed on: the screen takes none,
## as the root harness took none. A vendor CLI, a -native name, is what an interactive
## start runs where --cli names it, and where a start with no terminal has it configured
## (THE DEFAULT OF AN INTERACTIVE START, above); a spawn (--non-interactive) runs its leg
## as before.
if [ "$1" != "--non-interactive" ] && DagcCliIsLeg "$DAGC_CLI" ; then
	DAGC_MANAGER_TOOLS="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
	if [ ! -x "$DAGC_MANAGER_TOOLS" ] ; then
		echo "⛔ ERROR: DistroAgentsConsole: '$DAGC_CLI' is a harness leg (chosen by $DAGC_CLI_BY), and an interactive start of a leg is the manager screen, which runs the tooling's own --manager and needs $DAGC_MANAGER_TOOLS to be executable. Nothing was started." >&2
		exit 1
	fi
	exec "$BASH" "$DAGC_MANAGER_TOOLS" --manager
fi
if [ "$1" == "--non-interactive" ] ; then
	## The leg test comes first, and is not covered by the set above: that set
	## advertises each leg under ONE name, while a leg is selectable under its
	## -harness spelling too. Testing membership alone would refuse the alias
	## this console itself accepted at the --cli gate, two branches earlier.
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
	if DagcCliPresent "$DAGC_CLI" ; then
		:
	else
		DagcExecBashConsole "no agent CLI was started: '$DAGC_CLI' and every other known CLI ($DAGC_SELECTABLE_CLIS) was looked for by 'command -v' in PATH and none was found."
	fi
fi

## The actual argv[0] `exec` below reaches for. A vendor CLI's own name IS the
## binary; a leg's is not -- `claude`, `copilot`, `grok` and `scaleway` name files, not
## PATH -- so the leg branch is the one substitution point where the harness
## script stands in for the name. `$DAGC_CLI` itself stays the logical name
## everywhere else in this file (DISTRO_CONSOLE_EXEC=, the credential/flag
## branches, the warnings), so reporting and dispatch never disagree about what
## was selected. The harness file is NOT re-derived here: it is whatever the leg
## table resolved at the top of this file, the same value DagcCliPresent()
## tested, so the file this exec's is always the file that was checked for.
if DagcCliIsLeg "$DAGC_CLI" ; then
	DAGC_CLI_EXEC="$( DagcLegFileFor "$DAGC_CLI" )"
else
	case "$DAGC_CLI" in
		## The name whose binary is not itself. `claude-native` exists to say
		## WHICH claude is meant once this package ships a claude leg of its own; the
		## thing it launches is still the vendor binary, spelled `claude`. This arm is
		## what stops the exec below reaching for a `claude-native` that is on no PATH.
		claude-native) DAGC_CLI_EXEC="claude" ;;
		copilot-native) DAGC_CLI_EXEC="copilot" ;;
		grok-native) DAGC_CLI_EXEC="grok" ;;
		*)             DAGC_CLI_EXEC="$DAGC_CLI" ;;
	esac
fi

if command -v myx.common >/dev/null 2>&1 ; then
	MYX_AGENTMCP_TARGET_CWD="$MMDAPP" myx.common setup/agentMcp >/dev/null 2>&1 || :
fi

## The team's own access-root set. Where this client's flag carries a verb the set
## comes from this package's own definition, AgentsTools.ClientAccessRoots.include,
## and read and write are rendered separately. Where the flag carries no verb the
## launch fragment beside it still serves that client's own integration, unchanged.
## own/explicit are install-guaranteed and trusted unconditionally; wildcard and
## untagged carry no provenance and are existence-checked at spawn, since a root
## that does not exist fails the whole spawn.
## Why the split is rendered at all: with no write flag the core makes writes exactly
## as wide as reads, so the first caller to pass one write root collapses every other
## write in the same call and still reports success.
DAGC_ACCESS_FLAG=""
DAGC_ACCESS_WRITE_FLAG=""
if DagcCliIsLeg "$DAGC_CLI" ; then
	## One spelling for every leg: they all reach the same universal core, which
	## is what parses it, so this is a property of the harness and not of a provider.
	DAGC_ACCESS_FLAG="--access-read-root"
	DAGC_ACCESS_WRITE_FLAG="--access-write-root"
else
	case "$DAGC_CLI" in
		## One flag, no verb, so a root granted for reading is granted for writing.
		## That is this vendor CLI's own interface and not a gap here.
		copilot|copilot-native|claude|claude-native) DAGC_ACCESS_FLAG="--add-dir" ;;
	esac
fi
DAGC_ACCESS_ARGS=()
DAGC_ACCESS_GUARANTEED=0
DAGC_ACCESS_WILDCARD_TOTAL=0
DAGC_ACCESS_WILDCARD_ADDED=0
if [ -n "$DAGC_ACCESS_FLAG" ] ; then
	DAGC_ACCESS_INCLUDE="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/client/AgentsTools.ClientAccessRoots.include"
	if [ ! -f "$DAGC_ACCESS_INCLUDE" ] ; then
		echo "⛔ ERROR: DistroAgentsConsole: the access-root mechanism is missing: $DAGC_ACCESS_INCLUDE -- refusing rather than falling back to a rendered copy of it" >&2
		exit 1
	fi
	. "$DAGC_ACCESS_INCLUDE"
fi
## One append site for both sets, so no root is admitted by one rule on the read
## side and a different one on the write side.
DagcAccessAppend(){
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
## A start that is bare (MDAT_SPAWN_BARE=true, --manager-spawn-agent) is no member's: it names none, and no roots of one are computed. Any other start without a member is the
## coordinator's, as it was.
if [ "${MDAT_SPAWN_BARE:-}" = "true" ] ; then
	MDAT_SPAWN_AGENT=""
else
	: "${MDAT_SPAWN_AGENT:=magic-coordinator}"
fi
## THE MEMBER'S OWN FOLDER, resolved here for this start (S12 row 16): no launch hands a member set root on, so the console
## resolves it before the member's roots are computed below. A member set up here reads this workspace's view. A member set up
## only in another workspace on this machine is looked up in the machine's members index, as the spawn proxy looked it up.
## Unresolved, the member's own roots drop out of both sets, and a narrower grant looks exactly like a full one.
if [ -n "$MDAT_SPAWN_AGENT" ] && [ -z "${MDAT_SKILLSET_ROOT:-}" ] ; then
	type AgentsToolsMemberSkillsetBring > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.MemberWorkspace.include"
	AgentsToolsSkillsetRootInto MDAT_SKILLSET_ROOT "$MMDAPP"
	if [ ! -d "$MDAT_SKILLSET_ROOT/$MDAT_SPAWN_AGENT" ] ; then
		DAGC_BROUGHT="$( AgentsToolsMemberSkillsetBring "$MDAT_SPAWN_AGENT" --agent 2> /dev/null )" || DAGC_BROUGHT=""
		[ -z "$DAGC_BROUGHT" ] || MDAT_SKILLSET_ROOT="${DAGC_BROUGHT%%$'\t'*}"
	fi
	export MDAT_SKILLSET_ROOT
fi
if [ "${MDAT_SPAWN_BARE:-}" = "true" ] ; then
	echo "# console: $DAGC_CLI is a bare run: no member, so no roots of one are added" >&2
elif [ -n "$DAGC_ACCESS_WRITE_FLAG" ] ; then
	## The tooling by name, as every other caller of the access-root include has it.
	if ! type DistroAgentsTools >/dev/null 2>&1 ; then
		DistroAgentsTools(){ "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "$@" ; }
	fi
	## Reads and writes are the roots this member is granted, off the grants index: its floor
	## and standing rows that name a whole directory, never every member's and never all of
	## source/ unless granted. A row with a wildcard inside (the source docs floor) is no
	## root; the core asks the grants for such a call, and records a refusal, read or write.
	## Captured with its status and stderr, so a failed producer refuses the spawn with
	## its reason: read through the herestring directly, a short set passes as whole.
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
	## This spawn's own sandbox is NOT named on the flags here. The universal harness appends it to the run's roots itself, AFTER it
	## has taken the roots the system text names (AgentsUniversalHarness.sh, the block after harnessSystemRoots): the sandbox's input/
	## is readable and its output/ writable there, and the task block of the first message names them (harnessRunNotes). Passed here it
	## would enter the system text, and a path of this run alone in the system text ends the input token cache at it: measured, two
	## identical spawns' requests first differed inside the system message, at this path (F10.7). The sandbox ROOT itself is granted on
	## neither side on purpose: the session tracking file lives there, and a record the session can reach is one it can forge.
	## The non-leg branch below still names it, because a client CLI has no harness of ours to append it.
	## Said because a partial set is otherwise silent: the member roots drop out
	## where the skillset root is unresolved, and a narrower grant then looks
	## exactly like a full one.
	DAGC_MEMBER_SET="unresolved" ; [ -z "${MDAT_SKILLSET_ROOT:-}" ] || DAGC_MEMBER_SET="resolved"
	echo "# console: $DAGC_CLI access roots: $DAGC_ACCESS_GUARANTEED install-guaranteed + $DAGC_ACCESS_WILDCARD_ADDED of $DAGC_ACCESS_WILDCARD_TOTAL live-checked candidates existed, added; member set $DAGC_MEMBER_SET" >&2
elif [ -n "$DAGC_ACCESS_FLAG" ] ; then
	## Per member: every root this member may read or write, off the grants index, so reads
	## there need no prompt; the hooks still decide every call. copilot gets the same set, a
	## read-only place included: its flag takes no verb, and leaving a place out would leave
	## the member unable to work there at all. Best effort: where the index cannot be had,
	## the install fragment below serves, as before.
	DAGC_ACCESS_BY_MEMBER=""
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
	## The sandbox on a flag that carries no verb: both halves are granted alike, and input/
	## stays read-only by its own file mode, set when it is filled. The root stays ungranted.
	if [ -n "${MDAT_SPAWN_SANDBOX_ROOT:-}" ] ; then
		DagcAccessAppend "$DAGC_ACCESS_FLAG" "$MDAT_SPAWN_SANDBOX_ROOT/input"
		DagcAccessAppend "$DAGC_ACCESS_FLAG" "$MDAT_SPAWN_SANDBOX_ROOT/output"
	fi
fi

## The selected CLI's own credential variables, out of this workspace's config
## and into the environment the exec below inherits. Nothing else hands a
## spawned CLI a credential -- the spawn proxy passes only MMDAPP -- so without
## this a workspace can be fully set up and still start an agent that cannot
## authenticate. Each name is the CLI's own documented variable, so the stored
## key and the exported name are one string. Only a non-empty stored value is
## exported: an empty one reads as set to the CLI and would defeat its own
## keychain or credential-store login on a machine configured that way. The
## value moves through a shell variable into a builtin export, so it reaches no
## process argv, no log and no output.
if DagcCliIsLeg "$DAGC_CLI" ; then
	## A leg declares its own credential names, in HARNESS_CREDENTIAL_NAMES, and
	## the universal core refuses by that same declaration when none of them is
	## set. Reading the names out of the leg file is what keeps the gate a caller
	## meets and the names exported here one single statement -- a console copy
	## per provider is how the two drift, and a leg whose key is never exported
	## fails at the gate for a reason that is true of the console, not of the key.
	## Only upper-case tokens are taken, so a declaration reading
	## "ANTHROPIC_API_KEY OPENAI_API_KEY" yields the two names and not the words.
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
	## Every remaining name here is a vendor CLI, and none of them takes a
	## credential from us: a -native CLI runs on the machine's own sign-in, and
	## grok-native has no credential of ours either. The arms that once named
	## ANTHROPIC_API_KEY and COPILOT_GITHUB_TOKEN for `claude` and `copilot`
	## are gone with those names: both are harness legs now, and each declares
	## its own credential names in the branch above.
	DAGC_CLI_CREDENTIALS=""
fi
type AgentsToolsConfigOption > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.ConfigOption.include" || exit 1
for DAGC_CREDENTIAL_NAME in $DAGC_CLI_CREDENTIALS ; do
	## Tested, not bare: set -e would kill the console on an unreadable scope.
	DAGC_CREDENTIAL_VALUE="$( AgentsToolsConfigOption magic-team --select "$DAGC_CREDENTIAL_NAME" 2>/dev/null )" || DAGC_CREDENTIAL_VALUE=""
	[ -n "$DAGC_CREDENTIAL_VALUE" ] || continue
	export "$DAGC_CREDENTIAL_NAME=$DAGC_CREDENTIAL_VALUE"
done

## THE MODEL OF THE TIER (F10.2). A harness leg takes the model name of its light and main tiers from its environment ahead of
## its own, and a leg exports both for its own run, so what a parent session left in the environment is dropped here, and the
## model the preset of this spawn names for its tier is exported in its place: the same read as the credentials above, answered
## from the preset where tier settings are configured (AgentsToolsPresetOverlay), and nothing where the preset names no model,
## which leaves the leg its own. A vendor CLI is passed no model.
DagcHarnessModelExport(){
	type AgentsToolsConfigOption > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.ConfigOption.include" || return 1
	local DAGC_MODEL_NAME DAGC_MODEL_VALUE
	for DAGC_MODEL_NAME in HARNESS_MODEL_LIGHT HARNESS_MODEL_MAIN ; do
		unset "$DAGC_MODEL_NAME"
		DAGC_MODEL_VALUE="$( AgentsToolsConfigOption magic-team --select "$DAGC_MODEL_NAME" 2>/dev/null )" || DAGC_MODEL_VALUE=""
		[ -z "$DAGC_MODEL_VALUE" ] || export "$DAGC_MODEL_NAME=$DAGC_MODEL_VALUE"
	done
	return 0
}
## THE LIFETIME OF THE INPUT CACHE (F10.7). The cache markers of a harness run on the Anthropic wire ask for what the preset of this spawn names as its
## PRESET_INPUT_CACHE_TIME, 5m or 1h: read as the models are, answered from the preset (AgentsToolsPresetOverlay) and exported for the leg, a parent's
## dropped. Nothing exported is the provider's own lifetime, 5m, and the markers say nothing of it.
DagcHarnessCacheTimeExport(){
	type AgentsToolsConfigOption > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.ConfigOption.include" || return 1
	local DAGC_CACHE_TIME DAGC_IMAGES
	unset HARNESS_INPUT_CACHE_TIME HARNESS_MODEL_TAKES_IMAGES
	DAGC_CACHE_TIME="$( AgentsToolsConfigOption magic-team --select HARNESS_INPUT_CACHE_TIME 2>/dev/null )" || DAGC_CACHE_TIME=""
	[ -z "$DAGC_CACHE_TIME" ] || export "HARNESS_INPUT_CACHE_TIME=$DAGC_CACHE_TIME"
	DAGC_IMAGES="$( AgentsToolsConfigOption magic-team --select HARNESS_MODEL_TAKES_IMAGES 2>/dev/null )" || DAGC_IMAGES=""
	[ -z "$DAGC_IMAGES" ] || export "HARNESS_MODEL_TAKES_IMAGES=$DAGC_IMAGES"
	return 0
}
## THE RESTART THRESHOLD (F10.2). The context size the preset of this spawn names, PRESET_CONTEXT_MAX_SIZE,
## is the number of tokens at which a harness leg summarises its work and starts a fresh leg. Read as the
## models are, answered from the preset (AgentsToolsPresetOverlay) and exported for the leg, a parent's
## dropped; nothing exported leaves the core to budget from the service's own window less its output
## maximum, and the core warns at start when a preset's number is far below that window.
DagcHarnessContextExport(){
	type AgentsToolsConfigOption > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.ConfigOption.include" || return 1
	local DAGC_CONTEXT_SIZE
	unset PRESET_CONTEXT_MAX_SIZE
	DAGC_CONTEXT_SIZE="$( AgentsToolsConfigOption magic-team --select PRESET_CONTEXT_MAX_SIZE 2>/dev/null )" || DAGC_CONTEXT_SIZE=""
	[ -z "$DAGC_CONTEXT_SIZE" ] || export "PRESET_CONTEXT_MAX_SIZE=$DAGC_CONTEXT_SIZE"
	return 0
}
## THE EFFORT (F10.2). The effort the preset of this spawn names, PRESET_EFFORT: unset, none, low, normal or high. Read as the
## models are, answered from the preset (AgentsToolsPresetOverlay) and exported for the leg as HARNESS_EFFORT, a parent's dropped;
## nothing exported is unset, no effort sent.
DagcHarnessEffortExport(){
	type AgentsToolsConfigOption > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.ConfigOption.include" || return 1
	local DAGC_EFFORT
	unset HARNESS_EFFORT
	## The effort the board item of this spawn names (MDAT_SPAWN_EFFORT) wins over the preset's.
	[ -z "${MDAT_SPAWN_EFFORT:-}" ] || { export "HARNESS_EFFORT=$MDAT_SPAWN_EFFORT" ; return 0 ; }
	DAGC_EFFORT="$( AgentsToolsConfigOption magic-team --select HARNESS_EFFORT 2>/dev/null )" || DAGC_EFFORT=""
	[ -z "$DAGC_EFFORT" ] || export "HARNESS_EFFORT=$DAGC_EFFORT"
	return 0
}
## THE ENDPOINT (F10.1). The endpoint the preset of this spawn names as its PRESET_ENDPOINT_URL, read as the models are and
## exported for the leg, a parent's dropped: a leg that states its own is moved off it by an inherited URL. Nothing exported
## leaves the endpoint the leg itself states.
DagcHarnessEndpointExport(){
	type AgentsToolsConfigOption > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.ConfigOption.include" || return 1
	local DAGC_ENDPOINT_URL
	unset HARNESS_ENDPOINT_URL
	DAGC_ENDPOINT_URL="$( AgentsToolsConfigOption magic-team --select HARNESS_ENDPOINT_URL 2>/dev/null )" || DAGC_ENDPOINT_URL=""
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

## claude-native: the probe adds a configured key where one is set, and warns an interactive console. It never
## refuses a launch: a login that expired, or one the probe cannot read, is the CLI's own to report, and refusing
## here tells a CLI that cannot act from one that works. MAGIC.md, "Claude sign-in".
DagcClaudeAuthProbe(){
	case "$( claude auth status </dev/null 2>/dev/null | LC_ALL=C tr -d ' \t' )" in
		*'"loggedIn":true'*)  printf 'in' ;;
		*'"loggedIn":false'*) printf 'out' ;;
		*)                    printf 'unknown' ;;
	esac
}
if [ "$DAGC_CLI" = "claude-native" ] && [ "$( DagcClaudeAuthProbe )" = "out" ] ; then
	if [ "$1" == "--non-interactive" ] ; then
		type AgentsToolsConfigOption > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.ConfigOption.include" || exit 1
		for DAGC_CREDENTIAL_NAME in ANTHROPIC_API_KEY CLAUDE_CODE_OAUTH_TOKEN ; do
			DAGC_CREDENTIAL_VALUE="$( AgentsToolsConfigOption magic-team --select "$DAGC_CREDENTIAL_NAME" 2>/dev/null )" || DAGC_CREDENTIAL_VALUE=""
			[ -n "$DAGC_CREDENTIAL_VALUE" ] || continue
			export "$DAGC_CREDENTIAL_NAME=$DAGC_CREDENTIAL_VALUE"
			echo "# DistroAgentsConsole: claude reports itself not signed in, so the configured $DAGC_CREDENTIAL_NAME is used for this spawn" >&2
			break
		done
	else
		echo "🙋 WARNING: DistroAgentsConsole: claude reports itself not signed in -- sign in with /login once it starts" >&2
	fi
fi

## The spawn proxy mints this session uuid, records it on its own dispatch
## document and exports it here, so a hook's own session_id joins that record.
## claude, copilot and every harness leg take the flag; any other CLI has it
## reported and dropped rather than silently ignored, since the dispatch
## record would otherwise name a session nothing else ever reports. A leg has
## no external hook observer of its own -- the universal core just announces
## the id to stderr, which is the only "join" possible for it.
DAGC_SESSION_ID_ARGS=()
if [ -n "$MDAT_SPAWN_SESSION_ID" ] ; then
	## MDAT_SPAWN_RESUME: set by the spawn proxy's own one-shot handback-enforcement
	## retry (AgentsToolsSpawnProxyHandbackWarn) to continue the SAME transcript
	## rather than open a new one, so the model gets a real second turn instead
	## of a session it has no memory of. claude/claude-native carry a real
	## --resume; a harness CLI resumes from its session's kept context, and
	## refuses where none is kept rather than start a plain new session.
	if [ "${MDAT_SPAWN_RESUME:-false}" = "true" ] ; then
		case "$DAGC_CLI" in
			claude|claude-native)
				DAGC_SESSION_ID_ARGS=( --resume "$MDAT_SPAWN_SESSION_ID" )
			;;
			*)
				## A harness CLI resumes from the context its session kept (context.jsonl in the sandbox the proxy exported, else in the one the store names), the same transcript, not a new one.
				type AgentsSpawnedStoreDirInto > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStore.include"
				AgentsSpawnedStoreDirInto DAGC_SPAWNED_STORE "${MMDAPP:-}"
				DAGC_RESUME_CONTEXT="${MDAT_SPAWN_SANDBOX_ROOT:-$DAGC_SPAWNED_STORE/$MDAT_SPAWN_SESSION_ID}/context.jsonl"
				if [ -n "${MMDAPP:-}" ] && [ -s "$DAGC_RESUME_CONTEXT" ] ; then
					export MDAT_HARNESS_RESUME_CONTEXT="$DAGC_RESUME_CONTEXT"
				else
					## THE FIRST FAILURE IS WHAT IS SAID (S6.34): a resume is asked for after a run ended, and
					## with no context kept the end's own reason is the fact a reader needs. It is the one the
					## harness kept beside the sandbox (`.refused`), else the record's `end-reason`, else the
					## last line of the run's own log that reports a fault; where none of the three exists,
					## the refusal says it found none.
					DagcResumeWhy=""
					for DAGC_RESUME_REFUSED in "${MDAT_SPAWN_SANDBOX_ROOT:-${MMDAPP:-}/.local/agents/spawned}/$MDAT_SPAWN_SESSION_ID/$MDAT_SPAWN_SESSION_ID.refused" \
						"${MDAT_SPAWN_SANDBOX_ROOT:-${MMDAPP:-}/.local/agents/spawned}/$MDAT_SPAWN_SESSION_ID.refused" ; do
						[ ! -s "$DAGC_RESUME_REFUSED" ] || DagcResumeWhy="$( head -1 "$DAGC_RESUME_REFUSED" 2>/dev/null )"
						[ -z "$DagcResumeWhy" ] || break
					done
					DAGC_RESUME_RECORD="${MDAT_SPAWN_SANDBOX_ROOT:-${MMDAPP:-}/.local/agents/spawned}/$MDAT_SPAWN_SESSION_ID/$MDAT_SPAWN_SESSION_ID.spawn.md"
					[ -n "$DagcResumeWhy" ] || DagcResumeWhy="$( LC_ALL=C awk '$0 == "---" { if ( ++fence > 1 ) { exit ; } ; next ; } fence == 1 && index( $0, "end-reason: " ) == 1 { print substr( $0, 13 ) ; exit ; }' "$DAGC_RESUME_RECORD" 2>/dev/null )"
					## A run that died before its harness kept anything has neither, and its own log does: the
					## last line of it that reports a fault, which is the one that ended that run. The console's
					## own refusal is written into that same log after it, and is never read as a cause.
					if [ -z "$DagcResumeWhy" ] ; then
						DAGC_RESUME_LOG="$( LC_ALL=C awk '$0 == "---" { if ( ++fence > 1 ) { exit ; } ; next ; } fence == 1 && index( $0, "output-file: " ) == 1 { print substr( $0, 14 ) ; exit ; }' "$DAGC_RESUME_RECORD" 2>/dev/null )"
						[ ! -s "$DAGC_RESUME_LOG" ] || DagcResumeWhy="$( LC_ALL=C awk '( index( $0, "⛔ ERROR" ) > 0 || $0 ~ /: line [0-9]+: / ) && index( $0, "MDAT_SPAWN_RESUME is true" ) == 0 { fault = $0 ; } END { print fault ; }' "$DAGC_RESUME_LOG" 2>/dev/null )"
					fi
					echo "⛔ ERROR: DistroAgentsConsole: MDAT_SPAWN_RESUME is true but '$DAGC_CLI' has no --resume flag and no kept context at $DAGC_RESUME_CONTEXT -- refusing rather than starting a session that would look resumed and is not one. Why the run ended: ${DagcResumeWhy:-nothing recorded a reason for its end}" >&2
					exit 1
				fi
			;;
		esac
	## MDAT_SPAWN_RESUME_FROM: a review return's restart (AgentsReviewRestart, through the
	## proxy's AgentsToolsSpawnProxyConsoleRun). The old native session is resumed and forked
	## under this spawn's own id, so the record's spawn-id still names the native session.
	## Only the vendor claude binary carries --resume/--fork-session; anything else refuses
	## before launching, and the proxy then starts a new process on the full brief.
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

## The acting member, named by the spawn proxy. The agent is defined inline at
## spawn rather than as a standing file: members ship as skills, and a standing
## definition would make one member exist twice. `--agent` then selects it, so
## a hook reports the member name rather than the generic agent type. claude
## takes the definition inline; copilot instead reads it from its own
## `~/.copilot/agents/<member>.agent.md` file, generated once per member by
## `--install-copilot-agent-files`, and only `--agent`s it when that file is
## actually there. A harness leg resolves the member itself, from its own skill
## directory (`$MDAT_SKILLSET_ROOT/<name>/<name>.basic.md`), so no
## pre-existing-file gate is needed for one the way copilot's is. The name is
## checked against a bare-token set -- letters, digits, '.', '_' or '-' only,
## enumerated character-by-character rather than via a collation-dependent
## [a-zA-Z0-9._-] bracket range (see MAGIC.md's "A bracket range is never
## used in a `case` pattern" and AgentsToolsAssertBareName in
## sh-scripts/DistroAgentsTools.fn.sh, whose exact enumerated set this
## mirrors), with the literal tokens '.' and '..' rejected explicitly since
## both consist only of otherwise-allowed characters -- before it is placed
## inside JSON or a path, so no member name can alter the document's
## structure or point outside the agents directory.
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
			## claude-native joins claude's own arm, never a copy of it: its BINARY
			## is claude (DAGC_CLI_EXEC="claude", set above), so the same
			## --agents/--agent pair the vendor CLI accepts under the "claude" name
			## is accepted under this name too. Before this fix MDAT_SPAWN_AGENT hit
			## the `*)` warning arm here, so a claude-native spawn's hooks reported
			## the generic agent type instead of the real member name.
			claude|claude-native)
				DAGC_AGENTS_JSON="\"$MDAT_SPAWN_AGENT\":{\"description\":\"magic-team member $MDAT_SPAWN_AGENT\",\"prompt\":\"You are $MDAT_SPAWN_AGENT, a magic-team member. Read your own skill files before acting.\"}"
				## The participants the session names (MDAT_SPAWN_PARTICIPANTS, spaced, set by --spawn-session) are agent types too, so the
				## executor's own `Agent` call finds each of them. Checked by the same enumerated set, as one string, before any is split or placed in JSON.
				case "${MDAT_SPAWN_PARTICIPANTS:-}" in
					*[!abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_.\ -]*)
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

## The vendor claude binary only: piping its own JSON-lines stream through the awk formatter is
## what makes -p's silent batch mode show live progress. exec'ing a pipeline
## would break the spawn proxy's PID-based timeout kill, so claude runs
## backgrounded with its real PID captured, and TERM/INT are forwarded to it.
## Its stdin to its stdout unchanged, creating MDAT_SPAWN_RESUME_EVENT_MARKER once the
## first line, a stream-json event, has arrived. A function, so the process substitution
## below carries no inline text that bash would parse again when it runs.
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
	type AgentsToolsConfigOption > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.ConfigOption.include" || return 1
	local claudePrompt="$1" progressAwkPath streamAwkPath claudePid awkPid claudeStatus
	## Order is load-bearing: the formatter calls progressLineSafe() and does not
	## define it, and an undefined awk function is a fatal exit 2 at call time.
	progressAwkPath="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/core/AgentsProgressLineSafe.awk"
	streamAwkPath="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsClaudeStreamJsonFormat.awk"
	## The session transcript writer rides the same stream, ahead of the formatter that exits
	## on the result line, and only where both of its files are present.
	local transcriptAwkArgs=()
	[ ! -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/transcript/AgentsSessionTranscriptFormat.awk" ] \
		|| [ ! -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsClaudeStreamJsonTranscript.awk" ] \
		|| transcriptAwkArgs=( -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/transcript/AgentsSessionTranscriptFormat.awk" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsClaudeStreamJsonTranscript.awk" )
	## A resume (MDAT_SPAWN_RESUME_EVENT_MARKER, from the proxy) marks its first stream-json
	## event, so a resume that fails before it is told apart from one that ran.
	if [ -n "${MDAT_SPAWN_RESUME_EVENT_MARKER:-}" ] ; then
		exec 3> >( DagcResumeEventTee | LC_ALL=C awk -f "$progressAwkPath" ${transcriptAwkArgs[@]+"${transcriptAwkArgs[@]}"} -f "$streamAwkPath" )
	else
		exec 3> >( LC_ALL=C awk -f "$progressAwkPath" ${transcriptAwkArgs[@]+"${transcriptAwkArgs[@]}"} -f "$streamAwkPath" )
	fi
	awkPid=$!
	## $DAGC_CLI_EXEC, not $DAGC_CLI: this launches a BINARY, and the two differ
	## for any CLI whose name is not its own executable. It read $DAGC_CLI safely
	## only while its sole callers were gated on `claude`, the one CLI where the
	## two strings coincide -- claude-native removes that coincidence. Every other
	## launch site in this file already uses $DAGC_CLI_EXEC for exactly this
	## reason; this one was the outlier. The failure it would have caused is
	## invisible: this runs backgrounded with stdout redirected into the awk
	## formatter, so a 127 surfaces through a stream formatter rather than as
	## "command not found".
	## The model the preset of this spawn names for its main tier goes to the vendor CLI as --model; none named leaves the CLI its own.
	local DAGC_VENDOR_MODEL="" DAGC_VENDOR_MODEL_ARGS=()
	DAGC_VENDOR_MODEL="$( AgentsToolsConfigOption magic-team --select HARNESS_MODEL_MAIN 2>/dev/null )" || DAGC_VENDOR_MODEL=""
	[ -z "$DAGC_VENDOR_MODEL" ] || DAGC_VENDOR_MODEL_ARGS=( --model "$DAGC_VENDOR_MODEL" )
	"$DAGC_CLI_EXEC" --verbose --output-format stream-json ${DAGC_VENDOR_MODEL_ARGS[@]+"${DAGC_VENDOR_MODEL_ARGS[@]}"} ${DAGC_ACCESS_ARGS[@]+"${DAGC_ACCESS_ARGS[@]}"} ${DAGC_SESSION_ID_ARGS[@]+"${DAGC_SESSION_ID_ARGS[@]}"} ${DAGC_AGENT_ARGS[@]+"${DAGC_AGENT_ARGS[@]}"} ${DAGC_PROMPT_ARGS[@]+"${DAGC_PROMPT_ARGS[@]}"} "$claudePrompt" >&3 &
	claudePid=$!
	## Installed immediately after capture, before anything else -- including
	## the otherwise-harmless `exec 3>&-` below -- so there is no window in
	## which a TERM/INT arriving here would fall through to bash's default
	## disposition and leave $claudePid running unsignaled.
	## It signals the CLI only while that one is this script's to wait for: once it
	## has been waited for, the variable is emptied below, since the number is then
	## the system's to give again while this script may still wait for its formatter.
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

## The vendor copilot CLI's own memory tools are hidden from its model, interactive or
## not: the set is the client tool policy's (AgentsToolsClientToolPolicyCopilotExcludedTools).
## One `--excluded-tools=a,b` token, never the variadic spelling, which would swallow the
## arguments after it. Refused when the policy cannot say, rather than launched without it.
DAGC_POLICY_ARGS=()
if [ "$DAGC_CLI" = "copilot-native" ] ; then
	DAGC_POLICY_INCLUDE="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/client/AgentsTools.ClientToolPolicy.include"
	DAGC_COPILOT_EXCLUDED=""
	[ ! -f "$DAGC_POLICY_INCLUDE" ] || { . "$DAGC_POLICY_INCLUDE" && DAGC_COPILOT_EXCLUDED="store_memory,vote_memory" ; }
	if [ -z "$DAGC_COPILOT_EXCLUDED" ] ; then
		echo "⛔ ERROR: DistroAgentsConsole: the client tool policy could not name copilot's memory tools to exclude: $DAGC_POLICY_INCLUDE -- refusing rather than launching copilot with them" >&2
		exit 1
	fi
	DAGC_POLICY_ARGS=( "--excluded-tools=$DAGC_COPILOT_EXCLUDED" )
fi

if [ "$1" == "--non-interactive" ] ; then
	shift
	## No human answers this run, so the harness gates it as unattended.
	export MDAT_SESSION_UNATTENDED=true
	## -- closes the option list for claude, whose prompt is positional; copilot's -p takes the body as its value.
	## A harness leg takes neither: the universal core's own arg parser knows
	## --tier/--access-read-root/--, and reads its prompt as plain trailing argv
	## (or stdin) exactly like claude/copilot's *own* prompt body does once
	## their flags are stripped -- a `-p`/`-p --` token would hit its default
	## `*) break` arm unconsumed and be read back as literal prompt text.
	if DagcCliIsLeg "$DAGC_CLI" ; then
		DAGC_NONINTERACTIVE_PERM_FLAGS="" ; DAGC_PROMPT_ARGS=()
		type AgentsToolsConfigOption > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.ConfigOption.include" || exit 1
		## The tier this workspace asks of every harness leg. Unset passes nothing and
		## the harness keeps its own default; a value it does not know it refuses itself.
		DAGC_HARNESS_TIER="$( AgentsToolsConfigOption magic-team --select SPAWN_HARNESS_TIER 2>/dev/null )" || DAGC_HARNESS_TIER=""
		[ -z "$DAGC_HARNESS_TIER" ] || DAGC_PROMPT_ARGS=( --tier "$DAGC_HARNESS_TIER" )
	else
		case "$DAGC_CLI" in
			copilot|copilot-native)  DAGC_NONINTERACTIVE_PERM_FLAGS="--allow-all-tools" ; DAGC_PROMPT_ARGS=( -p ) ;;
			## claude-native takes NO arm here on purpose, and the reason is worth
			## stating because the next reader will want to add one: the default IS
			## claude's shape, so the vendor CLI under either of its names lands here
			## correctly. An arm spelling out the same two values would be a second
			## copy to keep in step with this one. Correct-by-default is only safe
			## when it is deliberate, so this comment is the deliberateness.
			*)        DAGC_NONINTERACTIVE_PERM_FLAGS="" ; DAGC_PROMPT_ARGS=( -p -- ) ;;
		esac
	fi
	## The launch signal, on its own channel: the stdout line below shares a stream with the agent's own output.
	[ -z "$MDAT_SPAWN_LAUNCH_MARKER" ] || printf '%s\n' "$DAGC_CLI" > "$MDAT_SPAWN_LAUNCH_MARKER"
	## Gated on the vendor binary, never on the name: `claude` is a harness leg, and a
	## leg reads the streaming flags as its prompt, dropping every flag after them.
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
