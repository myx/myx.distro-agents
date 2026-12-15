#!/bin/sh
## Stands in for curl of a main-loop scenario: it appends each file sent as a form part to `posted`, and the call's words to
## curl.log, both beside its bin directory, and answers as Slack does to a posted message.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
rigDir="${0%/*}/.."
cat > /dev/null
curlThread=""
for curlWord in "$@" ; do
	case "$curlWord" in ts@/*) curlThread="$( cat "/${curlWord#*@/}" )" ;; esac
	case "$curlWord" in
		@-) ;;
		*@/*)
			cat "/${curlWord#*@/}" >> "$rigDir/posted"
			echo >> "$rigDir/posted"
		;;
	esac
done
echo "$*" >> "$rigDir/curl.log"
## Asked who the caller is, it answers the rig member's own account; asked whose a conversation is, a direct one with the rig owner;
## asked for a thread, that thread with its first message alone, written by that account. A send reads all three before it posts.
case " $* " in
	*" https://slack.com/api/auth.test"*) printf '{"ok":true,"user_id":"URIGSELF1"}\n' ; exit 0 ;;
	*" https://slack.com/api/conversations.info"*) printf '{"ok":true,"channel":{"id":"DRIGOWNER","is_im":true,"is_mpim":false,"user":"URIGOWNER"}}\n' ; exit 0 ;;
	*" https://slack.com/api/conversations.replies"*) printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGSELF1","text":"first"}],"has_more":false}\n' "$curlThread" ; exit 0 ;;
esac
printf '{"ok":true,"channel":"CRIG00001","ts":"1700000001.000100","message":{"ts":"1700000001.000100"}}\n'
