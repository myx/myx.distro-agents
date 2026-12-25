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
function ttRead( templateFile,    templateLine, templateSection, templateHeading, inBlock, templateKey, lineCount, templateGot ) {
	templateSection = "" ; templateHeading = "" ; inBlock = 0 ; templateKey = "" ; lineCount = 0 ;
	while ( ( templateGot = ( getline templateLine < templateFile ) ) > 0 ) {
		if ( ! inBlock && templateLine ~ /^# / ) { templateSection = substr( templateLine, 3 ) ; sub( /[ \t]+$/, "", templateSection ) ; templateHeading = "" ; continue ; }
		if ( ! inBlock && templateLine ~ /^## / ) { templateHeading = substr( templateLine, 4 ) ; sub( /[ \t]+$/, "", templateHeading ) ; continue ; }
		if ( templateHeading == "" ) { continue ; }
		if ( templateLine ~ /^```/ ) {
			inBlock = ! inBlock ;
			if ( ! inBlock ) { templateHeading = "" ; continue ; }
			templateKey = templateSection SUBSEP templateHeading ;
			ttHas[templateKey] = 1 ; ttBlock[templateKey] = "" ; lineCount = 0 ;
			continue ;
		}
		if ( inBlock ) { ttBlock[templateKey] = ( lineCount++ ? ttBlock[templateKey] "\n" : "" ) templateLine ; }
	}
	close( templateFile ) ;
	return ( templateGot == 0 ) ;
}

## How many backticks a template's own text holds: what opens and closes its code spans.
function ttTickCount( templateText ) {
	return gsub( /`/, "`", templateText ) ;
}

## The slots of a text replaced by position, never gsub, so & and \ in a value pass through.
## Sets ttSlotsEmpty for this text. An empty slot reads as nothing, never a placeholder;
## outside a group it is required: counted in ttRequiredEmpty, the first one named in
## ttRequiredName. A value is given as it is and is never escaped here: while ttSlot( name )
## runs, ttInCode says whether that slot stands inside a code span of the template (an odd
## count of the template's own backticks before it, ttTicks, which ttFill starts at 0), so
## the program that renders for a medium can escape the value for where it lands.
function ttFillSlots( templateText, templateOutside,    templateDone, templateRest, openAt, closeAt, templateName, templateValue ) {
	templateDone = "" ; templateRest = templateText ; ttSlotsEmpty = 0 ;
	while ( ( openAt = index( templateRest, "{{" ) ) > 0 ) {
		closeAt = index( substr( templateRest, openAt + 2 ), "}}" ) ;
		if ( closeAt == 0 ) { break ; }
		templateName = substr( templateRest, openAt + 2, closeAt - 1 ) ;
		ttTicks += ttTickCount( substr( templateRest, 1, openAt - 1 ) ) ;
		ttInCode = ttTicks % 2 ;
		templateValue = ttSlot( templateName ) ;
		ttInCode = 0 ;
		if ( templateValue == "" ) {
			ttSlotsEmpty++ ;
			if ( templateOutside && ! ttRequiredEmpty++ ) { ttRequiredName = templateName ; }
		}
		templateDone = templateDone substr( templateRest, 1, openAt - 1 ) templateValue ;
		templateRest = substr( templateRest, openAt + closeAt + 3 ) ;
	}
	ttTicks += ttTickCount( templateRest ) ;
	return templateDone templateRest ;
}

## A block filled: `[[ … ]]` kept only when every slot in it has a value. A value is never
## read again for marks, so a `{{` or a `[[` in it passes through as written. The backticks
## of a group that is left out are not counted: its code spans are not in the text.
function ttFill( templateText,    templateDone, templateRest, openAt, closeAt, templateInner, ticksBefore ) {
	templateDone = "" ; templateRest = templateText ; ttRequiredEmpty = 0 ; ttRequiredName = "" ; ttTicks = 0 ;
	while ( ( openAt = index( templateRest, "[[" ) ) > 0 ) {
		closeAt = index( substr( templateRest, openAt + 2 ), "]]" ) ;
		if ( closeAt == 0 ) { break ; }
		templateDone = templateDone ttFillSlots( substr( templateRest, 1, openAt - 1 ), 1 ) ;
		ticksBefore = ttTicks ;
		templateInner = ttFillSlots( substr( templateRest, openAt + 2, closeAt - 1 ), 0 ) ;
		if ( ttSlotsEmpty == 0 ) { templateDone = templateDone templateInner ; }
		else { ttTicks = ticksBefore ; }
		templateRest = substr( templateRest, openAt + closeAt + 3 ) ;
	}
	return templateDone ttFillSlots( templateRest, 1 ) ;
}
