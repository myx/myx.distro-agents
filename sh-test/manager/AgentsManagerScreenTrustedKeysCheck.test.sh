#!/usr/bin/env bash
# ^^^ for syntax checking in the editor only
##
## Behavioural check on the Server Keys trusted add/delete floor (S7 audit, sketch 14.8):
## the Console's keys list binds `A` to the wizard that adds a trusted key and `D` to the wizard
## that deletes one, each acts on the keys-we-trust group and the trusted record.
## Offline: reads the wizard plugin declarations only; no operation is called.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigWizards="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/manager/AgentsManagerScreen.Wizards.py"
[ -f "$rigWizards" ] || { echo "⛔ ERROR: the wizards plugin is missing: $rigWizards" >&2 ; exit 1 ; }

rigPass=0
rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
rigCount(){
	LC_ALL=C grep -c -F -- "$1" "$rigWizards" || :
}
rigAssert "the list binds A to the trusted-key add command" "$( rigCount '"name": "keytrustadd", "keys": ("A",)' )" "1"
rigAssert "the list binds D to the trusted-key delete command" "$( rigCount '"name": "keytrustdelete", "keys": ("D",)' )" "1"
rigAssert "the add command asks for the keys-we-trust group and calls its handler" "$( rigCount '"for": "the keys we trust"' ) $( rigCount 'ACTION_HANDLERS["keytrustadd"] = askKeyTrustAdd' )" "1 1"
rigAssert "the delete command asks for a trusted record and calls its handler" "$( rigCount '"for": "a key we trust"' ) $( rigCount 'ACTION_HANDLERS["keytrustdelete"] = askKeyTrustDelete' )" "1 1"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN TRUSTED KEYS CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	exit 1
fi
printf 'MANAGER_SCREEN_TRUSTED_KEYS: OK (%d assertions, offline)\n' "$rigPass"
