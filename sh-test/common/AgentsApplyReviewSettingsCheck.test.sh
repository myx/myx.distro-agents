#!/usr/bin/env bash
## Behavioural check on the review step of the apply tool (DistroAgentsTesting.fn.sh --apply-tool review): the review is started on the payer and the preset that
## APPLY_REVIEW_SETTINGS_WORKSPACE and APPLY_REVIEW_PRESET of the magic-team scope name. The stand-in reviewer of the check's own (MDAT_APPLY_REVIEW_STUB) is handed
## the words the review spawn is given after the task file, and writes them one a line. A setting that is set and cannot be used ends the review at rc 1, said, with no
## review started and no review.txt written. With neither setting the spawn is given no word of either.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
tool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTesting.fn.sh"
[ -f "$tool" ] || { echo "⛔ ERROR: no $tool" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsApplyReviewSettingsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+wX -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigPayer="$rigTmp/ws-payer"
rigHome="$rigTmp/home"
rigRepo="$rigTmp/repo"
rigScratch="$rigTmp/scratch"
mkdir -p "$rigWs/.local/.agents" "$rigPayer/.local/.agents" "$rigHome/.agents/magic-team" "$rigRepo/source/myx/p/d" "$rigScratch/base/myx/p/d" "$rigScratch/source/myx/p/d" || exit 1
printf '%s\n' "$rigPayer" > "$rigHome/.agents/magic-team/known-workspaces.registry"
printf 'PRESET_CLI_SERVICE=deepseek\n' > "$rigPayer/.local/.agents/preset-mel-rig.agent.env"
printf 'PRESET_CLI_SERVICE=deepseek\n' > "$rigWs/.local/.agents/preset-own-rig.agent.env"
printf 'one\ntwo\n' > "$rigRepo/source/myx/p/d/a.sh"
cp -p "$rigRepo/source/myx/p/d/a.sh" "$rigScratch/base/myx/p/d/a.sh"
printf 'one\nMINE\n' > "$rigScratch/source/myx/p/d/a.sh"
printf 'myx/p/d/a.sh\n' > "$rigScratch/changed-files.txt"
cp -p "$rigScratch/changed-files.txt" "$rigScratch/apply-order.txt"
printf 'myx/p\n' > "$rigScratch/packages.txt"
rigStub="$rigTmp/reviewer.sh"
printf '%s\n' 'shift ; : > "$0.args" ; [ $# -eq 0 ] || printf "%s\n" "$@" >> "$0.args"' 'echo "VERDICT: PASS"' > "$rigStub" || exit 1
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
	return 0
}
rigSettings(){ ## the settings lines of the magic-team scope, one an argument (none: no settings)
	rm -f "$rigWs/.local/.agents/magic-team.agent.env"
	[ $# -eq 0 ] || printf '%s\n' "$@" > "$rigWs/.local/.agents/magic-team.agent.env"
}
rigPayerEnv=""
rigReview(){ ## runs the review step, its output in review.out, its status returned; the stand-in's words and review.txt are cleared first; rigPayerEnv, where set, is the payer the run inherits
	rm -f "$rigStub.args" "$rigScratch/review.txt" "$rigScratch/review.diff"
	( cd "$rigWs" && env -u MDAT_SPAWN_SETTINGS_WORKSPACE ${rigPayerEnv:+MDAT_SPAWN_SETTINGS_WORKSPACE="$rigPayerEnv"} HOME="$rigHome" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_APPLY_REVIEW_STUB="$rigStub" bash "$tool" --apply-tool review --repository "$rigRepo" --scratch "$rigScratch" ) > "$rigTmp/review.out" 2>&1
}
rigArgs(){ ## the words the stand-in was handed, on one line; none where it did not run
	if [ -f "$rigStub.args" ] ; then tr '\n' ' ' < "$rigStub.args" ; else printf 'did not run' ; fi
}

rigSettings
rigReview ; rigRc=$?
rigAssert "no setting: the review runs, 0" "$rigRc" 0
rigAssert "no setting: the spawn is given no word of a payer or a preset" "$( rigArgs )" ""

rigSettings "APPLY_REVIEW_SETTINGS_WORKSPACE=ws-payer" "APPLY_REVIEW_PRESET=mel-rig"
rigReview ; rigRc=$?
rigAssert "both set: the review runs, 0" "$rigRc" 0
rigAssert "both set: the spawn is given the payer and then the preset" "$( rigArgs )" "--spawn-settings-workspace ws-payer --spawn-cli-service mel-rig "
rigAssert "both set: the verdict still comes from the reply, review.txt ends on it" "$( tail -n 1 "$rigScratch/review.txt" 2> /dev/null )" "VERDICT: PASS"
rigAssert "both set: review.txt opens on the checksum of review.diff" "$( head -n 1 "$rigScratch/review.txt" 2> /dev/null )" "$( LC_ALL=C cksum < "$rigScratch/review.diff" )"

rigSettings "APPLY_REVIEW_SETTINGS_WORKSPACE=ws-payer"
rigReview ; rigRc=$?
rigAssert "the payer alone: the review runs, 0" "$rigRc" 0
rigAssert "the payer alone: the spawn is given the payer only" "$( rigArgs )" "--spawn-settings-workspace ws-payer "

rigSettings "APPLY_REVIEW_PRESET=own-rig"
rigReview ; rigRc=$?
rigAssert "the preset alone, a block of this workspace: the review runs, 0" "$rigRc" 0
rigAssert "the preset alone: the spawn is given the preset only" "$( rigArgs )" "--spawn-cli-service own-rig "

rigSettings "APPLY_REVIEW_SETTINGS_WORKSPACE=ws-payer" "APPLY_REVIEW_PRESET=own-rig"
rigReview ; rigRc=$?
rigAssert "a preset that is a block of this workspace only, with another payer: the review ends, 1" "$rigRc" 1
rigAssert "that refusal names the preset and the payer's place" "$( grep -c "own-rig.*$rigPayer" "$rigTmp/review.out" 2> /dev/null || : )" 1
rigAssert "that refusal starts no review" "$( rigArgs )" "did not run"
rigAssert "that refusal writes no review.txt" "$( [ -e "$rigScratch/review.txt" ] && echo written || echo none )" "none"

rigSettings "APPLY_REVIEW_PRESET=mel-rig"
rigPayerEnv="$rigPayer"
rigReview ; rigRc=$?
rigAssert "no payer set, the payer the run inherits holds the preset: the review runs, 0" "$rigRc" 0
rigAssert "the spawn is given the preset only, the inherited payer stands" "$( rigArgs )" "--spawn-cli-service mel-rig "
rigSettings "APPLY_REVIEW_PRESET=own-rig"
rigReview ; rigRc=$?
rigAssert "no payer set, a preset only this workspace holds, with an inherited payer: the review ends, 1" "$rigRc" 1
rigAssert "that refusal names the preset and the inherited payer's place" "$( grep -c "own-rig.*$rigPayer" "$rigTmp/review.out" 2> /dev/null || : )" 1
rigAssert "that refusal starts no review" "$( rigArgs )" "did not run"
rigPayerEnv=""
rigSettings "SPAWN_SETTINGS_WORKSPACE=ws-payer" "APPLY_REVIEW_PRESET=mel-rig"
rigReview ; rigRc=$?
rigAssert "no payer set, the magic-team scope's SPAWN_SETTINGS_WORKSPACE holds the preset: the review runs, 0" "$rigRc" 0
rigAssert "the spawn is given the preset only" "$( rigArgs )" "--spawn-cli-service mel-rig "
rigSettings "SPAWN_SETTINGS_WORKSPACE=ws-payer" "APPLY_REVIEW_PRESET=own-rig"
rigReview ; rigRc=$?
rigAssert "no payer set, a preset only this workspace holds, with SPAWN_SETTINGS_WORKSPACE naming another: the review ends, 1" "$rigRc" 1
rigAssert "that refusal starts no review" "$( rigArgs )" "did not run"

rigSettings "APPLY_REVIEW_PRESET=no-such-rig"
rigReview ; rigRc=$?
rigAssert "a preset no block holds: the review ends, 1" "$rigRc" 1
rigAssert "the refusal names the preset" "$( grep -c 'no-such-rig' "$rigTmp/review.out" 2> /dev/null || : )" 1
rigAssert "no review is started" "$( rigArgs )" "did not run"

rigSettings "APPLY_REVIEW_SETTINGS_WORKSPACE=ws-nowhere"
rigReview ; rigRc=$?
rigAssert "a payer this machine does not know: the review ends, 1" "$rigRc" 1
rigAssert "the refusal names the payer" "$( grep -c 'ws-nowhere' "$rigTmp/review.out" 2> /dev/null || : )" 1
rigAssert "no review is started" "$( rigArgs )" "did not run"

rigSettings "APPLY_REVIEW_PRESET=mel-rig:high"
rigReview ; rigRc=$?
rigAssert "a preset with an effort word: the review ends, 1" "$rigRc" 1
rigAssert "the refusal says the preset is not a bare name" "$( grep -c 'mel-rig:high' "$rigTmp/review.out" 2> /dev/null || : )" 1
rigAssert "no review is started" "$( rigArgs )" "did not run"

rigSettings "APPLY_REVIEW_SETTINGS_WORKSPACE=ws-payer" "APPLY_REVIEW_PRESET=mel-rig"
rigLines="$( env HOME="$rigHome" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.ApplyReviewSettings.decl.include" && AgentsToolsApplyReviewSettings "$MMDAPP"' 2>&1 | tr '\n' '|' )"
rigAssert "the reader answers the payer and then the preset, one a line" "$rigLines" "ws-payer|mel-rig|"
rigSettings "APPLY_REVIEW_PRESET=own-rig"
rigLines="$( env HOME="$rigHome" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.ApplyReviewSettings.decl.include" && AgentsToolsApplyReviewSettings "$MMDAPP"' 2>&1 | tr '\n' '|' )"
rigAssert "a payer not set is an empty first line" "$rigLines" "|own-rig|"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ APPLY REVIEW SETTINGS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2 ; exit 1
fi
printf 'APPLY_REVIEW_SETTINGS: OK (%d assertions, offline, throwaway rig)\n' "$rigPassCount"
