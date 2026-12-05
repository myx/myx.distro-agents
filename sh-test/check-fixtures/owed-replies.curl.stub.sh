#!/usr/bin/env bash
## Slack-shaped fake curl for AgentsOwedRepliesAddressCheck.test.sh. Opens no socket. Answers from the scenario folder the check
## names in $RIG_SCENARIO: `history.<ts>.json` is the answer for a history read windowed at that ts, and `replies.<ts>.json` the
## answer for a reply read anchored at it. A ts with no file answers as Slack does when nothing sits there: an empty history, and
## `thread_not_found` for the anchored reply read. Every call is logged as `<method> <ts>` in $RIG_SCENARIO/calls.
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
	auth.test) printf '{"ok":true,"url":"https://rig.invalid/","user_id":"URIGBOT01"}\n' ;;
	conversations.info) printf '{"ok":true,"channel":{"id":"C0RIGTEAM1","is_im":false,"is_mpim":false}}\n' ;;
	*) printf '{"ok":true,"messages":[]}\n' ;;
esac
exit 0
