#!/usr/bin/env bash
# ^^^ for syntax checking in the editor only
##
## Behavioural check on the two console call sites of the installed-model reader: the free-prompt
## operation and the feature list both ask AgentsToolsManagerFeatureCheck, the one reader the family
## uses, instead of running a feature's command from the source tree to learn its state.
## Offline: reads the two manager sources only; no operation is called.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigManager="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/manager"
rigAsk="$rigManager/AgentsTools.OpManagerFeatureAsk.exec.include"
rigList="$rigManager/AgentsTools.ManagerFeature.decl.include"
[ -f "$rigAsk" ] || { echo "⛔ ERROR: the free-prompt include is missing: $rigAsk" >&2 ; exit 1 ; }
[ -f "$rigList" ] || { echo "⛔ ERROR: the feature declaration include is missing: $rigList" >&2 ; exit 1 ; }

rigPass=0
rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
rigAskUses="$( LC_ALL=C grep -c 'AgentsToolsManagerFeatureCheck setup.feature-local-ai' "$rigAsk" || : )"
rigAskUses="${rigAskUses:-0}"
rigListUses="$( LC_ALL=C grep -c 'AgentsToolsManagerFeatureCheck "\$listFeature"' "$rigList" || : )"
rigListUses="${rigListUses:-0}"
rigAssert "the free-prompt operation asks the installed-model reader for the model's state and kind" "$rigAskUses" "2"
rigAssert "the feature list asks the installed-model reader for each feature" "$rigListUses" "1"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ MANAGER FEATURE READER CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	exit 1
fi
printf 'MANAGER_FEATURE_READER: OK (%d assertions, offline)\n' "$rigPass"
