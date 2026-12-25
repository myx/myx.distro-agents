#!/usr/bin/env awk
# Prints a member's Slack icon and alias, tab-separated, read from its own .basic.md.
iconMark  == "" && /^- \*\*Slack shortcode\*\*:/	{ iconMark  = $2 ; }
emojiMark == "" && /^- \*\*Unicode character\*\*:/	{ emojiMark = $2 ; }
aliasName == "" && /^- \*\*Alias\*\*:/		{ aliasName = $2 ; }
END {
	if ( iconMark == "" ) { iconMark = emojiMark ; }
	gsub( /`/, "", iconMark )  ; sub( /[[:space:]].*$/, "", iconMark ) ;
	gsub( /`/, "", aliasName ) ; sub( /[[:space:]].*$/, "", aliasName ) ; sub( /\.$/, "", aliasName ) ;
	if ( aliasName !~ /^[A-Za-z0-9._-]+$/ ) { aliasName = memberName ; }
	printf "%s\t%s\n", iconMark, aliasName ;
}
