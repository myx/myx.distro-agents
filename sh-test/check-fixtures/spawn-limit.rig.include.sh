#!/usr/bin/env bash
# ^^^ for syntax checking in the editor only
##
## spawn-limit.rig.include.sh -- the rig of a store whose rows the spawn cap counts, for the checks that hold it.
##
## WHAT IT BUILDS, each through the tooling's own writer, so a change to either shape reddens those checks:
##   rigSpawnLimitRecord <run> <host> <status> <running|finished>   one run's record, and its session's state
##   rigSpawnLimitRegistry                                          the spawned-sessions registry, rebuilt by its own writer
## The record goes through AgentsSpawnRecordWrite. The state word comes from the tooling itself, by
## `--intern-session-control --one --session-id <run>`, the call the control thread writes with: `running` where a stand-in
## process of this rig carries the run's own word on its command line, and `finished` where none does and its record is
## closed. The rig supplies the process list the tooling reads, as the sibling session checks do.
##
## One stand-in stands for every run a check marks running, so a check of a dozen runs starts one process, not a dozen.
## The check sets rigWs, rigTmp and rigHost, gives the stand-in's pid in rigSpawnLimitStandIn, and ends the stand-in itself.
##

rigSpawnLimitStandIn=""
rigPsReal=""

## A ps that counts every whole-host listing it is asked for and answers none: the cap must ask none.
rigSpawnLimitPsCount(){ ## the rig's bin folder
	printf '#!/bin/sh\nprintf "%%s\\n" "$*" >> "%s/ps.calls"\nexit 64\n' "${1%/bin}" > "$1/ps" || return 1
	chmod +x "$1/ps"
}

## The process list the tooling reads: `ps -A` answers from ps.list, anything else is the real ps.
rigSpawnLimitPsRig(){ ## the rig's bin folder
	mkdir -p "$1" || return 1
	printf '#!/bin/sh\ncase " $* " in\n\t*" -A "*) cat "%s/ps.list" ; exit 0 ;;\nesac\nexec "%s" "$@"\n' "${1%/bin}" "$( rigSpawnLimitRealPs )" > "$1/ps" || return 1
	chmod +x "$1/ps"
	: > "${1%/bin}/ps.list"
	: > "${1%/bin}/ps.calls"
}

## The real ps, found once before the rig's own stands first on PATH.
rigSpawnLimitRealPs(){
	[ -n "${rigPsReal:-}" ] || rigPsReal="$( command -v ps )"
	printf '%s\n' "$rigPsReal"
}

## One recorded run of the rig's store, and its session's state word written by the control thread's own call.
rigSpawnLimitRecord(){ ## run, host, status, running|finished
	mkdir -p "$rigWs/.local/agents/spawned/$1" || return 1
	## The store's own paths, where the store names them: the write include reads the spawn leaf and does not set it.
	type AgentsSessionMarkerFileInto > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStore.Paths.include" || return 1
	if [ "$4" = "running" ] && [ -n "$rigSpawnLimitStandIn" ] ; then
		printf -- '---\nspawn-id: %s\nsession-id: %s\nhost: %s\nworkspace: rigws\nowner: keeper-rig\nstatus: %s\nstarted-at: 2026-12-05 09:00 +0200\n---\n\n# Spawn session: %s\n' \
			"$1" "$1" "$2" "$3" "$1" | rigOwnerStore AgentsSpawnRecordWrite "$1" || return 1
		printf '%s bash /rig/harness.sh --session-id %s --agent rig-member the brief\n' "$rigSpawnLimitStandIn" "$1" >> "$rigTmp/ps.list"
	else
		printf -- '---\nspawn-id: %s\nsession-id: %s\nhost: %s\nworkspace: rigws\nowner: keeper-rig\nstatus: %s\nstarted-at: 2026-12-05 09:00 +0200\nresolved-at: 2026-12-05 09:30 +0200\n---\n\n# Spawn session: %s\n' \
			"$1" "$1" "$2" "$3" "$1" | rigOwnerStore AgentsSpawnRecordWrite "$1" || return 1
	fi
	mkdir -p "$rigWs/.local/agents/sessions/$1" || return 1
	rm -f "$rigWs/.local/agents/sessions/$1/control/state" "$rigWs/.local/temp/ps-args.txt" 2> /dev/null
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigTmp/skills" \
		bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-session-control --one --session-id "$1" ) > /dev/null 2>&1 < /dev/null
}

## The registry the cap counts, rebuilt from the records and states the checker wrote, by its own writer.
rigSpawnLimitRegistry(){
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.RegistrySpawnedSessions.include" || exit 1
AgentsToolsRegistrySpawnedSessionsRebuild' > /dev/null 2>&1
}
