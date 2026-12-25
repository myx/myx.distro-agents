#!/usr/bin/env awk
# Fills the macros of one word of a routine's `input-scan-def:`: `{{<option-name>}}` over the five names of
# the common option set, the values of the spawn's own context, handed in the environment. By the shared filler
# (AgentsToolingTemplateFill.awk, loaded ahead of this file with -f): by position, so & and \ in a value pass through.
# A name that is none of the five stays as written, and the caller refuses the definition for it.
function ttSlot( slotName ) {
	if ( slotName == "team-member" ) { return ENVIRON["SCAN_TEAM_MEMBER"] ; }
	if ( slotName == "session-id" ) { return ENVIRON["SCAN_SESSION_ID"] ; }
	if ( slotName == "spawn-id" ) { return ENVIRON["SCAN_SPAWN_ID"] ; }
	if ( slotName == "select-workspace" ) { return ENVIRON["SCAN_SELECT_WORKSPACE"] ; }
	if ( slotName == "tooling-origin" ) { return ENVIRON["SCAN_TOOLING_ORIGIN"] ; }
	return "{{" slotName "}}" ;
}
{ printf "%s", ttFillSlots( $0, 0 ) ; }
