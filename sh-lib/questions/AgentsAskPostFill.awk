#!/usr/bin/env awk
# Fills the post of one ask from its tool's own template (sh-lib/templates/, one
# `<tool>.post.format.md` per asking tool), as that file's `# Contract` says. Loaded after the
# shared filling:
#   LC_ALL=C awk -f AgentsToolingTemplateFill.awk -f AgentsAskPostFill.awk <template>
# Environment: ASKP_WANT, what is printed --
#   post       the body of the post;
#   closed     the same body without its `How to answer` part, for a post that no longer
#              takes an answer;
#   reactions  the emoji the tooling places under the post, one Slack name per line;
#   block      one other block of the template, filled: ASKP_BLOCK names it `<Section>/<heading>`
# -- ASKP_FORM (the answer form, a heading under `# Answers`), ASKP_OPTIONS (the options as
# given, one per line), ASKP_REVISED (1: the post is the question asked again, changed, so its
# title carries the `# Marks` `## revised` text), ASKP_SKELETON (optional: the path of another
# template whose `# Skeleton` `## post` block is filled in place of the named template's own,
# with `{{kind-title}}` standing for the named template's title line; everything else is still
# the named template's), and ASKP_F_<slot> for every other slot, a `-` in a slot's name
# written `_`.
# A template may name parts of its post: each block under `# Parts` is filled, and is the
# value of the slot of its heading -- in the template's own post, and in a skeleton around it,
# which so shows a part only for a template that has it. A part is filled from the fields as
# the call gave them, never from another part, so a part may carry the name of a field: the
# post then shows the part wherever it shows that field, and another part can still show the
# field as it was given.
# Nothing here knows which templates exist: a template is whatever file is named, and a form
# whatever heading it carries.
# A form may have a block of its own for a post that carries one more field: a heading
# `<form>, with <slot>` beside the form's own, under `# Answers` and under `# Reactions`,
# taken where that slot has a value. So what a post offers follows what it was filled with,
# and the form keeps its one name. A heading may name more than one field, `<form>, with
# <slot> and <slot>`: its block is taken only where every one of them has a value, and of the
# blocks that can be taken the one that names the most fields is.
# The post itself may have such a block too: `post, with <slot>` beside `## post` under
# `# Skeleton`, taken the same way. So a post filled again from what its record keeps is the
# post it was, where that record keeps a field the post of today no longer holds.
# The number marks are fixed here, with the names the verdict reader takes a click by
# (AgentsEscalationVerdict.awk): the keycaps one to ten. An option past the tenth is numbered
# in plain digits and has no emoji.
# Exit 3: the template has no block that is needed. Exit 4: a required slot is empty. Either
# is named on stderr, and nothing is printed.

function ttSlot( slotText,    envName ) {
	if ( slotText in askSlot ) { return askSlot[slotText] ; }
	envName = slotText ;
	gsub( /-/, "_", envName ) ;
	return ENVIRON["ASKP_F_" envName] ;
}

function askFail( failCode, failText ) {
	print "AgentsAskPostFill.awk: " failText > "/dev/stderr" ;
	exit failCode ;
}

function askMark( markNumber ) {
	return ( markNumber <= 10 ? askMarks[markNumber] : markNumber "." ) ;
}

## The block of a form under one section: the one headed `<form>, with <slot>` where the
## template has it and that slot has a value, else the form's own. A heading that names
## several slots, ` and ` between them, is taken where each has a value; of several headings
## that can be taken, the one naming the most slots, and of two that name as many the one
## that sorts first, so the choice never follows the order a template is read in.
function askFormKey( sectionName, formName,    formKey, withHead, slotNames, slotTotal, slotNo, bestKey, bestTotal ) {
	withHead = sectionName SUBSEP formName ", with " ;
	bestKey = sectionName SUBSEP formName ; bestTotal = 0 ;
	for ( formKey in ttHas ) {
		if ( index( formKey, withHead ) != 1 ) { continue ; }
		slotTotal = split( substr( formKey, length( withHead ) + 1 ), slotNames, " and " ) ;
		for ( slotNo = 1 ; slotNo <= slotTotal ; slotNo++ ) {
			if ( ttSlot( slotNames[slotNo] ) == "" ) { break ; }
		}
		if ( slotNo <= slotTotal ) { continue ; }
		if ( slotTotal > bestTotal || ( slotTotal == bestTotal && formKey < bestKey ) ) { bestKey = formKey ; bestTotal = slotTotal ; }
	}
	return bestKey ;
}

BEGIN {
	templatePath = ARGV[1] ; ARGV[1] = "" ;
	wantKind = ENVIRON["ASKP_WANT"] ;
	formHeading = ENVIRON["ASKP_FORM"] ;
	## A skeleton of its own (ASKP_SKELETON): the post block of another template, around what
	## the template named owns -- its title line, its options, its answers, its emoji.
	skeletonPath = ENVIRON["ASKP_SKELETON"] ; skeletonPost = "" ;
	if ( skeletonPath != "" ) {
		if ( ! ttRead( skeletonPath ) || ! ( ( "Skeleton" SUBSEP "post" ) in ttHas ) ) { askFail( 3, "the skeleton template has no `## post` block under `# Skeleton`: " skeletonPath ) ; }
		skeletonPost = ttBlock["Skeleton", "post"] ;
		delete ttHas["Skeleton", "post"] ;
	}
	if ( templatePath == "" || ! ttRead( templatePath ) ) { askFail( 3, "the template could not be read: " templatePath ) ; }
	for ( markNo = 1 ; markNo <= 9 ; markNo++ ) { askMarks[markNo] = markNo "\357\270\217\342\203\243" ; }
	askMarks[10] = "\360\237\224\237" ;
	split( "one two three four five six seven eight nine keycap_ten", askNames, " " ) ;

	if ( wantKind == "block" ) {
		blockName = ENVIRON["ASKP_BLOCK"] ;
		slashAt = index( blockName, "/" ) ;
		blockKey = substr( blockName, 1, slashAt - 1 ) SUBSEP substr( blockName, slashAt + 1 ) ;
		if ( slashAt < 2 || ! ( blockKey in ttHas ) ) { askFail( 3, "the template has no block `" blockName "`: " templatePath ) ; }
		print ttFill( ttBlock[blockKey] ) ;
		exit 0 ;
	}

	## The options as given: an empty line is none, a leading `- ` is the asker's own bullet.
	optionTotal = 0 ; recommendedFlag = 0 ;
	lineTotal = split( ENVIRON["ASKP_OPTIONS"], optionLines, "\n" ) ;
	for ( lineNo = 1 ; lineNo <= lineTotal ; lineNo++ ) {
		if ( optionLines[lineNo] == "" ) { continue ; }
		optionText[++optionTotal] = optionLines[lineNo] ;
		sub( /^- /, "", optionText[optionTotal] ) ;
		if ( index( tolower( optionLines[lineNo] ), "(recommended)" ) ) { recommendedFlag = 1 ; }
	}

	## A form whose emoji are its numbers shows its options numbered.
	reactKey = askFormKey( "Reactions", formHeading ) ;
	numberedFlag = ( ( reactKey in ttHas ) && index( ttBlock[reactKey], "{{numbers}}" ) > 0 ) ;
	numberNames = "" ;
	for ( optionNo = 1 ; optionNo <= optionTotal && optionNo <= 10 ; optionNo++ ) {
		numberNames = numberNames ( optionNo > 1 ? "\n" : "" ) askNames[optionNo] ;
	}

	if ( wantKind == "reactions" ) {
		if ( ! ( reactKey in ttHas ) ) { exit 0 ; }
		askSlot["numbers"] = numberNames ;
		nameTotal = split( ttFill( ttBlock[reactKey] ), nameList, /[ \t\n]+/ ) ;
		for ( nameNo = 1 ; nameNo <= nameTotal ; nameNo++ ) {
			if ( nameList[nameNo] != "" ) { print nameList[nameNo] ; }
		}
		exit 0 ;
	}
	if ( wantKind != "post" && wantKind != "closed" ) { askFail( 3, "ASKP_WANT must be post, closed, reactions or block: " wantKind ) ; }

	postKey = askFormKey( "Skeleton", "post" ) ;
	if ( ! ( postKey in ttHas ) ) { askFail( 3, "the template has no `## post` block under `# Skeleton`: " templatePath ) ; }
	postText = ( skeletonPost != "" ) ? skeletonPost : ttBlock[postKey] ;

	## Each option by the line the template gives its style, only where the post shows options.
	if ( optionTotal > 0 && index( postText, "{{options}}" ) > 0 ) {
		optionKey = "Options" SUBSEP ( numberedFlag ? "numbered" : "plain" ) ;
		if ( ! ( optionKey in ttHas ) ) { askFail( 3, "the template has no `## " ( numberedFlag ? "numbered" : "plain" ) "` block under `# Options`: " templatePath ) ; }
		optionsText = "" ;
		for ( optionNo = 1 ; optionNo <= optionTotal ; optionNo++ ) {
			askSlot["number"] = askMark( optionNo ) ;
			askSlot["option"] = optionText[optionNo] ;
			optionsText = optionsText ( optionNo > 1 ? "\n" : "" ) ttFill( ttBlock[optionKey] ) ;
		}
		delete askSlot["number"] ;
		delete askSlot["option"] ;
		askSlot["options"] = optionsText ;
	}
	else { askSlot["options"] = "" ; }

	## The title mark of a question asked again, changed.
	askSlot["revised"] = "" ;
	if ( ENVIRON["ASKP_REVISED"] == "1" && ( ( "Marks" SUBSEP "revised" ) in ttHas ) ) { askSlot["revised"] = ttFill( ttBlock["Marks", "revised"] ) ; }

	## How to answer, by the form: its own block where an option is marked (recommended) and
	## the template has one for that. A closed post has none, so its group is left out.
	askSlot["how-to-answer"] = "" ;
	if ( wantKind == "post" ) {
		answerKey = "Answers" SUBSEP formHeading ", recommended" ;
		if ( ! recommendedFlag || ! ( answerKey in ttHas ) ) { answerKey = askFormKey( "Answers", formHeading ) ; }
		if ( ! ( answerKey in ttHas ) ) { askFail( 3, "the template has no `## " formHeading "` block under `# Answers`: " templatePath ) ; }
		askSlot["how-to-answer"] = ttFill( ttBlock[answerKey] ) ;
		if ( askSlot["how-to-answer"] == "" ) { askFail( 3, "the `## " formHeading "` block under `# Answers` is empty: " templatePath ) ; }
	}

	## The parts of the template's post, each the value of the slot of its name. All of them
	## are filled before any is set, so none is filled from another, in whatever order they come.
	## A part with a required slot empty has no value: the post's own marks then keep or refuse it.
	for ( partKey in ttHas ) {
		if ( index( partKey, "Parts" SUBSEP ) != 1 ) { continue ; }
		partName = substr( partKey, length( "Parts" SUBSEP ) + 1 ) ;
		partFilled[partName] = ttFill( ttBlock[partKey] ) ;
		if ( ttRequiredEmpty > 0 ) { partFilled[partName] = "" ; partMissing[partName] = ttRequiredName ; }
	}
	for ( partName in partFilled ) { askSlot[partName] = partFilled[partName] ; }

	## Under a skeleton of its own, the title is the first line of the template's own post.
	if ( skeletonPost != "" ) {
		titleLine = ttBlock[postKey] ;
		titleEnd = index( titleLine, "\n" ) ;
		if ( titleEnd > 0 ) { titleLine = substr( titleLine, 1, titleEnd - 1 ) ; }
		askSlot["kind-title"] = ttFill( titleLine ) ;
	}
	postBody = ttFill( postText ) ;
	## A part refused is named by the field it lacks, as the call gave the fields.
	if ( ttRequiredName in partMissing ) { ttRequiredName = partMissing[ttRequiredName] ; }
	if ( ttRequiredEmpty > 0 ) { askFail( 4, "the slot {{" ttRequiredName "}} is required and has no value" ) ; }
	sub( /[ \t\n]+$/, "", postBody ) ;
	print postBody ;
	exit 0 ;
}
