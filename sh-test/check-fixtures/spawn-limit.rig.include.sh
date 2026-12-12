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

## A ps that records every listing it is asked for, and answers it. The cap reads the process table once, of pid and
## start; a call for each row shows up as a record per row, so the count of the records is the measure.
rigSpawnLimitPsCount(){ ## the rig's bin folder
	printf '#!/bin/sh\nprintf "%%s\\n" "$*" >> "%s/ps.calls"\nexec "$( cat "%s/ps.real" )" "$@"\n' "${1%/bin}" "${1%/bin}" > "$1/ps" || return 1
	chmod +x "$1/ps"
}

## The process list the tooling reads: `ps -A` answers from ps.list, anything else is the real ps. The real ps is found
## ONCE, into ps.real beside it, before any rig ps stands on PATH: a script that resolved it later would find the rig ps
## itself and exec it forever.
rigSpawnLimitPsRig(){ ## the rig's bin folder
	mkdir -p "$1" || return 1
	command -v ps > "${1%/bin}/ps.real" || return 1
	printf '#!/bin/sh\ncase " $* " in\n\t*" -A "*) cat "%s/ps.list" ; exit 0 ;;\nesac\nexec "$( cat "%s/ps.real" )" "$@"\n' "${1%/bin}" "${1%/bin}" > "$1/ps" || return 1
	chmod +x "$1/ps"
	: > "${1%/bin}/ps.list"
	: > "${1%/bin}/ps.calls"
}

## The real ps, as the rig found it.
rigSpawnLimitRealPs(){
	LC_ALL=C sed -n 1p "${1%/bin}/ps.real" 2> /dev/null
}

## One recorded run of the rig's store, and its session's state word written by the control thread's own call. A run the
## check marks running names the rig's stand-in process as its launch, in `run-process`, so the store reads it as the live
## run a working machine writes: the cap asks that line, and a record naming no process is a spawn that launched no console.
rigSpawnLimitRecord(){ ## run, host, status, running|finished
	mkdir -p "$rigWs/.local/agents/spawned/$1" || return 1
	## The store's own paths, where the store names them: the write include reads the spawn leaf and does not set it.
	type AgentsToolsSessionStorePaths > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStore.Paths.decl.include" || return 1
	if [ "$4" = "running" ] && [ -n "$rigSpawnLimitStandIn" ] ; then
		type AgentsToolsRunProcesses > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/run/AgentsTools.RunProcesses.decl.include" || return 1
		printf -- '---\nspawn-id: %s\nsession-id: %s\nhost: %s\nworkspace: rigws\nowner: keeper-rig\nstatus: %s\nstarted-at: 2026-12-05 09:00 +0200\nrun-process: %s %s\n---\n\n# Spawn session: %s\n' \
			"$1" "$1" "$2" "$3" "$rigSpawnLimitStandIn" "$( AgentsToolsRunProcessStart "$rigSpawnLimitStandIn" )" "$1" | rigOwnerStore AgentsSpawnRecordWrite "$1" || return 1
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
		bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.RegistrySpawnedSessions.decl.include" || exit 1
AgentsToolsRegistrySpawnedSessionsRebuild' > /dev/null 2>&1
}
