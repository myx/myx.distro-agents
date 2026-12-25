#!/usr/bin/awk -f
##
## AgentsManagerConfigLabels.awk -- gives each row of the settings digest what the one
## declaration says of it, its label and, in full, its description and whether it can be
## changed: for AgentsToolsManagerConfigLabelled (AgentsTools.ManagerSettings.decl.include). On
## standard input, in this order: the rows of the declaration (THE LABELS there, which says
## what a row is), one line that holds the byte \034 alone, and the rows of a subject as the
## digest made them, a TAB between their fields: its `subject` row and its `line` rows. A
## line has six fields, or eleven where it is a changeable setting's: the six, then where its
## value comes from, what it takes, its kind, its scope and the file it is saved in.
##
##   -v capitals=<words>   the words of a key that stand whole in capitals in a label made of
##       the key's own words, parted by blanks (agentsManagerConfigLabelCapitals).
##   -v full=1             each line in full, fifteen fields: its six, its label, then its
##       description, whether it can be changed, its kind, its scope, where its value comes
##       from, what it takes, where it is saved, and which of the two it belongs to,
##       `settings` or `configuration`, as its row of the declaration says. A line that
##       cannot be changed reads `no` where it says so, with the reason after a colon where
##       it belongs to the configuration, and `-` in the five fields after it. And one
##       `group` row ahead of the lines of each group of a subject: the subject, the group
##       as its lines carry it, how many lines it has, and its label, that of the row of
##       the declaration that has that group and no key.
##   -v deployed=<words>   that reason: why no line of the configuration is changed here.
##   -v earlier=<subjects>   the subjects whose changeable lines keep, without full, the form
##       they had first: where the value comes from and what it takes ahead of the label.
##
## Without full a row gets one more field at its end, its label. The label and the
## description are those of the first row of the declaration that fits, their blanks written
## `_` as every field of a row has them, and `-` where no row fits. Nothing else of a row is
## changed: no key, no state, no value.
##

BEGIN {
	FS = "\t" ; OFS = "\t"
	labelDeclaring = 1 ; labelRows = 0
	labelCount = split( labelCapitals, labelCapital, " " )
	for ( labelAt = 1 ; labelAt <= labelCount ; labelAt++ ) inCapitals[labelCapital[labelAt]] = 1
	labelCount = split( labelEarlier, labelCapital, " " )
	for ( labelAt = 1 ; labelAt <= labelCount ; labelAt++ ) earlierForm[labelCapital[labelAt]] = 1
}

labelDeclaring {
	if ( $0 == "\034" ) { labelDeclaring = 0 ; next ; }
	labelCount = split( $0, labelPart, "|" )
	if ( labelCount < 4 || labelPart[1] == "" || labelPart[4] == "" ) next
	labelRows++
	rowSubject[labelRows] = labelPart[1] ; rowGroup[labelRows] = labelPart[2] ; rowKey[labelRows] = labelPart[3] ; rowLabel[labelRows] = labelPart[4]
	rowBelongs[labelRows] = ( labelCount >= 5 ) ? labelPart[5] : "" ; rowDescription[labelRows] = ( labelCount >= 6 ) ? labelPart[6] : ""
	next
}

$1 == "subject" {
	if ( labelFull ) flushGroup()
	labelAt = rowOf( $2, "", "", 1 )
	print $0, ( labelAt ? labelWorded( rowLabel[labelAt], "" ) : "-" )
	next
}

$1 == "line" {
	labelAt = rowOf( $2, $3, $4, 0 )
	labelText = labelAt ? labelWorded( rowLabel[labelAt], $4 ) : "-"
	labelBase = $1 OFS $2 OFS $3 OFS $4 OFS $5 OFS $6
	if ( !labelFull ) {
		if ( NF >= 11 && ( $2 in earlierForm ) ) print labelBase, $7, $8, labelText
		else print labelBase, labelText
		next
	}
	labelDescription = labelAt ? labelWorded( rowDescription[labelAt], $4 ) : "-"
	labelBelongs = ( labelAt && rowBelongs[labelAt] != "" ) ? rowBelongs[labelAt] : "-"
	## A KEY OF A SCOPE IS NOT CHANGED FROM THE CONSOLE: the declaration carries the form of its line
	## (it belongs to the settings, and the Scope Settings changes it), and the LINE itself is one of
	## the configuration -- read here, changed by the scope's own operations.
	if ( $2 == "scopes" ) labelBelongs = "configuration"
	## a line of the configuration that has the fields of a changeable one keeps them, and is not changed here either
	if ( NF >= 11 ) {
		labelReason = ( labelBelongs == "configuration" ) ? labelDeployed : ""
		gsub( /[ \t]+/, "_", labelReason )
		labelHeld = labelBase OFS labelText OFS labelDescription OFS ( ( labelBelongs == "configuration" ) ? "no:" labelReason : "yes" ) OFS $9 OFS $10 OFS $7 OFS $8 OFS $11 OFS labelBelongs
	}
	else {
		labelReason = ( labelBelongs == "configuration" ) ? labelDeployed : ""
		gsub( /[ \t]+/, "_", labelReason )
		labelHeld = labelBase OFS labelText OFS labelDescription OFS ( ( labelReason == "" ) ? "no" : "no:" labelReason ) OFS "-" OFS "-" OFS "-" OFS "-" OFS "-" OFS labelBelongs
	}
	## The lines of a group are kept until its last, so that its row can count them.
	if ( groupHas && ( $2 != groupSubject || $3 != groupName ) ) flushGroup()
	if ( !groupHas ) { groupHas = 1 ; groupSubject = $2 ; groupName = $3 ; groupCount = 0 ; }
	groupRows[++groupCount] = labelHeld
	next
}

END { if ( labelFull ) flushGroup() ; }

## The row of a group and then its lines, as they were kept.
function flushGroup(    labelAt, labelNumber ) {
	if ( !groupHas ) return
	labelAt = groupOf( groupSubject, groupName )
	print "group", groupSubject, groupName, groupCount, ( labelAt ? labelWorded( rowLabel[labelAt], groupName ) : "-" )
	for ( labelNumber = 1 ; labelNumber <= groupCount ; labelNumber++ ) print groupRows[labelNumber]
	groupHas = 0
}

## The row of the declaration for a group of a subject: the first that has a group that
## fits and no key, 0 where none does.
function groupOf( labelSubject, labelGroup,    labelAt ) {
	for ( labelAt = 1 ; labelAt <= labelRows ; labelAt++ ) if ( rowSubject[labelAt] == labelSubject && rowKey[labelAt] == "" && rowGroup[labelAt] != "" && labelFits( rowGroup[labelAt], labelGroup ) ) return labelAt
	return 0
}

{ print ; }

## Whether a word of a row of the declaration fits a word of a line: `*` fits any, a word
## that ends with `*` every word that begins so, any other word itself alone.
function labelFits( labelPattern, labelText2 ) {
	if ( labelPattern == "*" ) return 1
	if ( substr( labelPattern, length( labelPattern ) ) == "*" ) return ( index( labelText2, substr( labelPattern, 1, length( labelPattern ) - 1 ) ) == 1 )
	return ( labelPattern == labelText2 )
}

## The words of a key, capitalised, a blank between them: what stands between its `_` and
## `-`, the first letter of each a capital and the rest small, a word of the capitals whole
## in capitals. A key of one word gets `Setting` after it: no label is one word.
function wordsOf( labelKey,    labelCount, labelWord, labelAt, labelText2, labelMade ) {
	labelCount = split( labelKey, labelWord, /[_-]+/ ) ; labelText2 = "" ; labelMade = 0
	for ( labelAt = 1 ; labelAt <= labelCount ; labelAt++ ) {
		if ( labelWord[labelAt] == "" ) continue
		labelMade++
		labelText2 = labelText2 ( labelText2 == "" ? "" : " " ) ( ( toupper( labelWord[labelAt] ) in inCapitals ) ? toupper( labelWord[labelAt] ) : toupper( substr( labelWord[labelAt], 1, 1 ) ) tolower( substr( labelWord[labelAt], 2 ) ) )
	}
	return ( labelMade == 1 ) ? labelText2 " Setting" : labelText2
}

## A text with the first of a mark in it replaced, whatever the replacement holds.
function labelPut( labelText2, labelMark, labelWith,    labelAt ) {
	labelAt = index( labelText2, labelMark )
	return ( labelAt == 0 ) ? labelText2 : substr( labelText2, 1, labelAt - 1 ) labelWith substr( labelText2, labelAt + length( labelMark ) )
}

## A text of a row of the declaration as a field of a row of the digest: what it says of the
## key put in, its blanks written `_`, and `-` where it is empty.
function labelWorded( labelText2, labelKey ) {
	labelText2 = labelPut( labelPut( labelText2, "{words}", wordsOf( labelKey ) ), "{name}", labelKey )
	gsub( /[ \t]+/, "_", labelText2 )
	return ( labelText2 == "" ) ? "-" : labelText2
}

## The row of the declaration for a subject itself (own is 1) or for one of its lines: the
## first that fits, 0 where none does. A row with no group and no key is the subject's own,
## and no line's.
function rowOf( labelSubject, labelGroup, labelKey, labelOwn,    labelAt ) {
	for ( labelAt = 1 ; labelAt <= labelRows ; labelAt++ ) {
		if ( rowSubject[labelAt] != labelSubject ) continue
		if ( rowGroup[labelAt] == "" && rowKey[labelAt] == "" ) { if ( !labelOwn ) continue ; }
		else if ( labelOwn || !labelFits( rowGroup[labelAt], labelGroup ) || !labelFits( rowKey[labelAt], labelKey ) ) continue
		return labelAt
	}
	return 0
}
