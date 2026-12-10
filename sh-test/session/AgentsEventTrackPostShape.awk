## For AgentsEventTrackPostCheck: counts what the box replaces, over rigFlat's path=value lines.
## Gives: <loose>:<odd child>:<divider>:<quote>:<empty line>.
/^blocks\.[0-9]+\.type=/ && $0 !~ /=container$/ { looseCount++ ; }
/^blocks\.[0-9]+\.child_blocks\.[0-9]+\.type=/ && $0 !~ /=(section|context)$/ { oddCount++ ; }
/\.type=divider$/ { dividerCount++ ; }
/\.text=/ {
	nodeText = substr( $0, index( $0, "=" ) + 1 ) ;
	if ( nodeText ~ /^(>|&gt;)/ || nodeText ~ /\\n(>|&gt;)/ ) { quoteCount++ ; } ;
	if ( nodeText == "" || nodeText ~ /^\\n/ || nodeText ~ /\\n\\n/ || nodeText ~ /\\n$/ ) { spacerCount++ ; } ;
}
END { print looseCount + 0 ":" oddCount + 0 ":" dividerCount + 0 ":" quoteCount + 0 ":" spacerCount + 0 ; }
