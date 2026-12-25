#!/usr/bin/env bash
## Offline check of the mgpu machine preset's model, held across setup.machine-mgpu and
## setup.instance-mgpu01.mdv9.net: the checkpoint the daemon step fetches and verifies, the serve line
## the runtime runner starts, the engine build that step installs, the instance rows that pin all three,
## and the rig's own family row. Held:
##   1. the instance pins the served name, the revision and the build together, at 262144
##   2. the step fetches RadixArk/Qwen4-35B-A3B-NVFP4 and verifies the Qwen4 manifest, and the 27B one no more
##   3. that manifest carries one row for each published file, the five tokenizer-compat ones included
##   4. the install line names the nightly wheel index, the vllm build and transformers
##   5. the runner serves with --trust-remote-code, --tokenizer-mode qwen4, --reasoning-parser qwen4 and --tool-call-parser qwen4
##   6. the step creates a nested file's parent directory before writing the file there
##   7. the step's own window gate covers the served name
##   8. the rig's family table resolves the served name at 262144, the 27B row is unchanged, and the same
##      table with the new row taken out falls to the catch-all
##   9. the unit runs while the engine and the weights go in, the stop comes after both, and the
##      known-answer call is the serve's only gate
## Each predicate carries a failing control beside a passing one, in this run.
## Red before the change: the instance names qwen3.8-27b-nvfp4 at 0.33.0, the step fetches the nvidia 27B
## repository, the runner names no tokenizer mode and no reasoning parser, and no family row gives a qwen4 name more than the catch-all.
## Offline: no network, nothing of the host is read, and one mktemp tree under the workspace's temp folder.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}

rigLimits="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessLimits.decl.include"
[ -f "$rigLimits" ] || rigRefuse "no harness limits include at the origin this run resolves: $rigLimits"
rigModelTable="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessModelTable.decl.include"
[ -f "$rigModelTable" ] || rigRefuse "no harness model table include at the origin this run resolves: $rigModelTable"

## One package and one instance project, found by name under the workspace, never by a fixed folder.
rigPkg="" rigInst=""
for rigHit in "$MMDAPP"/source/*/*/setup.machine-mgpu ; do
	[ -d "$rigHit" ] || continue
	[ -z "$rigPkg" ] || rigRefuse "two machine-mgpu packages under this workspace: $rigPkg and $rigHit"
	rigPkg="$rigHit"
done
[ -n "$rigPkg" ] || rigRefuse "no setup.machine-mgpu package under $MMDAPP/source"
for rigHit in "$MMDAPP"/source/*/*/setup.instance-mgpu01.mdv9.net ; do
	[ -d "$rigHit" ] || continue
	[ -z "$rigInst" ] || rigRefuse "two mgpu01 instance projects under this workspace: $rigInst and $rigHit"
	rigInst="$rigHit"
done
[ -n "$rigInst" ] || rigRefuse "no setup.instance-mgpu01.mdv9.net project under $MMDAPP/source"

rigInf="$rigInst/project.inf"
rigFrag="$rigPkg/host/install/standard-mgpu-machine.2.model-daemon.txt"
rigRunner="$rigPkg/data/model-runtime/mdci-llm-run"
rigManifest="$rigPkg/data/model-runtime/qwen4-nvfp4-checkpoint.manifest"
[ -f "$rigInf" ] || rigRefuse "missing: $rigInf"
[ -f "$rigFrag" ] || rigRefuse "missing: $rigFrag"
[ -f "$rigRunner" ] || rigRefuse "missing: $rigRunner"

rigPassCount=0 rigFailCount=0
rigAssert(){ ## label, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 )) ; printf '  PASS  %s\n' "$1"
	else
		rigFailCount=$(( rigFailCount + 1 )) ; printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
}

## An `image-install:context-variable:<name>:define:<value>` row's value.
rigPin(){ ## file, variable name
	awk -v rigWant="$2" '
		index($0, "context-variable:" rigWant ":define:") {
			rigLine = $0
			sub(/^.*:define:/, "", rigLine)
			sub(/[[:space:]\\]+$/, "", rigLine)
			print rigLine
			exit
		}' "$1"
}
## How many lines of a file carry a string.
rigHaving(){ ## file, fixed string
	awk -v rigWant="$2" 'index($0, rigWant) { rigN++ ; } END { print rigN + 0 ; }' "$1"
}
## The data rows of a checkpoint manifest: comments out, three fields. A missing manifest has none.
rigManifestRows(){ ## file
	[ -f "$1" ] || { printf '0\n' ; return 0 ; }
	awk '/^[[:space:]]*#/ { next ; } NF == 3 { rigN++ ; } END { print rigN + 0 ; }' "$1"
}
## The data rows of a manifest whose path sits under a directory.
rigManifestNested(){ ## file
	[ -f "$1" ] || { printf '0\n' ; return 0 ; }
	awk '/^[[:space:]]*#/ { next ; } NF == 3 && $3 ~ /\// { rigN++ ; } END { print rigN + 0 ; }' "$1"
}
## The total byte count a manifest declares.
rigManifestBytes(){ ## file
	[ -f "$1" ] || { printf '0\n' ; return 0 ; }
	awk '/^[[:space:]]*#/ { next ; } NF == 3 { rigBytes += $2 ; } END { printf "%.0f\n", rigBytes ; }' "$1"
}
## The globs of the step's own `case "${SERVED_NAME}" in` window gate.
rigArmList(){ ## file
	awk '
		/^[[:space:]]*case "\$\{SERVED_NAME\}" in/ { rigArm = 1 ; next ; }
		rigArm && /\)/ { rigLine = $0 ; sub(/^[[:space:]]*/, "", rigLine) ; sub(/\).*/, "", rigLine) ; print rigLine ; exit ; }
	' "$1"
}
## Whether one of a `|`-separated list of globs matches a name.
rigArmMatches(){ ## glob list, name
	local armLeft="$1" armOne="" armHit=0
	while [ -n "$armLeft" ] ; do
		case "$armLeft" in
			*'|'*) armOne="${armLeft%%|*}" ; armLeft="${armLeft#*|}" ;;
			*) armOne="$armLeft" ; armLeft="" ;;
		esac
		case "$2" in $armOne) armHit=1 ;; esac
	done
	printf '%s' "$armHit"
}
## The window and the output maximum a family table gives a model.
rigLimitsOf(){ ## table, model
	( export HARNESS_MODEL_TABLE="$1" HARNESS_SELF_NAME=rig-leg harnessBad="" harnessOff=""
	  unset PRESET_CONTEXT_MAX_SIZE MDAT_HARNESS_CONTEXT_TOKENS
	  . "$rigLimits"
	  AgentsHarnessLimits "$2" "" "" 2> /dev/null || exit 0
	  printf '%s %s' "$harnessWindowTokens" "$harnessOutputTokens" )
}

echo "-- 1. the instance pins --"
rigAssert "the served name" "$( rigPin "$rigInf" MDCI_MODEL_SERVED_NAME )" qwen4-35b-a3b-nvfp4
rigAssert "the checkpoint revision" "$( rigPin "$rigInf" MDCI_MODEL_REVISION )" b5e5f103d0413640b83981af5b9cb932fd0e6d53
rigAssert "the engine build" "$( rigPin "$rigInf" MDCI_VLLM_VERSION )" '0.35.0rc1.dev833+g81444e56e'
rigAssert "the window" "$( rigPin "$rigInf" MDCI_MODEL_MAX_LEN )" 262144
rigAssert "control: a variable the instance does not name reads empty" "$( rigPin "$rigInf" MDCI_NO_SUCH_PIN )" ""

echo "-- 2. the checkpoint the step fetches --"
rigAssert "the repository, once" "$( rigHaving "$rigFrag" 'RadixArk/Qwen4-35B-A3B-NVFP4' )" 1
rigAssert "the 27B repository is gone" "$( rigHaving "$rigFrag" 'nvidia/Qwen3.8-27B-NVFP4' )" 0
rigAssert "the manifest the step verifies" "$( rigHaving "$rigFrag" 'qwen4-nvfp4-checkpoint.manifest' )" 1
rigAssert "control: a string the step does not carry reads zero" "$( rigHaving "$rigFrag" 'RadixArk/NoSuchCheckpoint' )" 0

echo "-- 3. the manifest --"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsMgpuPresetModelCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
printf '%s\n' 'aa 1 top' 'bb 2 tokenizer-compat/x' > "$rigTmp/two-rows.manifest"
rigAssert "it exists" "$( [ -f "$rigManifest" ] && printf yes || printf no )" yes
rigAssert "one row for each published file" "$( [ -f "$rigManifest" ] && rigManifestRows "$rigManifest" )" 36
rigAssert "the tokenizer-compat rows" "$( [ -f "$rigManifest" ] && rigManifestNested "$rigManifest" )" 5
rigAssert "the bytes the revision publishes" "$( [ -f "$rigManifest" ] && rigManifestBytes "$rigManifest" )" 46920532176
rigAssert "control: a manifest of two rows reads two" "$( rigManifestRows "$rigTmp/two-rows.manifest" )" 2
rigAssert "control: and its one nested row" "$( rigManifestNested "$rigTmp/two-rows.manifest" )" 1
rigAssert "control: and its three bytes" "$( rigManifestBytes "$rigTmp/two-rows.manifest" )" 3

## The build and the transformers the step installs are named once, in its own assignments.
rigHint(){ ## file, a line's own start, indentation allowed
	awk -v rigWant="$2" '{ rigLine = $0 ; sub(/^[[:space:]]+/, "", rigLine) ; if (index(rigLine, rigWant) == 1) { rigN++ ; } ; } END { print rigN + 0 ; }' "$1"
}

## The parent directory a nested manifest row needs, made with a builtin and only where it is absent.
rigMakesParent(){ ## file
	awk 'index($0, "install -d") && index($0, "${dest%/*}") { rigN++ ; } END { print rigN + 0 ; }' "$1"
}
## The value an assignment gives, read from its own line.
rigHintValue(){ ## file, assignment start
	awk -v rigWant="$2" '{ rigLine = $0 ; sub(/^[[:space:]]+/, "", rigLine) ; if (index(rigLine, rigWant) == 1) { print substr(rigLine, length(rigWant) + 1) ; exit ; } ; }' "$1"
}
## The order of two lines inside the step's vllm arm: `before` or `after`, or `missing`.
rigArmOrder(){ ## file, string that comes first, string that comes second
	awk -v rigFirst="$2" -v rigSecond="$3" '
		/^vllm\)/ { rigArm = 1 ; }
		rigArm && index($0, rigFirst) { rigA = NR ; }
		rigArm && index($0, rigSecond) && !rigB { rigB = NR ; }
		END { print (rigA && rigB) ? (rigA < rigB ? "before" : "after") : "missing" ; }
	' "$1"
}

echo "-- 4. the engine install line --"
rigAssert "the nightly wheel index" "$( rigHaving "$rigFrag" '--extra-index-url "https://wheels.vllm.ai/${VLLM_COMMIT}/"' )" 1
rigAssert "the commit whose index serves the build" "$( rigHint "$rigFrag" 'VLLM_COMMIT=81444e56e051fa540c533d01841c09a9f826c3c0' )" 1
rigAssert "control: a commit index the step does not name reads zero" "$( rigHint "$rigFrag" 'VLLM_COMMIT=0000000000000000000000000000000000000000' )" 0
rigAssert "the build, pinned once" "$( rigHint "$rigFrag" 'VLLM_BUILD=0.35.0rc1.dev833+g81444e56e' )" 1
rigAssert "transformers, pinned once" "$( rigHint "$rigFrag" 'VLLM_TRANSFORMERS=5.27.0' )" 1
rigAssert "control: a build the step does not pin reads zero" "$( rigHint "$rigFrag" 'VLLM_BUILD=9.9.9' )" 0
rigAssert "the instance pins the build the step installs" "$( rigPin "$rigInf" MDCI_VLLM_VERSION )" "$( rigHintValue "$rigFrag" 'VLLM_BUILD=' )"
rigAssert "control: the pin and the build are two values that can disagree" "$( [ "$( rigPin "$rigInf" MDCI_VLLM_VERSION )" != "0.35.0rc1.dev834+g6f7845a96" ] && printf differs )" differs
rigAssert "the engine install runs before the runner goes in" "$( rigArmOrder "$rigFrag" 'vllm[b12x]==${VLLM_BUILD}' 'install -m 755 "${RUNTIME_FILES}/mdci-llm-run"' )" before
rigAssert "control: and the unit starts after the runner is in place" "$( rigArmOrder "$rigFrag" '/usr/local/bin/mdci-llm-run' 'systemctl enable --now mdci-llm.service' )" before

echo "-- 5. the serve line the runner starts --"
rigAssert "--trust-remote-code" "$( rigHaving "$rigRunner" '--trust-remote-code' )" 1
rigAssert "--tokenizer-mode qwen4" "$( rigHaving "$rigRunner" '--tokenizer-mode qwen4' )" 1
rigAssert "--tool-call-parser qwen4" "$( rigHaving "$rigRunner" '--tool-call-parser qwen4' )" 1
rigAssert "--reasoning-parser qwen4" "$( rigHaving "$rigRunner" '--reasoning-parser qwen4' )" 1
rigAssert "control: no reasoning parser for another name" "$( rigHaving "$rigRunner" '--reasoning-parser qwen3' )" 0
rigAssert "control: a flag the runner does not carry reads zero" "$( rigHaving "$rigRunner" '--no-such-serve-flag' )" 0

echo "-- 6. a nested file's parent directory --"
rigAssert "made before the file is written" "$( rigMakesParent "$rigFrag" )" 1
rigAssert "control: a file that makes no parent reads zero" "$( rigMakesParent "$rigRunner" )" 0

## The failure path: a step that stops after its engine has gone in leaves the host serving what it served.
rigRestores(){ ## file
	awk 'index($0, "trap restoreServing EXIT") { rigA++ ; } index($0, "trap - EXIT") { rigB++ ; } END { print (rigA == 1 && rigB == 1) ? "yes" : "no" ; }' "$1"
}
rigAssert "a failure after the engine went in puts the serving one back" "$( rigRestores "$rigFrag" )" yes
rigAssert "an abort puts the environment file back" "$( rigHaving "$rigFrag" 'cp -p "${MODEL_HOME}/mdci-llm-runtime.env.previous" /etc/mdci-llm-runtime.env' )" 1
rigAssert "control: the runner carries no such path" "$( rigRestores "$rigRunner" )" no
rigAssert "the engine is installed before its own registry is read" "$( rigArmOrder "$rigFrag" 'vllm[b12x]==${VLLM_BUILD}' 'r._VLLM_MODELS' )" before

echo "-- 7. the step's own window gate --"
rigArms="$( rigArmList "$rigFrag" )"
rigAssert "control: the gate's globs are read" "$( [ -n "$rigArms" ] && printf yes || printf no )" yes
rigAssert "control: a 27b name matches the gate" "$( rigArmMatches "$rigArms" qwen3.8-27b-nvfp4 )" 1
rigAssert "the served name matches the gate" "$( rigArmMatches "$rigArms" qwen4-35b-a3b-nvfp4 )" 1
rigAssert "control: another name does not" "$( rigArmMatches "$rigArms" gemma-3-12b )" 0

echo "-- 8. the rig's family row --"
rigOpenTable="$( . "$rigLimits" ; . "$rigModelTable" ; AgentsHarnessModelTable )"
rigAssert "the served name is sized at its own window" "$( rigLimitsOf "$rigOpenTable" qwen4-35b-a3b-nvfp4 )" "262144 32768"
rigAssert "the 27B row is unchanged" "$( rigLimitsOf "$rigOpenTable" qwen3.8-27b-nvfp4 )" "262144 32768"
rigAssert "the same table without that row falls to the catch-all" "$( rigLimitsOf "$( printf '%s\n' "$rigOpenTable" | awk 'index($0, "qwen4-35b-a3b-nvfp4|") != 1' )" qwen4-35b-a3b-nvfp4 )" "32768 8192"
rigAssert "control: a table of one matching row answers it" "$( rigLimitsOf 'qwen4-35b-a3b-nvfp4|262144|32768|thinking:template|control' qwen4-35b-a3b-nvfp4 )" "262144 32768"
rigAssert "control: and a catch-all table answers its default" "$( rigLimitsOf '*|4096|512|omit|control' qwen4-35b-a3b-nvfp4 )" "4096 512"

echo "-- 9. the install order, and the log gate --"
rigAssert "the checkpoint download runs before the unit stops" "$( rigArmOrder "$rigFrag" 'qwen4-nvfp4-checkpoint.manifest' 'systemctl stop mdci-llm.service' )" before
rigAssert "the engine install runs before the unit stops" "$( rigArmOrder "$rigFrag" 'vllm[b12x]==${VLLM_BUILD}' 'systemctl stop mdci-llm.service' )" before
rigAssert "the engine's registry check runs before the unit stops" "$( rigArmOrder "$rigFrag" 'r._VLLM_MODELS' 'systemctl stop mdci-llm.service' )" before
rigAssert "the environment file is written after the unit stops" "$( rigArmOrder "$rigFrag" 'systemctl stop mdci-llm.service' 'MDCI_VLLM_VENV=${ENGINE_VENV}' )" before
rigAssert "the engine is built in a venv named for the build" "$( rigHint "$rigFrag" 'ENGINE_VENV="${MODEL_HOME}/vllm/venv-${VLLM_BUILD}"' )" 1
rigAssert "the runtime file names that venv" "$( rigHaving "$rigFrag" '"MDCI_VLLM_VENV=${ENGINE_VENV}"' )" 1
rigAssert "no venv is moved after it is installed" "$( rigHaving "$rigFrag" 'mv "${ENGINE_VENV}"' )" 0
rigAssert "control: the fixed venv path is no longer named" "$( rigHaving "$rigFrag" 'vllm/venv"' )" 0
rigAssert "the /v1/models wait allows the 521s this serve took" "$( rigHint "$rigFrag" 'for i in $(seq 1 480); do' )" 1
rigAssert "the kernel log gate is gone" "$( rigHaving "$rigFrag" 'B12xNvFp4LinearKernel' )" 0
rigAssert "a marlin or cutlass fallback is still refused" "$( rigHaving "$rigFrag" 'the serve log names a marlin or cutlass kernel' )" 1
rigAssert "the log gate reads a line this checkpoint's serve writes" "$( rigHaving "$rigFrag" "grep -aqF 'FlashInferExperts [w=nvfp4, a=nvfp4]'" )" 1
rigAssert "the known-answer call is made before the log read" "$( rigArmOrder "$rigFrag" 'the known answer 133' 'FlashInferExperts [w=nvfp4, a=nvfp4]' )" before
rigAssert "control: a backend line the fragment does not carry reads zero" "$( rigHaving "$rigFrag" 'FlashInferExperts [w=mxfp4' )" 0

printf 'MGPU_PRESET_MODEL: %d assertions, %d failed\n' "$(( rigPassCount + rigFailCount ))" "$rigFailCount"
[ "$rigFailCount" -eq 0 ] || exit 1
exit 0
