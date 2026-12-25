#!/usr/bin/env awk
# The shared filling of a tooling template (sh-lib/templates/, AgentsTools.ToolingTemplate.decl.include):
# a template's blocks read by section and heading, and a block filled by its marks, `{{slot}}`
# and `[[ kept only when every slot in it has a value ]]` -- the marks and the rule
# AgentsEventTrackPostFill.awk fills its own lines by. Functions only: loaded with -f ahead of
# the program that composes one message, which defines ttSlot( name ), the value of a slot.
# A group may span lines here, so a heading goes or stays with the field under it.

## Reads a template: under each `# Section`, the first fenced block of each `## heading`, kept
## whole in ttBlock[section, heading], its lines joined by a line break; ttHas says it is
## there. A line inside a fence is never a heading. Returns 1 when the file was read.
function ttRead( ToolingTemplateFillFile,    ToolingTemplateFillLine, ToolingTemplateFillSection, ToolingTemplateFillHeading, inBlock, ToolingTemplateFillKey, lineCount, ToolingTemplateFillGot ) {
	ToolingTemplateFillSection = "" ; ToolingTemplateFillHeading = "" ; inBlock = 0 ; ToolingTemplateFillKey = "" ; lineCount = 0 ;
	while ( ( ToolingTemplateFillGot = ( getline ToolingTemplateFillLine < ToolingTemplateFillFile ) ) > 0 ) {
		if ( ! inBlock && ToolingTemplateFillLine ~ /^# / ) { ToolingTemplateFillSection = substr( ToolingTemplateFillLine, 3 ) ; sub( /[ \t]+$/, "", ToolingTemplateFillSection ) ; ToolingTemplateFillHeading = "" ; continue ; }
		if ( ! inBlock && ToolingTemplateFillLine ~ /^## / ) { ToolingTemplateFillHeading = substr( ToolingTemplateFillLine, 4 ) ; sub( /[ \t]+$/, "", ToolingTemplateFillHeading ) ; continue ; }
		if ( ToolingTemplateFillHeading == "" ) { continue ; }
		if ( ToolingTemplateFillLine ~ /^```/ ) {
			inBlock = ! inBlock ;
			if ( ! inBlock ) { ToolingTemplateFillHeading = "" ; continue ; }
			ToolingTemplateFillKey = ToolingTemplateFillSection SUBSEP ToolingTemplateFillHeading ;
			ttHas[ToolingTemplateFillKey] = 1 ; ttBlock[ToolingTemplateFillKey] = "" ; lineCount = 0 ;
			continue ;
		}
		if ( inBlock ) { ttBlock[ToolingTemplateFillKey] = ( lineCount++ ? ttBlock[ToolingTemplateFillKey] "\n" : "" ) ToolingTemplateFillLine ; }
	}
	close( ToolingTemplateFillFile ) ;
	return ( ToolingTemplateFillGot == 0 ) ;
}

## How many backticks a template's own text holds: what opens and closes its code spans.
function ttTickCount( ToolingTemplateFillText ) {
	return gsub( /`/, "`", ToolingTemplateFillText ) ;
}

## The slots of a text replaced by position, never gsub, so & and \ in a value pass through.
## Sets ttSlotsEmpty for this text. An empty slot reads as nothing, never a placeholder;
## outside a group it is required: counted in ttRequiredEmpty, the first one named in
## ttRequiredName. A value is given as it is and is never escaped here: while ttSlot( name )
## runs, ttInCode says whether that slot stands inside a code span of the template (an odd
## count of the template's own backticks before it, ttTicks, which ttFill starts at 0), so
## the program that renders for a medium can escape the value for where it lands.
function ttFillSlots( ToolingTemplateFillText, ToolingTemplateFillOutside,    ToolingTemplateFillDone, ToolingTemplateFillRest, openAt, closeAt, ToolingTemplateFillName, ToolingTemplateFillValue ) {
	ToolingTemplateFillDone = "" ; ToolingTemplateFillRest = ToolingTemplateFillText ; ttSlotsEmpty = 0 ;
	while ( ( openAt = index( ToolingTemplateFillRest, "{{" ) ) > 0 ) {
		closeAt = index( substr( ToolingTemplateFillRest, openAt + 2 ), "}}" ) ;
		if ( closeAt == 0 ) { break ; }
		ToolingTemplateFillName = substr( ToolingTemplateFillRest, openAt + 2, closeAt - 1 ) ;
		ttTicks += ttTickCount( substr( ToolingTemplateFillRest, 1, openAt - 1 ) ) ;
		ttInCode = ttTicks % 2 ;
		ToolingTemplateFillValue = ttSlot( ToolingTemplateFillName ) ;
		ttInCode = 0 ;
		if ( ToolingTemplateFillValue == "" ) {
			ttSlotsEmpty++ ;
			if ( ToolingTemplateFillOutside && ! ttRequiredEmpty++ ) { ttRequiredName = ToolingTemplateFillName ; }
		}
		ToolingTemplateFillDone = ToolingTemplateFillDone substr( ToolingTemplateFillRest, 1, openAt - 1 ) ToolingTemplateFillValue ;
		ToolingTemplateFillRest = substr( ToolingTemplateFillRest, openAt + closeAt + 3 ) ;
	}
	ttTicks += ttTickCount( ToolingTemplateFillRest ) ;
	return ToolingTemplateFillDone ToolingTemplateFillRest ;
}

## A block filled: `[[ … ]]` kept only when every slot in it has a value. A value is never
## read again for marks, so a `{{` or a `[[` in it passes through as written. The backticks
## of a group that is left out are not counted: its code spans are not in the text.
function ttFill( ToolingTemplateFillText,    ToolingTemplateFillDone, ToolingTemplateFillRest, openAt, closeAt, ToolingTemplateFillInner, ticksBefore ) {
	ToolingTemplateFillDone = "" ; ToolingTemplateFillRest = ToolingTemplateFillText ; ttRequiredEmpty = 0 ; ttRequiredName = "" ; ttTicks = 0 ;
	while ( ( openAt = index( ToolingTemplateFillRest, "[[" ) ) > 0 ) {
		closeAt = index( substr( ToolingTemplateFillRest, openAt + 2 ), "]]" ) ;
		if ( closeAt == 0 ) { break ; }
		ToolingTemplateFillDone = ToolingTemplateFillDone ttFillSlots( substr( ToolingTemplateFillRest, 1, openAt - 1 ), 1 ) ;
		ticksBefore = ttTicks ;
		ToolingTemplateFillInner = ttFillSlots( substr( ToolingTemplateFillRest, openAt + 2, closeAt - 1 ), 0 ) ;
		if ( ttSlotsEmpty == 0 ) { ToolingTemplateFillDone = ToolingTemplateFillDone ToolingTemplateFillInner ; }
		else { ttTicks = ticksBefore ; }
		ToolingTemplateFillRest = substr( ToolingTemplateFillRest, openAt + closeAt + 3 ) ;
	}
	return ToolingTemplateFillDone ttFillSlots( ToolingTemplateFillRest, 1 ) ;
}
