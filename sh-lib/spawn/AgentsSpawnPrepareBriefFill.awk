#!/usr/bin/env awk
# Fills {{member}}/{{routine}}/{{kind}}/{{kind-routine}}/{{executors}}/{{invitees}}/{{open-warnings}}/{{directives}}/{{access}} slots in a
# brief template's Skeleton block, keeping the [own]/[native] lines of BRIEF_HARNESS only.
## The slots are filled by the one shared filler, loaded ahead of this file
## (AgentsToolsToolingTemplateFill, AgentsToolingTemplateFill.awk): by position, never gsub,
## so & and \ in a value pass through literally.
## The value the shared filler asks for (AgentsToolingTemplateFill.awk): a slot of the brief.
## Any other `{{name}}` is no slot of it, and stays as written.
function ttSlot( slotName ) {
	if ( slotName == "member" ) { return memberName ; }
	if ( slotName == "routine" ) { return routineName ; }
	if ( slotName == "kind" ) { return routineKind ; }
	if ( slotName == "lock" ) { return lockDoc ; }
	if ( slotName == "scan" ) { return scanDef ; }
	if ( slotName == "kind-routine" ) { return kindRoutine ; }
	if ( slotName == "executors" ) { return executorList ; }
	if ( slotName == "invitees" ) { return inviteeList ; }
	if ( slotName == "open-warnings" ) { return warningText ; }
	if ( slotName == "directives" ) { return directiveText ; }
	if ( slotName == "access" ) { return accessText ; }
	return "{{" slotName "}}" ;
}
BEGIN {
	memberName = ENVIRON["BRIEF_MEMBER"] ;
	warningText = ENVIRON["BRIEF_WARNINGS"] ;
	directiveText = ENVIRON["BRIEF_DIRECTIVES"] ;
	accessText = ENVIRON["BRIEF_ACCESS"] ;
	routineName = ENVIRON["BRIEF_ROUTINE"] ;
	routineKind = ENVIRON["BRIEF_KIND"] ;
	lockDoc = ENVIRON["BRIEF_LOCK"] ;
	scanDef = ENVIRON["BRIEF_SCAN"] ;
	kindRoutine = ENVIRON["BRIEF_KIND_ROUTINE"] ;
	executorList = ENVIRON["BRIEF_EXECUTORS"] ;
	inviteeList = ENVIRON["BRIEF_INVITEES"] ;
	harnessKind = ENVIRON["BRIEF_HARNESS"] ;
}
## A line tagged [own] or [native] is kept, untagged, only for that harness kind; a line tagged [lock], only for a routine that names a lock document, and a line tagged [scan], only for a routine that declares an input scan.
function harnessLine( lineText,    lineTag ) {
	if ( match( lineText, /^\[(own|native|lock|scan)\] / ) == 0 ) { return 1 ; }
	lineTag = substr( lineText, 2, RLENGTH - 3 ) ;
	if ( lineTag == "lock" ) { return lockDoc != "" ; }
	if ( lineTag == "scan" ) { return scanDef != "" ; }
	return lineTag == harnessKind ;
}
/^# Skeleton[ \t]*$/ { inSection = 1 ; next ; }
inSection && /^# / { exit ; }
inSection && /^```/ { if ( inBlock ) { blockDone = 1 ; exit ; } inBlock = 1 ; next ; }
inBlock {
	briefLine = $0 ;
	if ( briefLine == "{{open-warnings}}" ) { print warningText ; next ; }
	if ( briefLine == "{{directives}}" ) { print directiveText ; next ; }
	if ( briefLine == "{{access}}" ) { print accessText ; next ; }
	if ( ! harnessLine( briefLine ) ) { next ; }
	sub( /^\[(own|native|lock|scan)\] /, "", briefLine ) ;
	print ttFillSlots( briefLine, 1 ) ;
}
END { if ( ! blockDone ) { exit 3 ; } ; }
