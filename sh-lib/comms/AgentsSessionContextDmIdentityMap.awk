#!/usr/bin/env awk
# Maps a Slack dm= marker's channel id to its identity, where the marker states one.
/^## dm=/ {
	markerText = $0
	sub(/^## dm=/, "", markerText)
	channelId = markerText ; sub(/ .*/, "", channelId)
	## identity= is optional -- without it, idn silently takes the channel id, and the read switches from bot token to member token.
	identityName = ""
	if (markerText ~ /identity=/) {
		identityName = markerText ; sub(/^.*identity=/, "", identityName) ; sub(/ .*/, "", identityName)
	}
	if (channelId != "" && identityName != "") print channelId, identityName
}
