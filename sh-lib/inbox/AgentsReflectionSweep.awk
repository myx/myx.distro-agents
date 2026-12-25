#!/usr/bin/awk -f
##
## AgentsReflectionSweep.awk -- the one pass of the reflection sweep (AgentsTools.ReflectionSweepCutoff.decl.include). Operands: the
## `reflection-*.md` files of the incoming/ folders that are old by the date in their NAME, or have no date in it, none opened until here.
## For each file it reads the `date:` header once and decides, then writes what it decides in the same pass:
##   - a file whose date (the header's, else the name's) is before the cutoff is SWEPT: written to the processed/ folder beside its incoming/
##     with the three headers a discard carries, appended at the end of its frontmatter in this order, `processed-at`, `disposition:
##     discarded`, `discarded-by`, exactly as the mark op (AgentsTools.InternOpInboxToProcessed.exec.include) appends them, and a file with no
##     frontmatter is given a block and the blank line after it, as the mark op gives it. A swept file with no `date:` header is also given
##     one, the date of its name: the lazy heal of a document without a date;
##   - a file with a `date:` header on or after the cutoff is KEPT;
##   - a file with no `date:` header and no date in its name is HEALED in place: given `date: <stamp>`, the day of this run, and kept. It
##     is written beside itself as `<name>.sweep-heal` and the caller moves it over the original.
## One warning for each file given a date, never again for it: the next run finds the header.
##
## -v cutoffDate=<YYYYMMDD>   a date before it is old
## -v stampText=<text>        the `processed-at` value, and the `date:` of a healed file: `<YYYY-MM-DD> 00:00 +0000`, THE SAME ALL DAY so that two rigs
##                        sweeping one shared store write the same bytes for the same file
## -v reasonText=<text>       the `discarded-by` value
##
## Prints, a tab between the fields:  swept <source> <target>  |  healed <source> <temp>  |  kept <source> <date>  |  warn <source> <text>  |
##   count <member> <swept> <kept>. An empty file has no first line, so awk never sees it: it stays in incoming/ and the caller counts it
##   as not seen.
##
## Every closing brace after a statement on its line is preceded by a `;` (magic-developer's reference/shell.md axiom).
##

## YYYYMMDD of a `date:` value in the team form (`2026-10-06 09:30 +0000`) or the name form (`20261006T0930Z`); empty where it is neither.
function normDate( dateValue,    dateText ) {
	dateText = substr( dateValue, 1, 10 ) ;
	if ( dateText ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/ ) { return substr( dateText, 1, 4 ) substr( dateText, 6, 2 ) substr( dateText, 9, 2 ) ; }
	dateText = substr( dateValue, 1, 8 ) ;
	if ( dateText ~ /^[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]$/ ) { return dateText ; }
	return "" ;
}

## The `date:` header value a reflection's NAME gives, in the team form; empty where the name has no date.
function nameHeader( fileName,    dateText, timeText ) {
	dateText = substr( fileName, 12, 8 ) ;
	if ( dateText ~ /^[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]$/ && substr( fileName, 20, 1 ) == "T" ) {
		timeText = substr( fileName, 21, 4 ) ;
		if ( timeText !~ /^[0-9][0-9][0-9][0-9]$/ ) { timeText = "0000" ; }
		return substr( dateText, 1, 4 ) "-" substr( dateText, 5, 2 ) "-" substr( dateText, 7, 2 ) " " substr( timeText, 1, 2 ) ":" substr( timeText, 3, 2 ) " +0000" ;
	}
	dateText = substr( fileName, 12, 10 ) ;
	if ( dateText ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/ ) { return dateText " 00:00 +0000" ; }
	return "" ;
}

function hasKey( headerKey,    lineIndex ) {
	for ( lineIndex = 2 ; lineIndex < fenceClose ; lineIndex++ ) { if ( index( lineList[lineIndex], headerKey ":" ) == 1 ) { return 1 ; } ; }
	return 0 ;
}

function memberOfPath( filePath,    memberText ) {
	memberText = filePath ;
	sub( /\/incoming\/[^\/]*$/, "", memberText ) ;
	sub( /^.*\//, "", memberText ) ;
	return memberText ;
}

## The file as it is, with the lines in addList[1..addCount] appended at the end of its frontmatter, as the mark op does.
function emitFile( targetPath,    lineIndex ) {
	if ( fenceClose > 0 ) {
		for ( lineIndex = 1 ; lineIndex < fenceClose ; lineIndex++ ) { print lineList[lineIndex] > targetPath ; }
		for ( lineIndex = 1 ; lineIndex <= addCount ; lineIndex++ ) { print addList[lineIndex] > targetPath ; }
		for ( lineIndex = fenceClose ; lineIndex <= lineCount ; lineIndex++ ) { print lineList[lineIndex] > targetPath ; }
	} else {
		print "---" > targetPath ;
		for ( lineIndex = 1 ; lineIndex <= addCount ; lineIndex++ ) { print addList[lineIndex] > targetPath ; }
		print "---" > targetPath ;
		print "" > targetPath ;
		for ( lineIndex = 1 ; lineIndex <= lineCount ; lineIndex++ ) { print lineList[lineIndex] > targetPath ; }
	}
	close( targetPath ) ;
}

function finishFile(    lineIndex, dateValue, headerDate, hdrKey, fileName, targetPath, sweepMember, nameHeaderText, nameDate, isOld, giveDate ) {
	if ( curFile == "" ) { return ; }
	sweepMember = memberOfPath( curFile ) ;
	if ( ! ( sweepMember in seenMember ) ) { seenMember[sweepMember] = 1 ; orderList[++orderCount] = sweepMember ; }
	fenceClose = 0 ;
	if ( lineList[1] == "---" ) {
		for ( lineIndex = 2 ; lineIndex <= lineCount ; lineIndex++ ) { if ( lineList[lineIndex] == "---" ) { fenceClose = lineIndex ; break ; } ; }
	}
	headerDate = "" ; hdrKey = 0 ;
	for ( lineIndex = 2 ; lineIndex < fenceClose ; lineIndex++ ) {
		if ( index( lineList[lineIndex], "date:" ) == 1 ) {
			hdrKey = 1 ;
			dateValue = substr( lineList[lineIndex], 6 ) ;
			sub( /^[ \t]+/, "", dateValue ) ;
			headerDate = normDate( dateValue ) ;
			break ;
		}
	}
	fileName = curFile ;
	sub( /^.*\//, "", fileName ) ;
	nameHeaderText = nameHeader( fileName ) ;
	nameDate = normDate( nameHeaderText ) ;
	giveDate = "" ;
	if ( headerDate != "" ) {
		isOld = ( headerDate < cutoffDate ) ;
	} else if ( nameDate != "" ) {
		isOld = ( nameDate < cutoffDate ) ;
		if ( hdrKey ) {
			print "warn\t" curFile "\ta date: header it cannot read; the date of its name is used" ;
		} else if ( isOld ) {
			giveDate = nameHeaderText ;
			print "warn\t" curFile "\tno date: header; written from the date of its name: " nameHeaderText ;
		}
	} else {
		isOld = 0 ;
		if ( hdrKey ) {
			print "warn\t" curFile "\ta date: header it cannot read and no date in its name; kept" ;
		} else {
			giveDate = stampText ;
			print "warn\t" curFile "\tno date: header and no date in its name; written as the day of this sweep: " stampText ;
		}
	}
	if ( ! isOld ) {
		keptCount[sweepMember]++ ;
		if ( giveDate != "" ) {
			addCount = 0 ;
			addList[++addCount] = "date: " giveDate ;
			emitFile( curFile ".sweep-heal" ) ;
			print "healed\t" curFile "\t" curFile ".sweep-heal" ;
		}
		print "kept\t" curFile "\t" ( headerDate != "" ? headerDate : ( nameDate != "" ? nameDate : substr( stampText, 1, 10 ) ) ) ;
		return ;
	}
	targetPath = curFile ;
	sub( /\/incoming\/[^\/]*$/, "/processed/" fileName, targetPath ) ;
	addCount = 0 ;
	if ( ! hasKey( "processed-at" ) ) { addList[++addCount] = "processed-at: " stampText ; }
	if ( ! hasKey( "disposition" ) ) { addList[++addCount] = "disposition: discarded" ; }
	if ( ! hasKey( "discarded-by" ) ) { addList[++addCount] = "discarded-by: " reasonText ; }
	if ( giveDate != "" ) { addList[++addCount] = "date: " giveDate ; }
	emitFile( targetPath ) ;
	sweptCount[sweepMember]++ ;
	print "swept\t" curFile "\t" targetPath ;
}

FNR == 1 {
	finishFile() ;
	curFile = FILENAME ;
	lineCount = 0 ;
}

{
	lineList[++lineCount] = $0 ;
}

END {
	finishFile() ;
	for ( lineIndex = 1 ; lineIndex <= orderCount ; lineIndex++ ) { print "count\t" orderList[lineIndex] "\t" ( sweptCount[orderList[lineIndex]] + 0 ) "\t" ( keptCount[orderList[lineIndex]] + 0 ) ; }
}
