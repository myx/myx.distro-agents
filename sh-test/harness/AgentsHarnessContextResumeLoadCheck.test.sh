#!/usr/bin/env bash
## Behavioural check on the records a resume loads from a kept context (AgentsHarnessContextResume, sh-lib/harness/AgentsHarnessContext.decl.include):
## every kept record reaches the message array whole, none of them empty, in the order the file holds them, then the corrections.
## The writer and the resume are two processes, as a real resume is, so the file's own writer-liveness gate is exercised rather than
## stepped over by one process's `$$`. The control runs both ways on the same record: the bare-redirect capture reads nothing, the
## cat form reads all of it. Offline: the rig's own temp folder, a context written by the owner's own writer, no request, no credential.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
for rigFile in "$rigPackage/sh-lib/harness/AgentsHarnessContext.decl.include" "$rigPackage/sh-lib/harness/AgentsAnthropicMessagesWire.sh" "$rigPackage/sh-lib/harness/AgentsHarnessContextTranscript.awk" ; do
	[ -f "$rigFile" ] || { echo "⛔ ERROR: no $rigFile -- refusing to report a result" >&2 ; exit 1 ; }
done
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHarnessContextResumeLoadCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
	return 0
}
## What both harness processes below are given: a wire, a model, a host and a machine of the rig's own, and no colour.
rigEnv=( MDAT_SPAWN_SESSION_ID="rig-resume-load" HARNESS_PROVIDER_NAME="rig-resume-load" \
	HARNESS_SELF_NAME="AgentsHarnessContextResumeLoadCheck.test.sh" \
	harnessWire="AnthropicMessages" harnessModel="rig-main" harnessHost="rig-resume-load.invalid" harnessAgent="rig-member" \
	harnessBad="" harnessOff="" harnessWarn="" harnessDim="" harnessValue="" )
rigWire="$rigPackage/sh-lib/harness/AgentsAnthropicMessagesWire.sh"
rigLib="$rigPackage/sh-lib/harness/AgentsHarnessContext.decl.include"
rigKeep="$rigTmp/context.jsonl"
mkdir -p "$rigTmp/scratch"

echo "-- 1. the kept file, written by the run's own writer --"
env "${rigEnv[@]}" harnessPrompt="RIG-TASK" harnessScratch="$rigTmp/scratch" MDAT_HARNESS_RESUME_CONTEXT="" \
	bash -c '. "$1" || exit 9 ; . "$2" || exit 9 ; harnessMessages=( "$4" "$5" ) ; harnessContextFile="$3" ; AgentsHarnessContextBegin 0' \
	rig-keep "$rigWire" "$rigLib" "$rigKeep" \
	'{"role":"user","content":"RIG-KEPT-TASK"}' '{"role":"assistant","content":[{"type":"text","text":"RIG-KEPT-ANSWER"}]}' \
	> "$rigTmp/keep.err" 2>&1 || {
	echo "⛔ ERROR: the kept context could not be written, so nothing is asserted about a resume: $( tail -1 "$rigTmp/keep.err" )" >&2 ; exit 1 ; }
rigAssert "the kept file holds its header, system, tools and two records" "$( LC_ALL=C grep -c . "$rigKeep" )" 5
rigWriterPid="$( head -1 "$rigKeep" | LC_ALL=C sed -n 's/.*"writer_pid":\([0-9][0-9]*\),.*/\1/p' )"
rigAssert "the run that wrote it named itself as writer, and that run has ended" "$( [ -n "$rigWriterPid" ] && ! kill -0 "$rigWriterPid" 2> /dev/null && echo ended )" ended

echo "-- 2. every kept record is loaded whole, then the corrections --"
env "${rigEnv[@]}" harnessPrompt="RIG-CORRECTIONS" harnessScratch="$rigTmp/scratch" MDAT_HARNESS_RESUME_CONTEXT="$rigKeep" \
	bash -c '. "$1" || exit 9 ; . "$2" || exit 9 ; AgentsHarnessContextResume || exit 7 ; rigAt=0 ; while [ "$rigAt" -lt "${#harnessMessages[@]}" ] ; do printf "%s\n" "${harnessMessages[$rigAt]}" ; rigAt=$(( rigAt + 1 )) ; done' \
	rig-load "$rigWire" "$rigLib" > "$rigTmp/loaded" 2> "$rigTmp/resume.err" || {
	echo "⛔ ERROR: the resume of the kept context failed, so nothing is asserted about its records: $( tail -1 "$rigTmp/resume.err" )" >&2 ; exit 1 ; }
mkdir -p "$rigTmp/x"
LC_ALL=C awk -v contextMode=extract -v extractDir="$rigTmp/x" -f "$rigPackage/sh-lib/harness/AgentsHarnessJsonField.awk" \
	-f "$rigPackage/sh-lib/transcript/AgentsSessionTranscriptFormat.awk" \
	-f "$rigPackage/sh-lib/harness/AgentsHarnessContextTranscript.awk" "$rigKeep" > /dev/null || {
	echo "⛔ ERROR: the records of the kept file could not be read back, so nothing is asserted: $rigKeep" >&2 ; exit 1 ; }
rigAssert "three messages: the two kept records, then the corrections" "$( LC_ALL=C grep -c . "$rigTmp/loaded" )" 3
rigAssert "no loaded record is empty" "$( LC_ALL=C awk 'length($0) == 0 { emptyCount++ ; } END { print emptyCount + 0 ; }' "$rigTmp/loaded" )" 0
rigAssert "the first record is the kept file's own bytes" "$( sed -n 1p "$rigTmp/loaded" )" "$( cat "$rigTmp/x/rec.1" )"
rigAssert "the second record is the kept file's own bytes" "$( sed -n 2p "$rigTmp/loaded" )" "$( cat "$rigTmp/x/rec.2" )"
rigAssert "the corrections follow the kept records" "$( sed -n 3p "$rigTmp/loaded" | grep -c -F 'RIG-CORRECTIONS' )" 1

echo "-- 3. the control, both ways, on the first kept record --"
## The sentinel form is the defect itself, kept here so the check is seen able to fail: it reads nothing, where the cat form reads all.
rigBare="$( < "$rigTmp/x/rec.1" ; printf X )"
rigCat="$( cat "$rigTmp/x/rec.1" ; printf X )"
rigAssert "the bare-redirect capture of that record reads nothing, its sentinel alone" "$rigBare" "X"
rigAssert "the cat capture of the same record reads every byte of it" "$rigCat" "$( cat "$rigTmp/x/rec.1" )X"

echo "-- 4. a call the dead run left without a result gets one at resume --"
rigKeepMissed="$rigTmp/context-missed.jsonl"
env "${rigEnv[@]}" harnessPrompt="RIG-TASK" harnessScratch="$rigTmp/scratch" MDAT_HARNESS_RESUME_CONTEXT="" \
	bash -c '. "$1" || exit 9 ; . "$2" || exit 9 ; harnessMessages=( "$4" "$5" ) ; harnessContextFile="$3" ; AgentsHarnessContextBegin 0' \
	rig-keep "$rigWire" "$rigLib" "$rigKeepMissed" \
	'{"role":"user","content":"RIG-UNFINISHED-TASK"}' \
	'{"role":"assistant","content":[{"type":"tool_use","id":"toolu_rig_missed","name":"RigMissing","input":{}}]}' \
	> "$rigTmp/keep-missed.err" 2>&1 || {
	echo "⛔ ERROR: the kept context with a call without a result could not be written: $( tail -1 "$rigTmp/keep-missed.err" )" >&2 ; exit 1 ; }
env "${rigEnv[@]}" harnessPrompt="RIG-CORRECTIONS" harnessScratch="$rigTmp/scratch" MDAT_HARNESS_RESUME_CONTEXT="$rigKeepMissed" \
	bash -c '. "$1" || exit 9 ; . "$2" || exit 9 ; AgentsHarnessContextResume || exit 7 ; rigAt=0 ; while [ "$rigAt" -lt "${#harnessMessages[@]}" ] ; do printf "%s\n" "${harnessMessages[$rigAt]}" ; rigAt=$(( rigAt + 1 )) ; done' \
	rig-load "$rigWire" "$rigLib" > "$rigTmp/loaded-missed" 2> "$rigTmp/resume-missed.err" || {
	echo "⛔ ERROR: the resume with a call without a result failed: $( tail -1 "$rigTmp/resume-missed.err" )" >&2 ; exit 1 ; }
rigAssert "the kept unfinished call gets a tool_result before the corrections" "$( LC_ALL=C grep -c -F '"tool_use_id":"toolu_rig_missed"' "$rigTmp/loaded-missed" )" 1
rigAssert "the tool_result says the call did not complete" "$( LC_ALL=C grep -c -F 'the run ended before this call gave a result' "$rigTmp/loaded-missed" )" 1
rigAssert "four messages: the two kept records, the added tool_result, then the corrections" "$( LC_ALL=C grep -c . "$rigTmp/loaded-missed" )" 4
if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ HARNESS CONTEXT RESUME LOAD CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2 ; exit 1
fi
printf 'HARNESS_CONTEXT_RESUME_LOAD: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
