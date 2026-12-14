#!/usr/bin/env bash
# ^^^ for syntax checking in the editor only

## AgentsHarnessHooks.sh -- PreToolUse hooks for the universal harness. Sourced by
## AgentsUniversalHarness.sh and never executed: everything here runs in the core's
## process. Equivalence with claude rather than a second mechanism -- the hooks are
## the ones our installer writes into .claude/settings.json for claude, taken from the
## policy that file is generated from (never from the file), the hook gets the same
## payload on stdin, and it answers with the same hookSpecificOutput.permissionDecision
## document.
## The rule set is not the same set, and that is the second deliberate divergence:
## the policy carries two classes of hook, and the class filter below drops the
## deny-reroute ones. What that changes is which rules apply here, never how a
## rule that applies is judged -- every entry the filter keeps goes through the
## whole of the fail-closed path below, unweakened.
## It fails closed, which is a deliberate divergence: claude treats a non-zero hook
## as non-blocking and runs the tool anyway. Here anything short of an explicit allow
## -- an unreadable configuration, a hook that will not run, a non-zero exit, an
## answer in a shape this cannot read -- refuses the call and states why.

## The descriptor is flattened once, at source time, into `matcher<TAB>command` lines
## -- the same tab-separated spelling AgentsTools.Install.decl.include already writes for
## the settings merge. Every later decision is then builtins alone over this value:
## no parser sits in the per-call decision path, where a missing binary's empty
## output and exit 0 would read as permission.
harnessHooksList="${harnessHooksList:-}"
## Set instead of the list where the configuration cannot be trusted; every call is
## then refused naming this, because a guard that cannot read its rules permits nothing.
harnessHooksFault="${harnessHooksFault:-}"
## Entries the class filter below left out, so a narrower set is never silent.
harnessHooksSkipped=0

## A batch resolves this once (AgentsUniversalHarness.sh --context): an entry started with the list,
## the fault word and the escaped session and cwd already in hand reads them and loads nothing here.
if [ -z "$harnessFromContext" ] ; then

## The rule set is our own: AgentsTools.ClientToolPolicy.decl.include names every hook this
## estate installs and its class, and that is all this harness applies. A deny-reroute
## hook routes a *-native client at this estate's own MCP tooling, which is already
## what is running here, so it is left out; a memory-deny hook applies everywhere and
## stays. .claude/settings.json is never read: it is generated from these same records
## for the *-native clients, and anything else written there is theirs, not ours.
## Absent, the policy refuses this start: a class that cannot be resolved is not a
## class, and guessing it either way is the fault this split exists to remove.
harnessHooksPolicyFile="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/client/AgentsTools.ClientToolPolicy.decl.include"
if [ ! -f "$harnessHooksPolicyFile" ] ; then
	echo "${harnessBad}⛔ ERROR:${harnessOff} $HARNESS_SELF_NAME: the client tool policy is missing from this package, so no hook class can be resolved: $harnessHooksPolicyFile" >&2
	exit 1
fi

## From the installer's .local/agents/harness.hooks.index while it vouches for this
## policy (one cksum, no parse), else computed from the policy itself -- the same
## records either way (AgentsHarnessHooksLoad.decl.include).
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessHooksLoad.decl.include"
if AgentsHarnessHooksLoadRecords "${MMDAPP:-}" ; then
	harnessHooksSource="$agentsHooksFrom"
	AgentsHarnessHooksLoadFromRecords "$agentsHooksRecords"
else
	harnessHooksFault="the client tool policy could not state the hooks this estate installs"
fi

if [ -n "$harnessHooksFault" ] ; then
	printf '%s\n' "${harnessWarn}🪝 hooks${harnessOff} ${harnessBad}unreadable${harnessOff} ${harnessDim}-- every tool call will be refused: $harnessHooksFault${harnessOff}" >&2
## The source is said even when every hook was skipped: a set narrowed to nothing still came from somewhere, and a silent line reads
## as an estate that installs no hooks at all.
elif [ -n "$harnessHooksSource" ] ; then
	if [ "$harnessHooksSource" = "harness.hooks.index" ] ; then
		printf '%s\n' "🪝 ${harnessDim}PreToolUse hooks from${harnessOff} ${harnessValue}$MMDAPP/.local/agents/harness.hooks.index${harnessOff}" >&2
	else
		printf '%s\n' "🪝 ${harnessDim}PreToolUse hooks computed from${harnessOff} ${harnessValue}the client tool policy${harnessOff}" >&2
	fi
fi
## Said on its own line and on either path above: a set narrowed by the class
## filter otherwise reads exactly like a workspace that configured fewer hooks.
[ "$harnessHooksSkipped" = "0" ] || printf '%s\n' "🪝 ${harnessDim}skipped${harnessOff} ${harnessValue}$harnessHooksSkipped${harnessOff} ${harnessDim}deny-reroute hook(s): those route a *-native client to the myx.distro MCP, and this harness already is that destination${harnessOff}" >&2

## The payload's `session_id` and `cwd` are the same for every call of a run, and the
## refusal runs in a command substitution, where nothing it caches survives the call.
## So they are escaped once here, with the raw text beside them; a call whose raw
## text has since changed escapes its own.
harnessHooksSessionRaw=""
harnessHooksSessionEsc=""
harnessHooksCwdRaw=""
harnessHooksCwdEsc=""
harnessHooksEscaped=""
if [ -z "$harnessHooksFault" ] && [ -n "$harnessHooksList" ] ; then
	harnessHooksSessionRaw="$harnessSessionId"
	type AgentsHarnessJsonEscape > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonEscape.decl.include"
	AgentsHarnessJsonEscape harnessHooksSessionEsc "$harnessHooksSessionRaw"
	harnessHooksCwdRaw="$PWD"
	type AgentsHarnessJsonEscape > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonEscape.decl.include"
	AgentsHarnessJsonEscape harnessHooksCwdEsc "$harnessHooksCwdRaw"
	harnessHooksEscaped=1
fi
fi

## Prints the refusal a hook decided on, and nothing at all where the call may run.
## The caller uses emptiness as the verdict, so every path that cannot reach a
## decision prints a refusal rather than returning quietly.
AgentsHarnessHooksRefusalInto(){ ## variable the caller emptied, tool name, raw args
	local hookInto="$1" hookToolName="$2" hookArgsRaw="$3" hookInputJson hookInputRc hookPayload hookMatcher hookCommand hookLine hookMatches hookRc hookDecision hookReason hookWatchPid hookRunPid hookReadOffset hookReadLimit hookReadPath hookSessionEsc hookCwdEsc hookRead hookSep hookFirstEsc hookSecondEsc
	if [ -n "$harnessHooksFault" ] ; then
		printf -v "$hookInto" 'ERROR: refused before running: this harness cannot read the PreToolUse hook configuration -- %s. A hook configuration that cannot be read refuses every call rather than permitting one. Report this rather than working around it.' "$harnessHooksFault"
		return 0
	fi
	[ -n "$harnessHooksList" ] || return 0

	## The payload speaks claude's own vocabulary, because the hooks it must satisfy are
	## written against `tool_input.file_path` and the rest of claude's argument spelling.
	## Each field below is exactly "$( AgentsHarnessArgValue "$hookArgsRaw" <key> )". Every
	## caller has already parsed these same arguments (AgentsHarnessAnnounce), and then
	## the table's harnessArgV_<key> holds that value -- trailing newlines dropped, unset
	## where empty -- so reading it costs no subshell. Where the table is some other
	## document's, the fields are read here, into locals of the same names.
	if [ "$harnessArgParsed" != 1 ] || [ "$hookArgsRaw" != "$harnessArgRaw" ] ; then
		local harnessArgV_offset harnessArgV_limit harnessArgV_file_path harnessArgV_path harnessArgV_pattern harnessArgV_command harnessArgV_cwd harnessArgV_handle harnessArgV_query harnessArgV_url harnessArgV_to harnessArgV_message harnessArgV_sources
		type AgentsHarnessArgValue > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessRun.decl.include"
		case "$hookToolName" in
			Read|Write|Edit)
				if [ "$hookToolName" = Read ] ; then
					type AgentsHarnessRun > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessRun.decl.include"
					harnessArgV_offset="$( AgentsHarnessArgValue "$hookArgsRaw" offset )"
					harnessArgV_limit="$( AgentsHarnessArgValue "$hookArgsRaw" limit )"
				fi
				type AgentsHarnessArgValue > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessRun.decl.include"
				harnessArgV_file_path="$( AgentsHarnessArgValue "$hookArgsRaw" file_path )"
				[ -n "$harnessArgV_file_path" ] || harnessArgV_path="$( AgentsHarnessArgValue "$hookArgsRaw" path )"
			;;
			Glob|Grep)
				type AgentsHarnessArgValue > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessRun.decl.include"
				harnessArgV_path="$( AgentsHarnessArgValue "$hookArgsRaw" path )"
				[ "$hookToolName" != Glob ] || harnessArgV_pattern="$( AgentsHarnessArgValue "$hookArgsRaw" pattern )"
			;;
			Bash) harnessArgV_command="$( AgentsHarnessArgValue "$hookArgsRaw" command )" ;;
			WebSearch) harnessArgV_query="$( AgentsHarnessArgValue "$hookArgsRaw" query )" ;;
			WebFetch) harnessArgV_url="$( AgentsHarnessArgValue "$hookArgsRaw" url )" ;;
			SendMessage)
				harnessArgV_to="$( AgentsHarnessArgValue "$hookArgsRaw" to )"
				harnessArgV_message="$( AgentsHarnessArgValue "$hookArgsRaw" message )"
			;;
			Wait) harnessArgV_sources="$( AgentsHarnessArgValue "$hookArgsRaw" sources )" ;;
		esac
	fi
	type AgentsHarnessJsonEscape > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonEscape.decl.include"
	case "$hookToolName" in
		## claude's own Read tool_input carries the range beside the path, so a hook here
		## reads the same three fields. Each half is emitted only where the call carried a
		## whole number: an absent range stays absent rather than arriving as 0, and a
		## value that is not a number is left out rather than written as a broken literal.
		Read)
			hookReadOffset="${harnessArgV_offset-}"
			hookReadLimit="${harnessArgV_limit-}"
			hookReadPath="${harnessArgV_file_path-}"
			[ -n "$hookReadPath" ] || hookReadPath="${harnessArgV_path-}"
			case "$hookReadOffset" in ''|*[!0-9]*) hookReadOffset="" ;; esac
			case "$hookReadLimit" in ''|*[!0-9]*) hookReadLimit="" ;; esac
			type AgentsHarnessJsonEscape > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonEscape.decl.include"
			AgentsHarnessJsonEscape hookFirstEsc "$hookReadPath" ; hookInputJson='{"file_path":"'"$hookFirstEsc"'"'"${hookReadOffset:+,\"offset\":$hookReadOffset}${hookReadLimit:+,\"limit\":$hookReadLimit}"'}'
		;;
		Write|Edit)
			hookReadPath="${harnessArgV_file_path-}"
			[ -n "$hookReadPath" ] || hookReadPath="${harnessArgV_path-}"
			type AgentsHarnessJsonEscape > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonEscape.decl.include"
			AgentsHarnessJsonEscape hookFirstEsc "$hookReadPath" ; hookInputJson='{"file_path":"'"$hookFirstEsc"'"}'
		;;
		## Glob's pattern rides along in claude's own order: an absolute one names where it reads by itself.
		Glob)      AgentsHarnessJsonEscape hookFirstEsc "${harnessArgV_pattern-}" ; AgentsHarnessJsonEscape hookSecondEsc "${harnessArgV_path-}" ; hookInputJson='{"pattern":"'"$hookFirstEsc"'","path":"'"$hookSecondEsc"'"}' ;;
		Grep)      AgentsHarnessJsonEscape hookFirstEsc "${harnessArgV_path-}" ; hookInputJson='{"path":"'"$hookFirstEsc"'"}' ;;
		Bash)      AgentsHarnessJsonEscape hookFirstEsc "${harnessArgV_command-}" ; hookInputJson='{"command":"'"$hookFirstEsc"'"}' ;;
		WebSearch) AgentsHarnessJsonEscape hookFirstEsc "${harnessArgV_query-}" ; hookInputJson='{"query":"'"$hookFirstEsc"'"}' ;;
		WebFetch)  AgentsHarnessJsonEscape hookFirstEsc "${harnessArgV_url-}" ; hookInputJson='{"url":"'"$hookFirstEsc"'"}' ;;
		SendMessage) AgentsHarnessJsonEscape hookFirstEsc "${harnessArgV_to-}" ; AgentsHarnessJsonEscape hookSecondEsc "${harnessArgV_message-}" ; hookInputJson='{"to":"'"$hookFirstEsc"'","message":"'"$hookSecondEsc"'"}' ;;
		## ListAgents takes no arguments, so what a hook decides on is the store it reads.
		ListAgents) AgentsHarnessJsonEscape hookFirstEsc "${MDAT_DATA_ROOT:-}" ; hookInputJson='{"data_root":"'"$hookFirstEsc"'"}' ;;
		## What a hook decides on for Wait is where this agent is about to listen, so the
		## sources go in. The bound is not a permission question and is left out. An empty
		## sources value is the tooling's own default set, not an absence of targets, so a
		## hook reading this field sees the empty string and can refuse on exactly that.
		Wait) AgentsHarnessJsonEscape hookFirstEsc "${harnessArgV_sources-}" ; hookInputJson='{"sources":"'"$hookFirstEsc"'"}' ;;
		## A tool whose arguments are not shaped here still faces every matcher-less hook,
		## and an MCP tool's arguments already are the object a hook reads fields out of --
		## so they are passed through verbatim rather than emptied. An empty object here
		## would let a hook written to deny read nothing, match nothing and exit 0, which
		## is an allow: fail-open inside a mechanism whose whole point is failing closed.
		*)
			hookInputRc=0
			printf '%s' "$hookArgsRaw" | LC_ALL=C awk -v path=__probe__ -v mode=raw -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" > /dev/null 2>&1 || hookInputRc=$?
			## rc 0 found it, rc 3 parsed and it is absent -- both prove one JSON object.
			hookInputJson='{}'
			case "$hookInputRc" in
				0|3) hookInputJson="$hookArgsRaw" ;;
			esac
		;;
	esac

	## The arguments go under `tool_input`, which is where a hook reads them: the estate's
	## own jq hook asks for `.tool_input.file_path`, and handed a bare object it reads
	## nothing, matches nothing and exits 0 -- an allow, from a hook written to deny.
	if [ -n "$harnessHooksEscaped" ] && [ "$harnessSessionId" = "$harnessHooksSessionRaw" ] ; then
		hookSessionEsc="$harnessHooksSessionEsc"
	else
		type AgentsHarnessJsonEscape > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonEscape.decl.include"
		AgentsHarnessJsonEscape hookSessionEsc "$harnessSessionId"
	fi
	if [ -n "$harnessHooksEscaped" ] && [ "$PWD" = "$harnessHooksCwdRaw" ] ; then
		hookCwdEsc="$harnessHooksCwdEsc"
	else
		type AgentsHarnessJsonEscape > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonEscape.decl.include"
		AgentsHarnessJsonEscape hookCwdEsc "$PWD"
	fi
	hookPayload='{"session_id":"'"$hookSessionEsc"'","cwd":"'"$hookCwdEsc"'","hook_event_name":"PreToolUse","tool_name":"'"$hookToolName"'","tool_input":'"$hookInputJson"'}'

	while IFS= read -r hookLine ; do
		[ -n "$hookLine" ] || continue
		hookMatcher="${hookLine%%$'\t'*}"
		hookCommand="${hookLine#*$'\t'}"

		## Exact names and `A|B` alternation are what the estate's matchers actually use.
		## A matcher carrying anything richer is not skipped -- the hook is run and left
		## to decide, since guessing a regex wrong the other way permits silently.
		hookMatches=0
		case "$hookMatcher" in
			''|'*') hookMatches=1 ;;
			*'('*|*')'*|*'['*|*']'*|*'.'*|*'*'*|*'+'*|*'?'*|*'^'*|*'$'*|*'\'*) hookMatches=1 ;;
			*)
				case "|$hookMatcher|" in
					*"|$hookToolName|"*) hookMatches=1 ;;
				esac
			;;
		esac
		[ "$hookMatches" = "1" ] || continue

		## Output to files, never a capture: a hook that leaves a child behind would hold
		## a capture pipe open and hang this harness for that child's whole lifetime.
		: > "$harnessScratch/hook.out"
		: > "$harnessScratch/hook.err"
		hookRc=0
		if [ -n "$harnessTimeoutCmd" ] ; then
			printf '%s' "$hookPayload" | CLAUDE_PROJECT_DIR="$MMDAPP" "$harnessTimeoutCmd" 60 "$BASH" -c "$hookCommand" > "$harnessScratch/hook.out" 2>"$harnessScratch/hook.err" || hookRc=$?
		else
			## Watchdog where no `timeout` exists, the shape Bash already uses here. It ends the
			## hook it was started for and no other process: sixty seconds on, the pid alone may
			## name whoever was given that number since. So it keeps when the hook began, read as
			## the watchdog starts, and signals only while that pid is still the process that
			## began then, by the one reading a process is kept by (AgentsToolsRunProcessesBegan).
			## Loaded and read in the watchdog's own shell: the hook is waited for at once, and
			## what is loaded is gone with the watchdog. Where no start can be read, nothing is
			## signalled by the number alone.
			{
				printf '%s' "$hookPayload" | CLAUDE_PROJECT_DIR="$MMDAPP" "$BASH" -c "$hookCommand" > "$harnessScratch/hook.out" 2>"$harnessScratch/hook.err" &
				hookRunPid=$!
				(
					type AgentsToolsRunProcessesBegan > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/run/AgentsTools.RunProcessesBegan.decl.include"
					hookRunBegan="$( printf '%s\n' "$hookRunPid" | AgentsToolsRunProcessesBegan 2> /dev/null )"
					## The sleep is a child of this watchdog: the TERM that ends the watchdog once the hook returned must end the
					## sleep too, else one `sleep 60` outlives every hook under launchd.
					watchSleep="" ; trap '[ -z "$watchSleep" ] || kill "$watchSleep" 2> /dev/null ; exit 0' TERM
					sleep 60 & watchSleep=$!
					wait "$watchSleep" || exit 0
					watchSleep=""
					[ -n "$hookRunBegan" ] && [ "$( printf '%s\n' "$hookRunPid" | AgentsToolsRunProcessesBegan 2> /dev/null )" = "$hookRunBegan" ] && kill -TERM "$hookRunPid" 2> /dev/null
				) > /dev/null &
				hookWatchPid=$!
				wait "$hookRunPid" || hookRc=$?
				kill -TERM "$hookWatchPid" 2> /dev/null || :
				wait "$hookWatchPid" 2> /dev/null || :
			} 2> /dev/null
		fi

		## claude runs the tool anyway on a non-zero hook. This does not: a hook that
		## crashed, was killed or was never executable has not approved anything.
		if [ "$hookRc" != "0" ] ; then
			printf -v "$hookInto" 'ERROR: blocked before running -- the PreToolUse hook `%s` did not complete (exit status %s)%s. A hook that fails refuses the call here rather than letting it through.' "$hookCommand" "$hookRc" "$( [ ! -s "$harnessScratch/hook.err" ] || printf ': %s' "$( LC_ALL=C awk -v progressLineCap=400 -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/core/AgentsProgressLineSafe.awk" < "$harnessScratch/hook.err" )" )"
			return 0
		fi

		## Silence with a clean exit is the allow every hook in this estate uses.
		[ -s "$harnessScratch/hook.out" ] || continue

		## Both fields in one read: the decision's own rc, then the decision and the reason.
		hookRc=0
		hookRead="$( LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessHookDecision.awk" < "$harnessScratch/hook.out" 2> /dev/null )" || hookRc=$?
		## Output that is not the decision document is unread input, and unread input is
		## refusal -- this is the one branch where a missing parser must not mean yes.
		if [ "$hookRc" != "0" ] && [ "$hookRc" != "3" ] ; then
			printf -v "$hookInto" 'ERROR: blocked before running -- the PreToolUse hook `%s` answered in a shape this harness could not read (rc=%s), and an unread answer is a refusal here, never a permission.' "$hookCommand" "$hookRc"
			return 0
		fi
		[ "$hookRc" = "0" ] || continue

		hookSep="${hookRead%%$'\n'*}"
		hookRead="${hookRead#*$'\n'}"
		hookDecision="${hookRead%%"$hookSep"*}"
		hookReason="${hookRead#*"$hookSep"}"
		case "$hookDecision" in
			allow) continue ;;
			deny)
				printf -v "$hookInto" 'ERROR: blocked by a PreToolUse hook: %s' "${hookReason:-no reason given}"
				return 0
			;;
			## `ask` wants a human, and this leg has none -- the system prompt says so.
			ask)
				printf -v "$hookInto" 'ERROR: blocked by a PreToolUse hook, which asked for a human decision: %s. Nobody is watching this run, so there is no one to approve it. Do not retry; report it.' "${hookReason:-no reason given}"
				return 0
			;;
			*)
				printf -v "$hookInto" 'ERROR: blocked before running -- the PreToolUse hook `%s` returned the permission decision `%s`, which this harness does not know. An unrecognised decision refuses the call rather than permitting it.' "$hookCommand" "$hookDecision"
				return 0
			;;
		esac
	done <<< "$harnessHooksList"
}
