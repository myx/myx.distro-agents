#!/usr/bin/env bash
# ^^^ for syntax checking in the editor only
##
## Behavioural check on the claude-to-claude-native PRESET_CLI_SERVICE floor (S7 audit, sketch 14.8):
## the CLI-service wizard lists `claude-native` among its service types and writes the chosen
## service into PRESET_CLI_SERVICE. Offline: reads the wizard code and its check only.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigWizards="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/manager/AgentsManagerScreen.Wizards.py"
rigWizardCheck="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/manager/AgentsManagerScreenWizardsCheck.test.sh"
[ -f "$rigWizards" ] || { echo "⛔ ERROR: the wizards plugin is missing: $rigWizards" >&2 ; exit 1 ; }
[ -f "$rigWizardCheck" ] || { echo "⛔ ERROR: the wizard check is missing: $rigWizardCheck" >&2 ; exit 1 ; }

rigPass=0
rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
rigAssert "the CLI-service wizard's option list includes claude-native" "$( LC_ALL=C grep -c -F 'deepseek claude-native copilot-native grok-native ; do rigRow option cli-service' "$rigWizardCheck" || : )" "1"
rigAssert "the service step reads the chosen service for the preset write" "$( LC_ALL=C grep -c -F 'PRESET_CLI_SERVICE", service, presetHeld' "$rigWizards" || : )" "1"
rigAssert "the apply writes the chosen service into PRESET_CLI_SERVICE" "$( LC_ALL=C grep -c -F '("PRESET_CLI_SERVICE", service,' "$rigWizards" || : )" "1"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN CLAUDE-NATIVE CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	exit 1
fi
printf 'MANAGER_SCREEN_CLAUDE_NATIVE: OK (%d assertions, offline)\n' "$rigPass"
