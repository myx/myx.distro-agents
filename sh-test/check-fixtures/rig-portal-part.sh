#!/usr/bin/env bash
## rig-portal-part.sh <call> <tier held> -- the stand-in program of a part, for AgentsRigPortalPartsCheck: it answers what it was given, the blocks among the values or a subject, refuses with a line or with what the values say, breaks or hangs, by the text of its input.
partInput="$( < /dev/stdin )"
case "$partInput" in
	*please-give*) partInput="${partInput#*\"blocks\": }" ; printf '{"blocks":%s}' "${partInput%\}\}\}}" ; exit 0 ;;
	*please-refuse*) echo "the gauge is \"sealed\"" >&2 ; exit 10 ;;
	*please-break*) echo "a secret of the host" >&2 ; exit 1 ;;
	*please-say*) partInput="${partInput#*\"say\": }" ; printf '%s' "${partInput%\}\}\}}" ; echo "the plain reason" >&2 ; exit 10 ;;
	*please-garble*) printf '{"refusal":' ; echo "the gauge is broken" >&2 ; exit 10 ;;
	*please-name*) printf '{"blocks":[],"log":"named","subject":"the gauge 7"}' ; exit 0 ;;
esac
printf '{"blocks":[{"kind":"text","text":"%s %s"}],"given":%s,"log":"gauge\\tset"}' "$1" "$2" "$partInput"
