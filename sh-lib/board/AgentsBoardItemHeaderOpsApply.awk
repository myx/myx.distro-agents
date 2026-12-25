#!/usr/bin/awk -f
##
## AgentsBoardItemHeaderOpsApply.awk -- applies a set of upsert/append/remove
## header operations to a board-item body's frontmatter, for
## DistroAgentsTools.fn.sh's --intern-op-board-upsert-move-edit op
## (myx.distro-agents/sh-lib/board/AgentsTools.InternOpBoardUpsertMoveEdit.exec.include),
## externalized per this package's own externalize-awk/py convention (see
## AgentsBoardItemFrontmatterPrint.awk's own header comment for that name).
##
## Main input: the body on stdin (frontmatter delimited by two literal
## `---` lines, same shape AgentsBoardItemFrontmatterPrint.awk reads).
## `-v opsFile=<path>`: a tab-separated `opType<TAB>opName<TAB>opValue` file,
## one header operation per line, in application order -- opType is one of
## upsert/append/remove/default. Repeat upserts/removes on the same field: last
## wins. Repeat appends on the same field: cumulative, joined into one
## `a, b, c`-shaped comma-separated list value, in order (no brackets --
## a single-value list is just the bare value). `default` sets a field only
## where nothing else gives it a value: never over an upsert/append/remove
## of the same field, in either order, and never over the field already in
## the body's own frontmatter (an empty `name:` line counts as given). It is
## how the tooling stamps required headers without overwriting the caller's.
## A field with no operations targeting it, and every non-frontmatter body
## line, passes through unchanged. Fields this awk adds are printed in the
## order their operations first appeared. Prints the resulting body to stdout.
##
## Every closing `}` below is preceded by a `;` (magic-developer's
## reference/shell.md axiom: some AWK builds reject the missing-semicolon
## form as a hard parse error).
##
BEGIN {
	opsCount = 0 ;
	while ( (getline opsLine < opsFile) > 0 ) {
		split(opsLine, opsParts, "\t") ;
		opsCount++ ;
		opType[opsCount] = opsParts[1] ; opName[opsCount] = opsParts[2] ; opValue[opsCount] = opsParts[3] ;
	} ;
	close(opsFile) ;
	nOrder = 0 ;
	for (opsAt = 1 ; opsAt <= opsCount ; opsAt++) {
		opsName = opName[opsAt] ;
		if (!(opsName in orderSeen)) { orderSeen[opsName] = 1 ; nOrder++ ; orderName[nOrder] = opsName ; } ;
		if (opType[opsAt] == "remove") {
			finalAction[opsName] = "remove" ; listCount[opsName] = 0 ;
		} else if (opType[opsAt] == "upsert") {
			finalAction[opsName] = "set" ; finalValue[opsName] = opValue[opsAt] ; listCount[opsName] = 0 ;
		} else if (opType[opsAt] == "append") {
			if (finalAction[opsName] == "default") { listCount[opsName] = 0 ; } ;
			finalAction[opsName] = "set" ;
			listCount[opsName]++ ;
			pendingList[opsName SUBSEP listCount[opsName]] = opValue[opsAt] ;
		} else if (opType[opsAt] == "default") {
			if (!(opsName in finalAction)) { finalAction[opsName] = "default" ; finalValue[opsName] = opValue[opsAt] ; listCount[opsName] = 0 ; } ;
		} ;
	} ;
	for (opsName in finalAction) {
		if (finalAction[opsName] == "set" && listCount[opsName] > 0) {
			opsValue = "" ;
			for (opsKey = 1 ; opsKey <= listCount[opsName] ; opsKey++) { opsValue = (opsValue == "" ? pendingList[opsName SUBSEP opsKey] : opsValue ", " pendingList[opsName SUBSEP opsKey]) ; } ;
			finalValue[opsName] = opsValue ;
		} ;
	} ;
	opsFront = 0 ; opsClosed = 0 ;
} ;
NR == 1 && $0 != "---" && opsCount > 0 {
	print "---" ;
	for (opsKey = 1 ; opsKey <= nOrder ; opsKey++) {
		opsName = orderName[opsKey] ;
		if (finalAction[opsName] == "set" || finalAction[opsName] == "default") { print opsName ": " finalValue[opsName] ; opsSeen[opsName] = 1 ; } ;
	} ;
	print "---" ;
	print "" ;
	opsClosed = 1 ;
} ;
$0 == "---" && opsClosed == 0 {
	if (opsFront == 0) { opsFront = 1 ; print ; next ; } ;
	for (opsKey = 1 ; opsKey <= nOrder ; opsKey++) {
		opsName = orderName[opsKey] ;
		if (!opsSeen[opsName] && (finalAction[opsName] == "set" || finalAction[opsName] == "default")) { print opsName ": " finalValue[opsName] ; opsSeen[opsName] = 1 ; } ;
	} ;
	opsFront = 0 ; opsClosed = 1 ; print ; next ;
} ;
opsFront == 1 {
	for (opsKey = 1 ; opsKey <= nOrder ; opsKey++) {
		opsName = orderName[opsKey] ;
		## A default field counts as given by the bare `name:` form too.
		if ($0 ~ "^" opsName ": " || (finalAction[opsName] == "default" && $0 == opsName ":")) {
			opsSeen[opsName] = 1 ;
			if (finalAction[opsName] == "set") { print opsName ": " finalValue[opsName] ; }
			else if (finalAction[opsName] == "default") { print ; } ;
			next ;
		} ;
	} ;
	print ; next ;
} ;
{ print ; }
END {
	if (opsCount > 0 && opsClosed == 0) {
		printf("⛔ ERROR: AgentsBoardItemHeaderOpsApply.awk: %d header operation(s) requested, but this body has no complete `---` frontmatter block (opened=%d, closed=%d) -- the operations were NOT applied. Failing rather than passing the body through unchanged, which would report success having written nothing.\n", opsCount, opsFront, opsClosed) > "/dev/stderr" ;
		exit 1 ;
	} ;
} ;
