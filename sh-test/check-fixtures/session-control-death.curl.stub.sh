#!/bin/sh
## The rig's `curl` as Slack: each call is logged in slack/ beside its folder; slack/post-errors fails the next post,
## slack/hang and slack/hang-read leave posts and reads unanswered; bodies holds the posts taken.
rigDir="${0%/*}/../slack"
rigHeader="$( cat )"
rigMethod="" ; rigPrevArg="" ; rigBody="" ; rigThreadTs=""
for rigArg in "$@" ; do
	case "$rigArg" in https://slack.com/api/*) rigMethod="${rigArg#https://slack.com/api/}" ; rigMethod="${rigMethod%%\?*}" ;; esac
	[ "$rigPrevArg" != "--data-binary" ] || rigBody="${rigArg#@}"
	rigPrevArg="$rigArg"
	## A form field arrives as `<name>=<value>`, or `<name>@<file>` when long.
	case "$rigArg" in
		ts=*) rigThreadTs="${rigArg#ts=}" ;;
		ts@*) rigThreadTs="$( cat "${rigArg#ts@}" 2> /dev/null )" ;;
	esac
done
rigKeep(){ [ -z "$rigBody" ] || { printf '%s ' "$rigMethod" ; cat "$rigBody" ; echo ; } >> "$rigDir/$1" ; }
rigToken="${rigHeader#Authorization: Bearer }"
printf '%s %s\n' "$rigMethod" "$rigToken" >> "$rigDir/calls"
case "$rigMethod" in
	auth.test) printf '{"ok":true,"url":"https://rig.invalid/","user_id":"URIGBOT01"}\n' ;;
	chat.postMessage)
		[ ! -e "$rigDir/hang" ] || { rigKeep bodies.hung ; exec sleep 30 ; }
		if [ -s "$rigDir/post-errors" ] ; then
			rigError="$( head -1 "$rigDir/post-errors" )"
			tail -n +2 "$rigDir/post-errors" > "$rigDir/post-errors.next" && mv "$rigDir/post-errors.next" "$rigDir/post-errors"
			rigKeep bodies.refused
			printf '{"ok":false,"error":"%s"}\n' "$rigError"
			exit 0
		fi
		rigKeep bodies
		rigTs="$( date +%s ).$( printf '%06d' "$$" )"
		printf '{"ok":true,"channel":"DRIG00001","ts":"%s","message":{"ts":"%s","user":"URIGBOT01"}}\n' "$rigTs" "$rigTs"
	;;
	reactions.add) [ ! -e "$rigDir/hang-react" ] || exec sleep 30 ; rigKeep bodies ; printf '{"ok":true}\n' ;;
	## The owner's direct conversation, as the send path asks Slack about it before posting there.
	conversations.info) printf '{"ok":true,"channel":{"id":"URIGOWNER","is_im":true,"user":"URIGOWNER"}}\n' ;;
	users.info) printf '{"ok":true,"user":{"id":"URIGOWNER","name":"owner","real_name":"Rig Owner","is_bot":false}}\n' ;;
	conversations.replies)
		[ ! -e "$rigDir/hang-read" ] || exec sleep 30
		## Slack answers a thread with its root post first, found by the `ts` the caller sends.
		if [ -s "$rigDir/replies.json" ] ; then cat "$rigDir/replies.json" ; else
			printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGBOT01","text":"the question"}],"has_more":false}\n' "$rigThreadTs"
		fi
	;;
	*) rigKeep bodies ; printf '{"ok":false,"error":"channel_not_found"}\n' ;;
esac
