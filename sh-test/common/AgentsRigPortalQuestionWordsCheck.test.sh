#!/usr/bin/env bash
## AgentsRigPortalQuestionWordsCheck -- the words a local model gives for a question of the rig portal, on a scratch origin: what the model is asked, what of its answer is taken, and what a rig with no model answers.
## The cases are in AgentsRigPortalQuestionWordsCheck.py, beside this file. The local AI feature is a stand-in, and the library is a real copy. Offline.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" ] || rigRefuse "the tool program is not at the origin this workspace resolves"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigPortalQuestionWordsCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigFeature="$rigTmp/origin/myx/mdci-packages-myx/setup.feature-local-ai"
mkdir -p "$rigTmp/ws/.local/temp" "$rigTmp/home" "$rigTmp/origin/myx/myx.distro-agents" "$rigFeature/host/install" "$rigFeature/data/local-ai" || exit 1
rsync -rtLO "$rigPackage/sh-lib/" "$rigTmp/origin/myx/myx.distro-agents/sh-lib/" || rigRefuse "the library could not be copied"
printf 'cat "$RIG_ROOT/parts"\n' > "$rigFeature/host/install/common-mdci.50.local-ai.check.txt"
cat > "$rigFeature/data/local-ai/mdci-local-ai" <<'RIGMODEL'
printf '%s\n' "$2" > "$RIG_ROOT/model"
cat > "$RIG_ROOT/prompt"
cat "$RIG_ROOT/reply"
RIGMODEL
cd "$rigTmp/ws" || exit 1
env -i RIG_ROOT="$rigTmp" HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$rigTmp/origin" python3 -B "$rigPackage/sh-test/common/AgentsRigPortalQuestionWordsCheck.py"
