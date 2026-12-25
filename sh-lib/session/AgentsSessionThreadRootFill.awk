#!/usr/bin/env awk
# Fills the root post of a coworking session's thread (sh-lib/templates/session-thread.root.format.md):
# its `## root` block under `# Skeleton`, one line. The slots are filled by the one shared
# filler, loaded ahead of this file (AgentsToolsToolingTemplateFill, AgentsToolingTemplateFill.awk).
# What it fills with travels in the environment, never -v, which would decode backslashes in
# a value: STR_SESSION_NAME, STR_STARTED_BY, STR_SERVER (the host name of the machine the session
# runs on), STR_ROUTINES (the routine frames, one line where the session records any).
# Exit 3: the template has no such block. Exit 4: the session has no name to show.

## A value as Slack shows it: its control characters as the entities Slack decodes, and a
## line break or a tab as one space, since the root is one line.
function strValue( valueText ) {
	gsub( /[\r\n\t]+/, " ", valueText ) ;
	gsub( /&/, "\\&amp;", valueText ) ;
	gsub( /</, "\\&lt;", valueText ) ;
	gsub( />/, "\\&gt;", valueText ) ;
	return valueText ;
}
## The value the shared filler asks for (AgentsToolingTemplateFill.awk): a slot of the root.
function ttSlot( slotName ) {
	if ( slotName == "session-name" ) { return strValue( ENVIRON["STR_SESSION_NAME"] ) ; }
	if ( slotName == "started-by" ) { return strValue( ENVIRON["STR_STARTED_BY"] ) ; }
	if ( slotName == "server" ) { return strValue( ENVIRON["STR_SERVER"] ) ; }
	if ( slotName == "routines" ) { return strValue( ENVIRON["STR_ROUTINES"] ) ; }
	return "" ;
}
BEGIN {
	if ( ! ttRead( ARGV[1] ) || ! ( ( "Skeleton" SUBSEP "root" ) in ttHas ) ) { exit 3 ; }
	strText = ttFill( ttBlock["Skeleton", "root"] ) ;
	if ( ttRequiredEmpty ) { exit 4 ; }
	print strText ;
	exit 0 ;
}
