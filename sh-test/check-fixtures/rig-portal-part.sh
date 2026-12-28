#!/usr/bin/env bash
## rig-portal-part.sh <call> <tier held> -- the stand-in program of a part, for AgentsRigPortalPartsCheck: it answers what it was given, the blocks among the values or a subject, refuses with a line or with what the values say, breaks or hangs, names its settings, answers a size, prints without end or waits to be let go, by the text of its input.
partInput="$( < /dev/stdin )"
case "$partInput" in
	*please-env*) printf '{"blocks":[],"names":"%s"}' "$( compgen -e | tr '\n' ' ' )" ; exit 0 ;;
	*please-flood*) exec yes ;;
	## an answer of `size` bytes, and `lines` empty lines after it
	*please-fill*)
		partSize="${partInput##*\"size\": }" ; partSize="${partSize%%[!0-9]*}"
		printf '{"blocks":[],"pad":"' ; head -c "$(( partSize - 22 ))" /dev/zero | tr '\0' x ; printf '"}'
		case "$partInput" in *'"lines": '*) printf '\n\n\n' ;; esac
		exit 0
	;;
	*please-wait*)
		: > "$MMDAPP/.local/temp/part-waits.$$"
		for waitTurn in {1..150} ; do [ ! -e "$MMDAPP/.local/temp/part-goes" ] || break ; sleep 0.1 ; done
		printf '{"blocks":[]}' ; exit 0
	;;
	*please-moan*) yes "one more complaint" | head -c 3000000 >&2 ; printf '\nthe last reason\n' >&2 ; exit 10 ;;
	## it ends by itself after 40 seconds, and a child of its own holds its pipes
	*please-hang*) sleep 40 & echo "$!" > "$MMDAPP/.local/temp/part-hangs" ; echo "it hangs" >&2 ; wait ; printf '{"blocks":[]}' ; exit 0 ;;
	*please-give*) partInput="${partInput#*\"blocks\": }" ; printf '{"blocks":%s}' "${partInput%\}\}\}}" ; exit 0 ;;
	*please-refuse*) echo "the gauge is \"sealed\"" >&2 ; exit 10 ;;
	*please-break*) echo "a secret of the host" >&2 ; exit 1 ;;
	*please-say*) partInput="${partInput#*\"say\": }" ; printf '%s' "${partInput%\}\}\}}" ; echo "the plain reason" >&2 ; exit 10 ;;
	*please-garble*) printf '{"refusal":' ; echo "the gauge is broken" >&2 ; exit 10 ;;
	*please-name*) printf '{"blocks":[],"log":"named","subject":"the gauge 7"}' ; exit 0 ;;
esac
printf '{"blocks":[{"kind":"text","text":"%s %s"}],"given":%s,"log":"gauge\\tset"}' "$1" "$2" "$partInput"
