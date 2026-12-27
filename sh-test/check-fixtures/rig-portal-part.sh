#!/usr/bin/env bash
## rig-portal-part.sh <call> <tier held> -- the stand-in program of a part, for AgentsRigPortalPartsCheck: it answers what it was given or the blocks among the values, refuses, breaks or hangs, by the text of its input.
partInput="$( < /dev/stdin )"
case "$partInput" in
	*please-give*) partInput="${partInput#*\"blocks\": }" ; printf '{"blocks":%s}' "${partInput%\}\}\}}" ; exit 0 ;;
	*please-refuse*) echo "the gauge is \"sealed\"" >&2 ; exit 10 ;;
	*please-break*) echo "a secret of the host" >&2 ; exit 1 ;;
esac
printf '{"blocks":[{"kind":"text","text":"%s %s"}],"given":%s,"log":"gauge\\tset"}' "$1" "$2" "$partInput"
