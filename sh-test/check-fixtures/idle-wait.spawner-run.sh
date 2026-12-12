#!/usr/bin/env bash
## The spawner's run of the grooming input scan, as rig-a, for AgentsHarnessIdleWaitCheck: takes RIG_SESSION and RIG_OUT.
. "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.InputScanDef.decl.include
. "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.SessionChat.decl.include
DistroAgentsTools(){ bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "$@" ; }
AgentsToolsInputScanDefRun "grooming" rig-a "$RIG_SESSION" "$RIG_SESSION" "$RIG_OUT"
