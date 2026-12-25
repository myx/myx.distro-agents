## Takes a brief; gives the conversation threads it relays messages from, one `<channel>:<ts>` a line, each once: a relayed Wait result's own `# arrived on: slack:<channel>:<ts>` line, and a Slack permalink
## that carries thread_ts. Nothing else in a brief is read as one.
match( $0, /^# arrived on: slack:[A-Z0-9]+:[0-9]+\.[0-9]+/ ) {
	threadKey = substr( $0, 21, RLENGTH - 20 ) ; if ( ! ( threadKey in seenKeys ) ) { seenKeys[threadKey] = 1 ; print threadKey ; }
}
{
	restText = $0
	while ( match( restText, /\/archives\/[A-Z0-9]+\/p[0-9]+\?[^ >)]*thread_ts=[0-9]+\.[0-9]+/ ) ) {
		linkText = substr( restText, RSTART, RLENGTH ) ; restText = substr( restText, RSTART + RLENGTH )
		channelId = linkText ; sub( /^\/archives\//, "", channelId ) ; sub( /\/.*/, "", channelId )
		threadTs = linkText ; sub( /.*thread_ts=/, "", threadTs )
		threadKey = channelId ":" threadTs ; if ( ! ( threadKey in seenKeys ) ) { seenKeys[threadKey] = 1 ; print threadKey ; }
	}
}
