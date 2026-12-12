#!/usr/bin/env bash
# ^^^ for syntax checking in the editor only
##
## wait-scratch-task.stub.sh -- one task of the harness, as AgentsHarnessTaskBody makes it, for AgentsWaitScratchFolderCheck.
## Takes: <the myx.distro-agents package folder> <the folder the task starts in>. Gives, on stdout: whether the task's own
## folder stood while its call ran, then the call's result. The call inside makes a temp claim from a capture, which is
## what a claim made in a command substitution does.
##
rigPackage="$1" rigScratch="$2"
MDLT_ORIGIN="${rigPackage%/myx/myx.distro-agents}" ; export MDLT_ORIGIN
. "$rigPackage/sh-lib/common/AgentsTools.TempFiles.decl.include"
. "$rigPackage/sh-lib/harness/AgentsHarnessRun.decl.include"
harnessScratch="$rigScratch"
mkdir -p "$harnessScratch"
AgentsHarnessRunToolNow(){
	## The claim is what this call is for; its own output is not read.
	: "$( : > "$rigScratch/claim.tmp" ; AgentsToolsTempFiles "$rigScratch/claim.tmp" ; printf val )"
	[ -d "$harnessScratch" ] && printf 'task folder present\n' || printf 'task folder gone\n'
	harnessResult="RIG-TASK-DONE"
}
AgentsHarnessTaskBody AnyTool '{}'
