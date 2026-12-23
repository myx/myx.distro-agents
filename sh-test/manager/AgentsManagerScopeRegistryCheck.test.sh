#!/usr/bin/env bash
# ^^^ for syntax checking in the editor only
##
## Behavioural check on the subsystem registration floor of Scope Settings (S7 audit, sketch 14.7):
## the agents console registers its scope sources, known and unlisted globs, the describe hook and the
## other line kinds through its scope-settings.list rather than a list kept in the screen.
## Offline: reads the package's own registration file only; no operation is called.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigList="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/config/scope-settings.list"
[ -f "$rigList" ] || { echo "⛔ ERROR: the scope registration file is missing: $rigList" >&2 ; exit 1 ; }
rigFormFile="$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/manager/LocalManagerScreen.Scopes.py"
[ -f "$rigFormFile" ] || { echo "⛔ ERROR: the scope form file is missing: $rigFormFile" >&2 ; exit 1 ; }

rigPass=0
rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
rigKinds="$( LC_ALL=C awk '!/^[[:space:]]*#/ && NF { print $1 ; }' "$rigList" | LC_ALL=C sort | LC_ALL=C tr '\n' ' ' )"
rigAssert "scope-settings.list registers the source, glob, guard, create, secret and describe kinds" "$rigKinds" "create describe guard known secret source unlisted "
rigAssert "it names at least one scope source" "$( LC_ALL=C awk -F'\t' '$1 == "source" && NF >= 3 { print $2 ; }' "$rigList" | LC_ALL=C tr '\n' ' ' )" "agents "
rigAssert "it names the describe hook" "$( LC_ALL=C awk -F'\t' '$1 == "describe" && NF >= 4 { print $2 ; }' "$rigList" | LC_ALL=C tr '\n' ' ' )" "agents:* "
rigAssert "the screen's kind-form registry has the built-in choice and number editors" "$( LC_ALL=C sed -n 's/^SCOPE_KIND_FORMS.setdefault("\([^"]*\)".*/\1/p' "$rigFormFile" | LC_ALL=C sort | LC_ALL=C tr '\n' ' ' )" "choice number "
rigAssert "the kind-form registry all parts share through globals() is there" "$( LC_ALL=C grep -c '^SCOPE_KIND_FORMS = globals().setdefault("SCOPE_KIND_FORMS", {})$' "$rigFormFile" )" "1"
rigAssert "a key's form is looked up in that registry by its kind" "$( LC_ALL=C grep -c 'SCOPE_KIND_FORMS.get(askKeyHeld.get("kind", "-"))' "$rigFormFile" )" "1"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ MANAGER SCOPE REGISTRY CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	exit 1
fi
printf 'MANAGER_SCOPE_REGISTRY: OK (%d assertions, offline)\n' "$rigPass"
