#!/usr/bin/env awk

# Takes an answered readback record. Gives one line, separated by \037: the kind, status, item, verdict, verdict-text, answered-by and resolved-at of its front matter, then the text of the last `**📥 What I understood**` block.
$0 == "---" { dashCount++ ; next ; }
dashCount == 1 { colonAt = index( $0, ": " ) ; if ( colonAt > 1 ) { headerField[ substr( $0, 1, colonAt - 1 ) ] = substr( $0, colonAt + 2 ) ; } ; next ; }
# A record asked again keeps one understanding per version under `## Revision <n>`: the latest block is the answered one, so each heading starts the value afresh.
dashCount >= 2 && index( $0, "**📥 What I understood**" ) == 1 { understoodOn = 1 ; understoodText = "" ; next ; }
understoodOn && $0 ~ /^[ \t]*$/ { if ( understoodText != "" ) { understoodOn = 0 ; } ; next ; }
understoodOn { understoodText = ( understoodText == "" ? $0 : understoodText " " $0 ) ; }
END { printf "%s\037%s\037%s\037%s\037%s\037%s\037%s\037%s\n", headerField["kind"], headerField["status"], headerField["item"], headerField["verdict"], headerField["verdict-text"], headerField["answered-by"], headerField["resolved-at"], understoodText ; }
