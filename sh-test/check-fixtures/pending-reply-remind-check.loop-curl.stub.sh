#!/bin/sh
## Stands in for curl of a main-loop scenario: it appends each file sent as a form part to `posted`, and the call's words to
## curl.log, both beside its bin directory, and answers as Slack does to a posted message.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
rigDir="${0%/*}/.."
cat > /dev/null
for curlWord in "$@" ; do
	case "$curlWord" in
		@-) ;;
		*@/*)
			cat "/${curlWord#*@/}" >> "$rigDir/posted"
			echo >> "$rigDir/posted"
		;;
	esac
done
echo "$*" >> "$rigDir/curl.log"
printf '{"ok":true,"channel":"CRIG00001","ts":"1700000001.000100","message":{"ts":"1700000001.000100"}}\n'
