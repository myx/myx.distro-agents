#!/usr/bin/env awk

##
## AgentsDocTypeCheck.awk -- the rule sets of the team-data type kinds (`board-item.task`, `inbox-item.note`,
## `audit-item.transcript`, ...) of the one validator: one reader of a type contract, and a document read against it.
## The contract is the rule set. This file reads the contract's own Keys table (which key is required, which value
## form each key has), its unmarked Rules (the marked [store] and [judged] ones need more than a file, or a reader), and
## reads the document with them. No rule is written in this file for a kind.
##
## Run by AgentsToolsDocValidateType (AgentsTools.InternDocValidate.decl.include):
##   DOC_NAME=<the document's file name, empty for stdin> LC_ALL=C awk -f AgentsDocTypeCheck.awk <contract> <document>
## Prints tab-separated records, `ROW <line> <rule> <text>`, in the order of the contract. A rule here has a base name
## (contract-key, contract-form, ...); whether its row refuses or reports is the include's table, per rule and site.
##
## The rules:
##   contract-frontmatter    the document has no frontmatter block
##   contract-key            a key the contract requires is absent or empty
##   contract-form           a key's value is not in its value form
##   contract-duplicate-key  a key that stands twice in the frontmatter (the row names the key and both lines)
##   contract-unknown-key    a key the contract does not name
##   contract-type           `type` is not the type word of the file name
##   contract-pair           two keys that appear together do not
##   contract-references     a `references` that names a board item where the contract forbids it
##   contract-body           the body table has the wrong number of columns, or a row's column holds a wrong value
##   contract-filename       the file name does not carry what the frontmatter gives
##   contract-rule-unread    the contract has an unmarked rule this reader does not know
##

function trimText(textIn,   textOut) {
	textOut = textIn ; sub(/^[ \t]+/, "", textOut) ; sub(/[ \t]+$/, "", textOut) ;
	return textOut ;
}

## A row is its line, its rule, its text and, apart, the value it is about: a fault is its rule and its text, so the
## same fault stays the same fault when its value changes (the write gate holds a fault by those two).
function emitRow(lineNo, ruleName, rowText, detailText) {
	printf "ROW\t%d\t%s\t%s\t%s\n", lineNo, ruleName, rowText, detailText ;
}

## The number a word or digits name, 0 where neither.
function countOf(wordIn,   wordLow) {
	wordLow = tolower(wordIn) ;
	if (wordLow ~ /^[0-9]+$/) return wordLow + 0 ;
	if (wordLow == "two") return 2 ; if (wordLow == "three") return 3 ; if (wordLow == "four") return 4 ;
	if (wordLow == "five") return 5 ; if (wordLow == "six") return 6 ; if (wordLow == "seven") return 7 ;
	if (wordLow == "eight") return 8 ; if (wordLow == "nine") return 9 ; if (wordLow == "ten") return 10 ;
	return 0 ;
}

## Whether a comma-separated list holds only things of one shape (a regular expression): "" where it does, else the first misfit.
function listMisfit(valueIn, shapeIn,   listParts, partN, indexAt, oneMisfit) {
	partN = split(valueIn, listParts, ",") ;
	for (indexAt = 1 ; indexAt <= partN ; indexAt++) {
		oneMisfit = trimText(listParts[indexAt]) ;
		if (oneMisfit == "" || oneMisfit !~ shapeIn) return (oneMisfit == "" ? "<empty>" : oneMisfit) ;
	}
	return "" ;
}

## Why a value is not in its value form: "" where it is. The value itself is left in faultDetail.
function formFault(formWord, formArg, valueIn,   shapeMisfit, enumParts, enumN, indexAt, enumHit, entryParts, entryN, entryIdx, rowText, rowParts, rowField, rowOk, routineWant, routineN, routineNames, routineIdx) {
	faultDetail = valueIn ;
	if (formWord == "literal") return (valueIn == formArg ? "" : "is not the literal " formArg) ;
	if (formWord == "date-time") return (valueIn ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] [0-9][0-9]:[0-9][0-9] [+-][0-9][0-9][0-9][0-9]$/ ? "" : "is not a date-time (YYYY-MM-DD HH:MM +ZZZZ)") ;
	if (formWord == "member") return (valueIn ~ /^[A-Za-z][A-Za-z0-9._-]*$/ ? "" : "is not one member name") ;
	if (formWord == "owner-name") return "" ;
	if (formWord == "text") return "" ;
	if (formWord == "item-names") {
		shapeMisfit = listMisfit(valueIn, "^[A-Za-z0-9][A-Za-z0-9._-]*$") ;
		if (shapeMisfit == "" && valueIn ~ /[.]md(,|$)/) shapeMisfit = "a name with .md" ;
		faultDetail = shapeMisfit ;
		return (shapeMisfit == "" ? "" : "is not bare item names, comma-separated, no folder, no .md, no brackets") ;
	}
	if (formWord == "flag") return (valueIn == "true" ? "" : "is not the word true") ;
	if (formWord == "channel-id") return (valueIn ~ /^(slack:[^: ]+(:[^: ]+)?|email:.+|telegram:.+|rig:[a-z0-9][a-z0-9-]*(:[A-Za-z0-9._-]+)?)$/ ? "" : "is not slack:<channel>, slack:<channel>:<ts>, email:<..>, telegram:<..> or rig:<client-id>[:<session-id>]") ;
	if (formWord == "session-id") return (valueIn ~ /^[A-Za-z0-9][A-Za-z0-9._-]*$/ ? "" : "is not one session id") ;
	if (formWord == "members") {
		shapeMisfit = listMisfit(valueIn, "^[A-Za-z][A-Za-z0-9._-]*$") ;
		faultDetail = shapeMisfit ;
		return (shapeMisfit == "" ? "" : "is not comma-separated member names") ;
	}
	if (formWord == "project-ids") {
		shapeMisfit = listMisfit(valueIn, "^[A-Za-z0-9][A-Za-z0-9._/-]*$") ;
		faultDetail = shapeMisfit ;
		return (shapeMisfit == "" ? "" : "is not comma-separated project ids, no space, no empty entry") ;
	}
	if (formWord == "product-ids") {
		shapeMisfit = listMisfit(valueIn, "^[a-z0-9][a-z0-9-]*$") ;
		faultDetail = shapeMisfit ;
		return (shapeMisfit == "" ? "" : "is not comma-separated product ids, lowercase letters, digits and hyphens, no space, no empty entry") ;
	}
	if (formWord == "reviewer") return (valueIn ~ /^[A-Za-z0-9][A-Za-z0-9._:-]*$/ ? "" : "is not a reviewer (a member, a session, <session-id>:<member>, a routine, none)") ;
	if (formWord == "approval-ref") return (valueIn ~ /^[A-Za-z][A-Za-z0-9_-]* \([^,()]+, [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9](\.[0-9]+)?Z\)$/ ? "" : "is not <member> (<session-id>, <iso-utc>)") ;
	if (formWord == "item-access-rows") {
		entryN = split(valueIn, entryParts, ",") ;
		for (entryIdx = 1 ; entryIdx <= entryN ; entryIdx++) {
			rowText = trimText(entryParts[entryIdx]) ;
			rowParts = split(rowText, rowField, ":") ;
			rowOk = (rowField[1] == "participants" && rowField[rowParts] ~ /^[0-9]+T[0-9]+Z$/ && rowField[rowParts - 1] != "") ;
			if (rowOk && (rowField[2] == "allow-read" || rowField[2] == "allow-write")) rowOk = (rowParts >= 5 && rowField[3] != "") ;
			else if (rowOk && rowField[2] == "allow-tool") rowOk = (rowParts >= 6 && rowField[3] != "" && rowField[4] != "") ;
			else rowOk = 0 ;
			if (!rowOk) { faultDetail = rowText ; return "has a row that is not participants:<verb>:<value>:<granted-by>:<stamp>" ; }
		}
		return "" ;
	}
	if (formWord == "workspace-name") return (valueIn ~ /^[A-Za-z0-9._-]+$/ ? "" : "is not a workspace's basename") ;
	if (formWord == "word") return (valueIn ~ /^[^ ]+$/ ? "" : "is not one word") ;
	if (formWord == "utc-stamp") return (valueIn ~ /^[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]T[0-9][0-9][0-9][0-9][0-9][0-9]Z$/ ? "" : "is not YYYYMMDDTHHmmssZ") ;
	if (formWord == "url") return (valueIn ~ /^(-|[A-Za-z][A-Za-z0-9+.-]*:\/\/[^ ]+)$/ ? "" : "is not one URL, or -") ;
	if (formWord == "tokens") return (valueIn ~ /^in=[0-9]+ cache-read=[0-9]+ cache-write=[0-9]+ out=[0-9]+$/ ? "" : "is not in=<N> cache-read=<N> cache-write=<N> out=<N>") ;
	if (formWord == "epoch-seconds") return (valueIn ~ /^[0-9]+$/ ? "" : "is not whole seconds since the epoch") ;
	if (formWord == "enum") {
		enumN = split(formArg, enumParts, /[ ,|]+/) ; enumHit = 0 ;
		for (indexAt = 1 ; indexAt <= enumN ; indexAt++) { if (enumParts[indexAt] != "" && enumParts[indexAt] == valueIn) enumHit = 1 ; }
		return (enumHit ? "" : "is not one of " formArg) ;
	}
	if (formWord == "routine") {
		## A routine of the skillset, by its file name (<owner>.<name>.routine.md) or as the review-by key writes it (<name>.routine, or <owner>.<name>.routine):
		## DOC_ROUTINES holds the file names of the routines there are (the include lists them), so a name no routine has is refused.
		if (valueIn !~ /^[A-Za-z0-9][A-Za-z0-9._-]*[.]routine([.]md)?$/) return "is not a routine (<name>.routine or <name>.routine.md)" ;
		if (ENVIRON["DOC_ROUTINES"] == "") return "" ;
		routineWant = (valueIn ~ /[.]md$/ ? valueIn : valueIn ".md") ;
		routineN = split(ENVIRON["DOC_ROUTINES"], routineNames, " ") ;
		for (routineIdx = 1 ; routineIdx <= routineN ; routineIdx++) {
			if (routineNames[routineIdx] == routineWant) return "" ;
			if (length(routineNames[routineIdx]) > length(routineWant) && substr(routineNames[routineIdx], length(routineNames[routineIdx]) - length(routineWant)) == "." routineWant) return "" ;
		}
		return "is not a routine of the skillset" ;
	}
	if (formWord == "audit-path") return "" ;
	return "has a value form this reader does not know: " formWord ;
}

## The key a back-quoted token of a rule names.
function ruleKey(ruleText,   keyText) {
	keyText = ruleText ; sub(/^[^`]*`/, "", keyText) ; sub(/`.*$/, "", keyText) ;
	return keyText ;
}

FNR == 1 { fileNo++ ; inKeys = 0 ; inRules = 0 ; inFront = 0 ; frontDone = 0 ; }

## ---- the contract ----
fileNo == 1 {
	if ($0 ~ /^- Kind `[a-z.-]+`: store [a-z]+, type word `[a-z-]+`/) {
		## The contract's own type word, which a vault one may write in two words (`epic-blueprint`) where the file name's
		## leading token stops at the first dash.
		kindWord = $0 ; sub(/^.*type word `/, "", kindWord) ; sub(/`.*$/, "", kindWord) ;
	}
	if ($0 ~ /^## /) { inKeys = ($0 ~ /^## Keys/) ; inRules = ($0 ~ /^## Rules/) ; next ; }
	if ($0 ~ /^# /) { inKeys = 0 ; inRules = 0 ; next ; }
	if (inKeys && $0 ~ /^\| `/) {
		cellN = split($0, keyCells, "|") ;
		keyName = trimText(keyCells[2]) ; gsub(/`/, "", keyName) ;
		keyN++ ; keyOrder[keyN] = keyName ;
		## A key name with one `*` names a family: the key starts and ends as written and holds something between.
		if (index(keyName, "*") > 0) { familyN++ ; familyName[familyN] = keyName ; familyHead[familyN] = substr(keyName, 1, index(keyName, "*") - 1) ; familyTail[familyN] = substr(keyName, index(keyName, "*") + 1) ; }
		keyPresence[keyName] = trimText(keyCells[3]) ;
		formCell = trimText(keyCells[5]) ; gsub(/`/, "", formCell) ;
		keyFormWord[keyName] = formCell ; sub(/ .*$/, "", keyFormWord[keyName]) ;
		keyFormArg[keyName] = (index(formCell, " ") > 0 ? substr(formCell, index(formCell, " ") + 1) : "") ;
		next ;
	}
	if (inRules && $0 ~ /^- / && $0 !~ /^- \[(store|judged)\]/) { ruleN++ ; ruleText[ruleN] = substr($0, 3) ; }
	next ;
}

## ---- the document ----
fileNo == 2 {
	lastLine = FNR ;
	if (FNR == 1) { if ($0 == "---") inFront = 1 ; else noFront = 1 ; next ; }
	if (noFront) { bodyN++ ; bodyText[bodyN] = $0 ; bodyLine[bodyN] = FNR ; next ; }
	if (inFront) {
		if ($0 == "---") { inFront = 0 ; frontDone = 1 ; next ; }
		if (match($0, /^[A-Za-z0-9_<>-]+:( |$)/)) {
			docName = substr($0, 1, RLENGTH) ; sub(/:.*$/, "", docName) ;
			docValue = substr($0, RLENGTH + 1) ; docValue = trimText(docValue) ;
			if (!(docName in docHas)) { docKeyN++ ; docKeyOrder[docKeyN] = docName ; }
			else emitRow(FNR, "contract-duplicate-key", "the key " docName " stands twice in the frontmatter", "lines " docLine[docName] " and " FNR) ;
			docHas[docName] = 1 ; docVal[docName] = docValue ; docLine[docName] = FNR ;
		}
		next ;
	}
	bodyN++ ; bodyText[bodyN] = $0 ; bodyLine[bodyN] = FNR ;
}

END {
	if (noFront || (!frontDone && inFront)) {
		emitRow(1, "contract-frontmatter", "the document has no complete frontmatter block", "") ;
		exit 0 ;
	}
	docFile = ENVIRON["DOC_NAME"] ;
	## Required keys.
	for (indexAt = 1 ; indexAt <= keyN ; indexAt++) {
		keyName = keyOrder[indexAt] ;
		if (keyPresence[keyName] == "required" && !(keyName in docHas && docVal[keyName] != "")) {
			emitRow(1, "contract-key", "the key " keyName " is required and " (keyName in docHas ? "empty" : "absent"), "") ;
		}
	}
	## Each key the document has: named by the contract, and in its value form.
	for (indexAt = 1 ; indexAt <= docKeyN ; indexAt++) {
		docName = docKeyOrder[indexAt] ;
		formName = docName ;
		for (familyAt = 1 ; familyAt <= familyN && !(formName in keyFormWord) ; familyAt++) {
			if (length(docName) > length(familyHead[familyAt]) + length(familyTail[familyAt]) && index(docName, familyHead[familyAt]) == 1 && substr(docName, length(docName) - length(familyTail[familyAt]) + 1) == familyTail[familyAt]) formName = familyName[familyAt] ;
		}
		if (!(formName in keyFormWord)) { emitRow(docLine[docName], "contract-unknown-key", "the key " docName " is not named by the contract", "") ; continue ; }
		if (docVal[docName] == "") continue ;
		formWhy = formFault(keyFormWord[formName], keyFormArg[formName], docVal[docName]) ;
		if (formWhy != "") emitRow(docLine[docName], "contract-form", "the key " docName " " formWhy, faultDetail) ;
	}
	## The contract's unmarked rules.
	for (indexAt = 1 ; indexAt <= ruleN ; indexAt++) {
		oneRule = ruleText[indexAt] ; ruleHandled = 0 ;
		if (oneRule ~ /^`[a-z-]+` equals the type word in the filename/) {
			ruleHandled = 1 ; keyName = ruleKey(oneRule) ;
			## The type word the file name carries: the contract's own where it stands at the name's start (`epic-blueprint-`),
			## else the name's leading token, so `change-` with `type: task` still refuses.
			typeOfName = docFile ; sub(/-.*$/, "", typeOfName) ;
			if (kindWord != "" && index( docFile, kindWord "-" ) == 1) typeOfName = kindWord ;
			if (docFile != "" && (keyName in docHas) && docVal[keyName] != "" && docVal[keyName] != typeOfName) {
				emitRow(docLine[keyName], "contract-type", "the key " keyName " is not the type word of the file name " docFile, docVal[keyName] " (the file name says " typeOfName ")") ;
			}
		}
		else if (oneRule ~ /^`[a-z-]+` and `[a-z-]+` appear together/) {
			ruleHandled = 1 ; firstKey = ruleKey(oneRule) ;
			secondKey = oneRule ; sub(/^`[a-z-]+` and `/, "", secondKey) ; sub(/`.*$/, "", secondKey) ;
			if ((firstKey in docHas) != (secondKey in docHas)) {
				emitRow((firstKey in docHas ? docLine[firstKey] : docLine[secondKey]), "contract-pair", "the keys " firstKey " and " secondKey " appear together, and " (firstKey in docHas ? secondKey : firstKey) " is absent", "") ;
			}
		}
		else if (oneRule ~ /^`[a-z-]+` never names a board item/) {
			ruleHandled = 1 ; keyName = ruleKey(oneRule) ;
			## The board prefixes are those the rule lists (`project-`, ...), else every board type: a vault contract whose type word is
			## also a board prefix (`investigation`) leaves it out of its list.
			boardPrefixes = "" ; prefixText = oneRule ;
			while (match(prefixText, /`[a-z]+-`/)) {
				boardPrefixes = boardPrefixes (boardPrefixes == "" ? "" : "|") substr(prefixText, RSTART + 1, RLENGTH - 3) ;
				prefixText = substr(prefixText, RSTART + RLENGTH) ;
			}
			if (boardPrefixes == "") boardPrefixes = "project|task|change|idea|proposal|interview|investigation|approval|dispatch|warning" ;
			if (keyName in docHas) {
				refPartN = split(docVal[keyName], refParts, ",") ;
				for (partIdx = 1 ; partIdx <= refPartN ; partIdx++) {
					if (trimText(refParts[partIdx]) ~ ("^(" boardPrefixes ")-")) {
						emitRow(docLine[keyName], "contract-references", "the key " keyName " names a board item", trimText(refParts[partIdx])) ;
					}
				}
			}
		}
		else if (oneRule ~ /^The body header row has [A-Za-z0-9]+ tab-separated columns/) {
			ruleHandled = 1 ;
			wantCols = oneRule ; sub(/^The body header row has /, "", wantCols) ; sub(/ .*$/, "", wantCols) ; wantCols = countOf(wantCols) ;
			headerAt = 0 ;
			for (bodyIdx = 1 ; bodyIdx <= bodyN ; bodyIdx++) {
				if (index(bodyText[bodyIdx], "\t") > 0) { headerAt = bodyIdx ; break ; }
			}
			if (headerAt == 0) emitRow(lastLine, "contract-body", "the body has no header row of " wantCols " tab-separated columns", "") ;
			else {
				for (bodyIdx = headerAt ; bodyIdx <= bodyN ; bodyIdx++) {
					if (trimText(bodyText[bodyIdx]) == "") continue ;
					if (split(bodyText[bodyIdx], bodyCols, "\t") != wantCols) emitRow(bodyLine[bodyIdx], "contract-body", "the " (bodyIdx == headerAt ? "header row" : "row") " has " split(bodyText[bodyIdx], bodyCols, "\t") " tab-separated columns, and the contract says " wantCols, "") ;
				}
			}
		}
		else if (oneRule ~ /^A row's `kind` is `declaration` and its `group` is never `message`/) {
			ruleHandled = 1 ;
			for (bodyIdx = 1 ; bodyIdx <= bodyN ; bodyIdx++) {
				if (index(bodyText[bodyIdx], "\t") == 0) continue ;
				split(bodyText[bodyIdx], bodyCols, "\t") ;
				if (bodyCols[1] == "date-time") continue ;
				if (bodyCols[2] != "declaration") emitRow(bodyLine[bodyIdx], "contract-body", "a row's kind is not declaration", bodyCols[2]) ;
				if (bodyCols[4] == "message") emitRow(bodyLine[bodyIdx], "contract-body", "a row's group is message, and a declaration is never of the group message", "") ;
			}
		}
		else if (oneRule ~ /^A row's `kind` is `refusal` where/) {
			ruleHandled = 1 ;
			for (bodyIdx = 1 ; bodyIdx <= bodyN ; bodyIdx++) {
				if (index(bodyText[bodyIdx], "\t") == 0) continue ;
				split(bodyText[bodyIdx], bodyCols, "\t") ;
				if (bodyCols[1] == "date-time") continue ;
				if (bodyCols[2] != "refusal" && bodyCols[2] != "report") emitRow(bodyLine[bodyIdx], "contract-body", "a row's kind is neither refusal nor report", bodyCols[2]) ;
			}
		}
		else if (oneRule ~ /^The filename carries /) {
			ruleHandled = 1 ;
			if (docFile != "" && ("captured-at" in docHas) && ("system" in docHas) && ("resource-type" in docHas) && ("resource-id" in docHas)) {
				wantName = "snapshot-" docVal["captured-at"] "-" docVal["system"] "-" docVal["resource-type"] "-" docVal["resource-id"] ".md" ;
				if (docFile != wantName) emitRow(1, "contract-filename", "the file name does not carry what the frontmatter gives", docFile " (the frontmatter gives " wantName ")") ;
			}
		}
		if (!ruleHandled) emitRow(1, "contract-rule-unread", "the contract has a rule this reader does not know", oneRule) ;
	}
}
