#!/usr/bin/env bash
## AgentsEventTrackPostCheck's curl: logs each call and posted body under RIG_SCENARIO. Files there make it
## rate-limit or refuse.
set -u
cat > /dev/null
rigMethod="no-method" rigBody="" rigHeaders="" rigPrev=""
for rigArg in "$@" ; do
	case "$rigPrev" in -D) rigHeaders="$rigArg" ;; esac
	case "$rigArg" in
		https://slack.com/api/*) rigMethod="${rigArg#https://slack.com/api/}" ;;
		http://*|https://*) rigMethod="url:$rigArg" ;;
		@-) ;;
		@*) rigBody="${rigArg#@}" ;;
	esac
	rigPrev="$rigArg"
done
printf '%s\n' "$rigMethod" >> "$RIG_SCENARIO/calls"
if [ -f "$RIG_SCENARIO/ratelimit-once" ] || { [ -f "$RIG_SCENARIO/ratelimit-call" ] && [ "$(< "$RIG_SCENARIO/ratelimit-call" )" = "$( awk 'END { print NR ; }' "$RIG_SCENARIO/calls" )" ] ; } ; then
	rm -f "$RIG_SCENARIO/ratelimit-once"
	[ -z "$rigHeaders" ] || printf 'HTTP/2 429\r\nretry-after: 1\r\n\r\n' > "$rigHeaders"
	printf '{"ok":false,"error":"ratelimited"}\n'
	exit 0
fi
[ -z "$rigHeaders" ] || printf 'HTTP/2 200\r\n\r\n' > "$rigHeaders"
case "$rigMethod" in
	chat.postMessage|chat.update)
		rigKind="text"
		[ -z "$rigBody" ] || ! grep -q -F '"blocks":[' "$rigBody" || rigKind="blocks"
		printf '%s\n' "$rigKind" >> "$RIG_SCENARIO/kinds"
		if [ -f "$RIG_SCENARIO/refuse" ] ; then printf '{"ok":false,"error":"channel_not_found"}\n' ; exit 0 ; fi
		if [ "$rigKind" = "blocks" ] && [ -f "$RIG_SCENARIO/refuse-blocks" ] ; then printf '{"ok":false,"error":"invalid_blocks"}\n' ; exit 0 ; fi
		if [ "$rigKind" = "blocks" ] && [ -f "$RIG_SCENARIO/refuse-blocks-pointer" ] ; then
			printf '{"ok":false,"error":"invalid_arguments","response_metadata":{"messages":["[ERROR] unsupported type: container [json-pointer:/blocks/0/type]"]}}\n' ; exit 0
		fi
		if [ "$rigKind" = "text" ] && [ -f "$RIG_SCENARIO/refuse-text" ] ; then printf '{"ok":false,"error":"channel_not_found"}\n' ; exit 0 ; fi
		rigPostNo=0
		[ ! -f "$RIG_SCENARIO/posts" ] || IFS= read -r rigPostNo < "$RIG_SCENARIO/posts" || :
		rigPostNo=$(( rigPostNo + 1 ))
		printf '%s' "$rigPostNo" > "$RIG_SCENARIO/posts"
		[ -z "$rigBody" ] || cp "$rigBody" "$RIG_SCENARIO/post.$rigPostNo"
		printf '{"ok":true,"channel":"CRIGTRACK","ts":"1700000001.%06d","message":{"ts":"1700000001.%06d"}}\n' "$(( 100 + rigPostNo ))" "$(( 100 + rigPostNo ))"
	;;
	*) printf '{"ok":false,"error":"rig_unhandled"}\n' ;;
esac
