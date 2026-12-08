#!/usr/bin/env bash
## Slack-shaped fake curl for the owed-reply checks. Opens no socket. Answers from the scenario folder the check names in
## $RIG_SCENARIO: `history.<ts>.json` is the answer for a history read windowed at that ts, `replies.<ts>.json` the answer for
## a reply read anchored at it, and `here.<ts>.json` the answer for a permalink read of that message, which is the one call
## that answers whether Slack holds it. A missing `here.<ts>.json` answers as Slack does: `message_not_found`. A ts with no
## history or replies file answers an empty history and `thread_not_found`. Every call is logged as `<method> <ts>` in
## $RIG_SCENARIO/calls.
set -u
rigMethod=""
rigPrev=""
rigTs=""
for rigArg in "$@" ; do
	case "$rigPrev" in
		--data-urlencode)
			case "$rigArg" in
				oldest@*) rigTs="$( cat "${rigArg#oldest@}" 2> /dev/null )" ;;
				ts@*) [ -n "$rigTs" ] || rigTs="$( cat "${rigArg#ts@}" 2> /dev/null )" ;;
				message_ts@*) rigTs="$( cat "${rigArg#message_ts@}" 2> /dev/null )" ;;
			esac
		;;
	esac
	case "$rigArg" in
		https://slack.com/api/*) rigMethod="${rigArg#https://slack.com/api/}" ; rigMethod="${rigMethod%%\?*}" ;;
	esac
	rigPrev="$rigArg"
done
[ -n "${RIG_SCENARIO:-}" ] || { printf '{"ok":false,"error":"rig_no_scenario"}\n' ; exit 0 ; }
printf '%s %s\n' "$rigMethod" "${rigTs:--}" >> "$RIG_SCENARIO/calls"
case "$rigMethod" in
	conversations.history)
		if [ -n "$rigTs" ] && [ -f "$RIG_SCENARIO/history.$rigTs.json" ] ; then
			cat "$RIG_SCENARIO/history.$rigTs.json"
		else
			printf '{"ok":true,"messages":[],"has_more":false}\n'
		fi
	;;
	conversations.replies)
		if [ -n "$rigTs" ] && [ -f "$RIG_SCENARIO/replies.$rigTs.json" ] ; then
			cat "$RIG_SCENARIO/replies.$rigTs.json"
		else
			printf '{"ok":false,"error":"thread_not_found"}\n'
		fi
	;;
	chat.getPermalink)
		## The scenario's own answer, whole: a check writes `ok` with a permalink for a message Slack holds, `ok` with nothing
		## for an answer that proves neither way, and `message_not_found` for a message it does not hold.
		if [ -n "$rigTs" ] && [ -f "$RIG_SCENARIO/here.$rigTs.json" ] ; then
			cat "$RIG_SCENARIO/here.$rigTs.json"
		else
			printf '{"ok":false,"error":"message_not_found"}\n'
		fi
	;;
	auth.test) printf '{"ok":true,"url":"https://rig.invalid/","user_id":"URIGBOT01"}\n' ;;
	conversations.info) printf '{"ok":true,"channel":{"id":"C0RIGTEAM1","is_im":false,"is_mpim":false}}\n' ;;
	*) printf '{"ok":true,"messages":[]}\n' ;;
esac
exit 0
