#!/usr/bin/env bash
## Answers the model from $RIG_SCENARIO/res.<round>, and every Slack call with ok. No socket.
set -u
rigBody="" rigPrev=""
for rigArg in "$@" ; do
	[ "$rigPrev" != "--data-binary" ] || rigBody="${rigArg#@}"
	rigPrev="$rigArg"
done
case " $* " in
	*"harness-park.invalid/"*)
		rigRound=$(( $( cat "$RIG_SCENARIO/round" ) + 1 ))
		printf '%s' "$rigRound" > "$RIG_SCENARIO/round"
		[ ! -f "$rigBody" ] || cp "$rigBody" "$RIG_SCENARIO/req.$rigRound"
		[ -f "$RIG_SCENARIO/res.$rigRound" ] || { printf 'rig: no stream for round %s\n' "$rigRound" >&2 ; exit 1 ; }
		cat "$RIG_SCENARIO/res.$rigRound"
		exit 0
	;;
	*"slack.com/api/"*)
		printf 'chat.postMessage\n' >> "$RIG_SCENARIO/slack.calls"
		case "$*" in
			*"auth.test"*) printf '{"ok":true,"user_id":"URIGSELF1"}\n' ; exit 0 ;;
			*"conversations.open"*) printf '{"ok":true,"channel":{"id":"DPARK0001"}}\n' ; exit 0 ;;
			*"users.lookupByEmail"*|*"users.info"*) printf '{"ok":true,"user":{"id":"URIGSELF1"}}\n' ; exit 0 ;;
			## the thread of the run's record holds its root: a reply under a ts Slack holds no message of is refused
			*"conversations.replies"*) printf '{"ok":true,"messages":[{"type":"message","user":"URIGSELF1","ts":"1700000000.000800","text":"rig session"}],"has_more":false}\n' ; exit 0 ;;
			*"conversations.history"*) printf '{"ok":true,"messages":[],"has_more":false}\n' ; exit 0 ;;
			*"conversations.list"*) printf '{"ok":true,"channels":[],"response_metadata":{"next_cursor":""}}\n' ; exit 0 ;;
		esac
		printf '{"ok":true,"channel":"CPARK0001","ts":"1700000001.000900","message":{"ts":"1700000001.000900","user":"URIGSELF1"}}\n'
		exit 0
	;;
esac
cat > /dev/null
exit 7
