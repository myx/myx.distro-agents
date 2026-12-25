#!/usr/bin/env awk

# Takes the environment SEEN_CHANNEL, -v ownUser and the rendering of a wait source. Gives `<conversation>:<ts>` for each message of a person other than ownUser.
BEGIN { convId = ENVIRON["SEEN_CHANNEL"] ; }
function convOf( nameWord ) { return ( nameWord ~ /^[CDG][A-Z0-9]+$/ ) ? nameWord : "" ; }
/^# in / { headWord = $3 ; sub( /:.*$/, "", headWord ) ; convId = convOf( headWord ) ; next ; }
/^# via slack:/ { headWord = $3 ; sub( /:.*$/, "", headWord ) ; convId = convOf( headWord ) ; next ; }
## `# replies to your post <conversation>:<ts>`: the conversation is its sixth word, the fifth being `post`.
/^# replies to your post / { headWord = $6 ; sub( /:.*$/, "", headWord ) ; convId = convOf( headWord ) ; next ; }
/^[0-9]+\.[0-9]+ \| / { split( $0, lineField, " \\| " ) ; if ( convId != "" && lineField[2] ~ /^[UW][A-Z0-9]+$/ && lineField[2] != ownUser ) { print convId ":" $1 ; } ; }
