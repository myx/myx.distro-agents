#!/usr/bin/env awk

# Takes -F= and the stderr of a post operation. Gives `<channel>:<ts>` of the message it reports sent, by its `SENT_MESSAGE_CHANNEL=` and `SENT_MESSAGE_TS=` lines; nothing where it reports no such message.
$1 == "SENT_MESSAGE_CHANNEL" { sentChannel = $2 ; }
$1 == "SENT_MESSAGE_TS" { sentTs = $2 ; }
END { if ( sentChannel != "" && sentTs != "" ) { print sentChannel ":" sentTs ; } ; }
