#!/usr/bin/env bash
## AgentsSolidBreachScan.sh -- lists every SOLID breach of myx.distro-agents as one row: `<priority>\t<class>\t<file>:<line>\t<detail>`.
## Each row is a critical issue; zero rows is done. Priority, fixed in this order:
##   P0 unreached, silent-load, optional-call, dual-use, undefined-call, guard-target, guard-name, guarded-op, load-missing  a broken call or a broken internal file contract: an error at
##                   run time, or stale data while every check stays green (AgentsSolidContracts.py beside this file).
##   P1 foreign-package  the package boundary: what a sibling or myx.common change breaks.
##   P2 foreign-store    a store read or written past its owner: silent wrong data.
##   P3 (none)           an include of another concern is that concern's contract, never a breach: the package is one subsystem
##                       (the shared awk files and the distro index helpers are the examples). Data files are owned strictly: P2.
##   P4 duplicate        one concern written twice.
##   P4 trivial          a function or variable that carries less than the code behind it, so it is inlined
##                       (AgentsSolidTrivials.py beside this file). Beside duplicate because it is the same kind of
##                       defect, code with more parts than the job needs, and the concern rewrite fixes both.
##   P5 fabricated       a check that tests its own fixture; replaced by unit tests as each concern is rewritten.
##   P6 dead          a function defined and named nowhere else. A concern is a folder of sh-lib until the concern map names others.
## Classes, priority 1 first:
##   foreign-package a call into a sibling package that the reference siblings (myx.distro-source, -deploy, -system) never make.
##                   The siblings are optional parts of one system at matching versions, so sourcing a sibling's shared include by
##                   $MDLT_ORIGIN path is the family form. Breaches: calling a sibling's internal function by name, as no reference
##                   sibling does (myx.distro-.local's LocalTools*, DistroLocal*); a hardcoded path into myx.common, whose libraries
##                   are reached by `. "$( myx.common which lib/<name> )"` (myx.distro-system MAGIC.md, "Calling a tool").
##   foreign-store   a file names a store another concern owns, or one only the distro tooling owns (system-index, project.inf).
##                   The owner of a file is the one concern whose state it records, wherever it sits: a path into a session
##                   folder is matched to its most specific part first (sessionParts), and a concern reading its own part is no row.
##   duplicate       one awk program of more than ten lines written in more than one file. A shorter one is a trivial, and a
##                   trivial is repeated inline where it is used.
##   trivial         a function of one simple command, or a printf of its arguments, with no API and no comment to
##                   keep; a variable of one value read once nearby. Kept for an API, a trap or similar mechanism, or
##                   a comment that states why: AgentsSolidTrivials.py names the reason for each name it leaves out.
##   fabricated      a check writes a store the code under test then reads, instead of driving its owner. A site on
##                   allowedFabricatedSites is a reasoned row and prints nothing.
## Usage: AgentsSolidBreachScan.sh [<package root>] [--summary] [--record <workspace>]   (default root: $MDLT_ORIGIN/myx/myx.distro-agents)
##   --record keeps this reading for the supervisor, in that workspace's `.local/agents/solid-gate.last`, through the store's own
##   writer (AgentsTools.SuperviseSolidDelta.decl.include). `--supervise-scan` prints it as kind `solid-delta`, and never runs this gate.
set -u
recordWs="" ; scanArgs=()
while [ $# -gt 0 ] ; do
	case "$1" in
		--record) [ $# -ge 2 ] || { echo "⛔ ERROR: AgentsSolidBreachScan.sh: --record takes a workspace path" >&2 ; exit 2 ; } ; recordWs="${2%/}" ; shift 2 ;;
		*) scanArgs+=( "$1" ) ; shift ;;
	esac
done
set -- ${scanArgs[@]+"${scanArgs[@]}"}
root="${1:-${MDLT_ORIGIN:?MDLT_ORIGIN is not set}/myx/myx.distro-agents}" ; case "$root" in --summary) root="$MDLT_ORIGIN/myx/myx.distro-agents" ;; esac
summary="" ; for a in "$@" ; do [ "$a" = --summary ] && summary=yes ; done
scanHere="$( cd "${BASH_SOURCE%/*}" && pwd )"
cd "$root" || { echo "⛔ ERROR: no package at $root" >&2 ; exit 1 ; }
## The stores and their owner folders; `-` is a store the distro tooling alone owns. The first owner is the one a row names.
## A further owner is a layer the store is read and written through: items (AgentsToolsInternOpItemRead, AgentsToolsInternOpItemUpsert)
## is that layer for every team-data store, so its reads and writes are no row.
stores='sessions/ session
spawned/ session
/board/ board items
/inboxes/ inbox items
/vault/ vault items
/system-index -
/project\.inf -'
## The parts of .local/agents/sessions/<id>/ another concern owns, one a line: `<name pattern> <owner> <label>`, where the
## pattern is matched whole against the path segment after the session id. A segment no line matches is the session's own.
## <refusal> is one variable or printf %s before a single .md or .task, so `%s.checklist.md` stays the session's.
sessionParts='(\$\{?[A-Za-z_][A-Za-z0-9_]*\}?|%s)\.md grants <refusal>.md
(\$\{?[A-Za-z_][A-Za-z0-9_]*\}?|%s)\.task grants <refusal>.task
grants grants grants
consumed grants consumed
changes grants changes
permissions\..* grants permissions.*
wait wait wait/
dms-roster\..* wait dms-roster.<member>
event-track\.thread event-track event-track.thread
event-track\.wait-on event-track event-track.wait-on
feed.* event-track feed*
processes harness processes/
learn slack learn
sent\.recent slack sent.recent
corrections\.told slack corrections.told
undo undo undo/'
## The documented interface of myx.distro-.local, one function and its citation a line: the
## file:line of the .local document that declares the function for other packages' readers
## and callers. A call to a function on this list is no row. Nothing else is exempted.
allowedForeignFunctions='LocalToolsManagerDashboardFigure|myx.distro-.local/sh-lib/manager/LocalTools.ManagerDashboard.include:20
LocalToolsManagerDashboardShare|myx.distro-.local/sh-lib/manager/LocalTools.ManagerDashboard.include:63
LocalToolsManagerDashboardAge|myx.distro-.local/sh-lib/manager/LocalTools.ManagerDashboard.include:74
LocalToolsManagerDashboardKept|myx.distro-.local/sh-lib/manager/LocalTools.ManagerDashboard.include:90
LocalToolsManagerDashboardKeep|myx.distro-.local/sh-lib/manager/LocalTools.ManagerDashboard.include:92
LocalToolsManagerDashboardDisk|myx.distro-.local/sh-lib/manager/LocalTools.ManagerDashboard.include:37
LocalToolsManagerField|myx.distro-.local/sh-lib/manager/LocalTools.ManagerField.include:6
LocalToolsManagerWorkspaceFact|myx.distro-.local/sh-lib/manager/LocalTools.ManagerWorkspace.include:21
LocalToolsManagerWorkspaceItem|myx.distro-.local/sh-lib/manager/LocalTools.ManagerWorkspace.include:21
LocalToolsManagerScopeNameOk|myx.distro-.local/sh-lib/manager/LocalTools.ManagerScope.include:9
LocalToolsPlacesDirectiveRows|myx.distro-.local/sh-lib/places/LocalTools.Places.include:6
LocalToolsPlacesHomeSkills|myx.distro-.local/sh-lib/places/LocalTools.Places.include:6
LocalToolsPlacesLegacyImport|myx.distro-.local/sh-lib/places/LocalTools.Places.include:6
LocalToolsPlacesListText|myx.distro-.local/sh-lib/places/LocalTools.Places.include:6
LocalToolsPlacesLocalFile|myx.distro-.local/sh-lib/places/LocalTools.Places.include:6
LocalToolsPlacesLocalUpdate|myx.distro-.local/sh-lib/places/LocalTools.Places.include:6
LocalToolsPlacesMergedText|myx.distro-.local/sh-lib/places/LocalTools.Places.include:6
LocalToolsPlacesNameValid|myx.distro-.local/sh-lib/places/LocalTools.Places.include:6
LocalToolsPlacesOf|myx.distro-.local/sh-lib/places/LocalTools.Places.include:6
LocalToolsPlacesOwnerForget|myx.distro-.local/sh-lib/places/LocalTools.Places.include:6
LocalToolsPlacesOwnerUpsert|myx.distro-.local/sh-lib/places/LocalTools.Places.include:6
LocalToolsPlacesResolve|myx.distro-.local/sh-lib/places/LocalTools.Places.include:6
LocalToolsPlacesWorkspaceRoots|myx.distro-.local/sh-lib/places/LocalTools.Places.include:6
DistroLocalEchoBashPrompt|myx.distro-.local/sh-lib/LocalTools.EchoBashPrompt.include:4'
## The fabricated sites that cannot move to an owner, one `<file>:<line>|<reason>` a line. Each writes the index
## folder of an installed workspace, which only the distro tooling's own source ingest writes: its one writer builds
## every row from every installed project.inf, so no rig can drive it for one case.
## The schedule-loop row is a sync's own touch of a board state's folder, which the team-data sync makes and no item writer does.
## The rig-owner-writes row is old data a reader must still take, which no writer into board-pending leaves any more.
## A site here prints no row. A line that moves makes its site a row again, which asks the reader to reason it anew.
allowedFabricatedSites='sh-test/check-fixtures/rig-distro-workspace.include.sh:47|the rig index folder, written only by the distro tooling source ingest
sh-test/check-fixtures/rig-distro-workspace.include.sh:49|the origin index copied, as an installed package holds it
sh-test/check-fixtures/rig-distro-workspace.include.sh:51|the empty index of an origin that holds none
sh-test/config/AgentsMakeIndicesRegistriesCheck.test.sh:329|the index folder of an installed workspace, written by the source ingest
sh-test/config/AgentsMakeIndicesRegistriesCheck.test.sh:330|that index emptied, the state before its first build
sh-test/config/AgentsMakeIndicesRegistriesCheck.test.sh:340|that index rows, which the ingest builds from every installed project.inf
sh-test/grants/AgentsGrantsIndexCheck.test.sh:421|the index folder of an installed package, written by the source ingest
sh-test/grants/AgentsGrantsIndexCheck.test.sh:422|that index rows, which the ingest builds from the installed project.inf
sh-test/grants/AgentsGrantsIndexCheck.test.sh:423|one row only the index holds, the case a stale project.inf must not win
sh-test/session/AgentsScheduleLoopCheck.test.sh:199|the clock of the review folder moved as a team-data sync moves it, no item written: a sync has no owner function a rig can drive
sh-test/session/AgentsScheduleLoopEndCheck.test.sh:202|the clock of the review folder touched as a team-data sync touches it, no item written: a sync has no owner function a rig can drive
sh-test/session/AgentsTokensRollupIndexCheck.test.sh:50|the rollup index stamp, written by the code under test; the fixture ages it so the index reads as newer, no item writer makes it
sh-test/magic/AgentsSweepOwnCutoffCheck.test.sh:127|a record no writer makes, its frontmatter absent: the scan must refuse it, so no owner writes it
sh-test/check-fixtures/rig-owner-writes.include.sh:117|a pending item as old data left it, a recheck-date beside no unmet condition: every writer into board-pending drops that date, so no owner writes it'
rows(){
	## foreign-package
	LC_ALL=C grep -rnoE --include='*.include' --include='*.sh' --include='*.py' --include='*.awk' -e '\$MDLT_ORIGIN/myx/myx\.common/' sh-lib sh-scripts |
		awk -F: '{ matchItem = $3 ; sub(/.*\/myx\//, "", matchItem) ; sub(/\/$/, "", matchItem) ; printf "foreign-package\t%s:%s\tpath into %s\n", $1, $2, matchItem ; }'
	LC_ALL=C grep -rnE --include='*.include' --include='*.sh' -e '\b(LocalTools[A-Za-z]+|DistroLocal[A-Za-z]+)\b' sh-lib sh-scripts |
		allowedText="$allowedForeignFunctions" LC_ALL=C awk -F: '
			BEGIN { entryCount = split(ENVIRON["allowedText"], allowedLines, "\n") ; for (allowedAt = 1 ; allowedAt <= entryCount ; allowedAt++) { if (allowedLines[allowedAt] == "") continue ; allowedName = allowedLines[allowedAt] ; sub(/\|.*/, "", allowedName) ; allowedFn[allowedName] = 1 ; } ; }
			{
				lineText = $0 ; sub(/^[^:]*:[^:]*:/, "", lineText)
				if (lineText ~ /^[[:space:]]*#/) next
				restPart = lineText
				while (match(restPart, /(LocalTools[A-Za-z]+|DistroLocal[A-Za-z]+)/)) {
					fnName = substr(restPart, RSTART, RLENGTH)
					beforeChar = (RSTART > 1) ? substr(restPart, RSTART - 1, 1) : ""
					restPart = substr(restPart, RSTART + RLENGTH)
					if (beforeChar ~ /[A-Za-z0-9_]/) continue
					if (restPart ~ /^[A-Za-z0-9_.]/) continue
					if (fnName in allowedFn) continue
					printf "foreign-package\t%s:%s\t%s, myx.distro-.local\x27s internal\n", $1, $2, fnName
				}
			}'
	## foreign-store: code only. A `#` comment line and the trailing comment of a code line are dropped, a `#` opening a
	## comment only at the start of a word and outside quotes. The quotes left are dropped before the store names are matched,
	## so `"$MMDAPP/.local/agents/spawned"/*/"$run.spawn.md"` is read as `spawned/`. Quote state is read one line at a time.
## A data store name (/board/, /inboxes/, /vault/) counts only in a store path: its path word starts from a variable or a
## printf %s, and the store name does not follow sh-lib. So a load of a package file under sh-lib/board/, and a literal
## URL or API path such as the Jira /rest/agile/1.0/board/ID, are no row.
	find sh-lib -type f \( -name '*.include' -o -name '*.sh' -o -name '*.py' -o -name '*.awk' \) | LC_ALL=C sort |
		storeText="$stores" sessionParts="$sessionParts" LC_ALL=C awk '
			BEGIN {
				entryCount = split(ENVIRON["storeText"], storeLines, "\n")
				for (storeAt = 1 ; storeAt <= entryCount ; storeAt++) { keyItem = split(storeLines[storeAt], wordPart, " ") ; storePat[storeAt] = wordPart[1] ; storeOwner[storeAt] = wordPart[2] ; storeName[storeAt] = wordPart[1] ; gsub(/\\/, "", storeName[storeAt]) ; storeAlso[storeAt] = " " ; for (loopAt = 2 ; loopAt <= keyItem ; loopAt++) storeAlso[storeAt] = storeAlso[storeAt] wordPart[loopAt] " " ; }
				partN = split(ENVIRON["sessionParts"], partLines, "\n")
				for (loopAt = 1 ; loopAt <= partN ; loopAt++) { split(partLines[loopAt], wordPart, " ") ; partPat[loopAt] = "^(" wordPart[1] ")$" ; partOwner[loopAt] = wordPart[2] ; partLabel[loopAt] = wordPart[3] ; }
			}
			## sessionOwners: for each `sessions/<id>/<part>` in the code, the part owner and the label a row names, one `owner\tlabel`
			## a line. The id is one path segment, a `${...}` read whole so a `:-/` default inside it does not end it.
			function sessionOwners(codeLine,    restPart, sessionId, segText, loopAt, outText, ownerName, labelText, depthCount, cellItem, charAt) {
				restPart = codeLine ; outText = ""
				while (match(restPart, /sessions\//)) {
					restPart = substr(restPart, RSTART + RLENGTH) ; charAt = 1 ; depthCount = 0
					while (charAt <= length(restPart)) { cellItem = substr(restPart, charAt, 1) ; if (cellItem == "{") depthCount++ ; else if (cellItem == "}" && depthCount > 0) depthCount-- ; else if (depthCount == 0 && cellItem ~ /[\/ \t;|&()<>]/) break ; charAt++ ; }
					ownerName = "session" ; labelText = ""
					if (substr(restPart, charAt, 1) == "/") {
						segText = substr(restPart, charAt + 1) ; sub(/[\/ \t;|&()<>].*/, "", segText)
						for (loopAt = 1 ; loopAt <= partN ; loopAt++) if (segText ~ partPat[loopAt]) { ownerName = partOwner[loopAt] ; labelText = partLabel[loopAt] ; break ; }
					}
					outText = outText ownerName "\t" labelText "\n"
				}
				return outText
			}
			function codeOf(sourceText,    charAt, cellItem, quoteState, prevChar, outText) {
				quoteState = "" ; prevChar = " " ; outText = ""
				for (charAt = 1 ; charAt <= length(sourceText) ; charAt++) {
					cellItem = substr(sourceText, charAt, 1)
					if (quoteState == "" && cellItem == "#" && prevChar ~ /[ \t;&|()]/) break
					if (cellItem == "\\" && quoteState != "\x27") { outText = outText cellItem substr(sourceText, charAt + 1, 1) ; charAt++ ; prevChar = "x" ; continue ; }
					if (quoteState == "" && (cellItem == "\"" || cellItem == "\x27")) quoteState = cellItem
					else if (quoteState != "" && cellItem == quoteState) quoteState = ""
					else outText = outText cellItem
					prevChar = cellItem
				}
				gsub(/["\x27]/, "", outText)
				return outText
			}
			function inStorePath(codeLine, storePattern,    restPart, wordText, foundItem) {
				if (storePattern !~ /^\/(board|inboxes|vault)\/$/) return codeLine ~ storePattern
				restPart = codeLine ; foundItem = 0
				while (match(restPart, storePattern)) {
					wordText = substr(restPart, 1, RSTART - 1) ; sub(/.*[ \t=(<>|;&]/, "", wordText)
					if (wordText ~ /(\$|%s)/ && wordText !~ /sh-lib$/) foundItem = 1
					restPart = substr(restPart, RSTART + 1)
				}
				return foundItem
			}
			{
				fileName = $0 ; split(fileName, slotItem, "/") ; lineNumber = 0
				while ((getline lineText < fileName) > 0) {
					lineNumber++ ; codeLine = codeOf(lineText)
					for (storeAt = 1 ; storeAt <= entryCount ; storeAt++) {
						if (!inStorePath(codeLine, storePat[storeAt])) continue
						if (storeName[storeAt] == "sessions/") {
							split("", toldItem) ; matchItem = split(sessionOwners(codeLine), foundItem, "\n")
							for (loopAt = 1 ; loopAt <= matchItem ; loopAt++) {
								if (foundItem[loopAt] == "" || (foundItem[loopAt] in toldItem)) continue
								toldItem[foundItem[loopAt]] = 1 ; split(foundItem[loopAt], fieldPart, "\t")
								if (slotItem[2] != fieldPart[1]) printf "foreign-store\t%s:%d\tsessions/%s owned by %s\n", fileName, lineNumber, fieldPart[2], fieldPart[1]
							}
							continue
						}
						if (storeOwner[storeAt] == "-" || index(storeAlso[storeAt], " " slotItem[2] " ") == 0)
							printf "foreign-store\t%s:%d\t%s owned by %s\n", fileName, lineNumber, storeName[storeAt], (storeOwner[storeAt] == "-" ? "the distro tooling" : storeOwner[storeAt])
					}
				}
				close(fileName)
			}'
	## duplicate: an awk program of more than ten lines, one row per extra file carrying it. A shorter one is a trivial, repeated inline where it is used. The files selected are those
	## whose awk invocation opens its program quote within 40 characters, and each is read whole so that a program
	## split over several lines is read on to its closing quote rather than being cut at the line end.
	grep -rlE --include='*.include' --include='*.sh' "awk [^|]{0,40}'" sh-lib | LC_ALL=C sort |
		LC_ALL=C awk '
			BEGIN { quoteChar = "\x27" ; trivialLines = 10 ; headMost = 40 ; }
			{
				bodyFile = $0 ; lineCount = 0
				while ((getline bodyText < bodyFile) > 0) { lineCount++ ; bodyLine[lineCount] = bodyText ; }
				close(bodyFile)
				for (lineAt = 1 ; lineAt <= lineCount ; lineAt++) {
					restText = bodyLine[lineAt]
					while ((hitAt = index(restText, "awk ")) > 0) {
						afterText = substr(restText, hitAt + 4) ; restText = substr(restText, hitAt + 3)
						headText = afterText
						if ((barAt = index(headText, "|")) > 0) headText = substr(headText, 1, barAt - 1)
						openAt = index(headText, quoteChar)
						if (openAt == 0 || openAt - 1 > headMost) continue
						programText = substr(afterText, openAt + 1) ; closeAt = 0
						if ((closeAt = index(programText, quoteChar)) > 0) programText = substr(programText, 1, closeAt - 1)
						else for (aheadLine = lineAt + 1 ; aheadLine <= lineCount && !closeAt ; aheadLine++) {
							if ((closeAt = index(bodyLine[aheadLine], quoteChar)) > 0) programText = programText "\n" substr(bodyLine[aheadLine], 1, closeAt - 1)
							else programText = programText "\n" bodyLine[aheadLine]
						}
						if (!closeAt) continue
						programLines = 0 ; partCount = split(programText, programPart, "\n") ; for (partAt = 1 ; partAt <= partCount ; partAt++) if (programPart[partAt] ~ /[^[:space:]]/) programLines++
						if (programLines <= trivialLines) continue
						if (!(programText in firstFile)) { firstFile[programText] = bodyFile ; firstLine[programText] = lineAt ; continue ; }
						if (firstFile[programText] == bodyFile) continue
						printf "duplicate\t%s:%d\tsame awk program as %s:%d\n", bodyFile, lineAt, firstFile[programText], firstLine[programText]
					}
				}
			}'
	## the internal contracts: unreached calls, silent loads, optional calls, dual use, duplicate definitions, dead functions
	python3 "$scanHere/AgentsSolidContracts.py" "$root"
	## trivial: a function or variable that is inlined, with what makes it one
	python3 "$scanHere/AgentsSolidTrivials.py" "$root"
	## fabricated: a check writing into a store path; a `>` straight after a `-` is a text arrow, no redirect
	LC_ALL=C grep -rnE '((^|[^-])>>?|cp [^|]*|mkdir -p [^|]*)[^|;]*(system-index|/board/|/inboxes/|/vault/|distro-declares|distro-projects)' sh-test --include='*.sh' |
		allowedFabricatedSites="$allowedFabricatedSites" LC_ALL=C awk -F: '
			BEGIN {
				entryCount = split(ENVIRON["allowedFabricatedSites"], reasonedLines, "\n")
				for (reasonedAt = 1 ; reasonedAt <= entryCount ; reasonedAt++) {
					if (reasonedLines[reasonedAt] == "") continue
					split(reasonedLines[reasonedAt], reasonedWord, "|")
					reasonedSite[reasonedWord[1]] = 1
				}
			}
			## A code folder of the package (sh-lib/<concern>/) shares the name of a store and is no store: it is dropped before the store test.
			{ storeLine = $0 ; gsub( /\/sh-lib\/[A-Za-z0-9_-]+\//, "/", storeLine ) ; if ( storeLine !~ /(system-index|\/board\/|\/inboxes\/|\/vault\/|distro-declares|distro-projects)/ ) next ; }
			!(( $1 ":" $2 ) in reasonedSite) { printf "fabricated\t%s:%s\twrites a store the code reads\n", $1, $2 ; }'
}
prioritise(){
	LC_ALL=C awk -F'\t' 'BEGIN { slotItem["foreign-package"] = "P1" ; slotItem["foreign-store"] = "P2" ; slotItem["duplicate"] = "P4" ; slotItem["trivial"] = "P4" ; slotItem["fabricated"] = "P5" ; slotItem["unreached"] = "P0" ; slotItem["silent-load"] = "P0" ; slotItem["optional-call"] = "P0" ; slotItem["dual-use"] = "P0" ; slotItem["undefined-call"] = "P0" ; slotItem["guard-target"] = "P0" ; slotItem["guard-name"] = "P0" ; slotItem["guarded-op"] = "P0" ; slotItem["load-missing"] = "P0" ; slotItem["duplicate-def"] = "P4" ; slotItem["dead"] = "P6" ; } { print slotItem[$1] "\t" $0 ; }' | LC_ALL=C sort -t "$(printf '\t')" -k1,1 -s
}
if [ -n "$summary" ] || [ -n "$recordWs" ] ; then
	scanRows="$( rows | prioritise )"
	printf '%s\n' "$scanRows" | awk -F'\t' 'NF { entryCount[$1 " " $2]++ ; rowTotal++ ; split($3, fieldPart, "/") ; whereCount[$1 " " $2 " " fieldPart[1] "/" fieldPart[2]]++ ; } END { for (cellItem in entryCount) printf "class %s %d\n", cellItem, entryCount[cellItem] ; for (keyItem in whereCount) printf "where %s %d\n", keyItem, whereCount[keyItem] ; printf "total %d\n", rowTotal + 0 ; }' | LC_ALL=C sort -k1,1 -k2,2
else
	rows | prioritise
fi
## THE READING KEPT FOR THE SUPERVISOR, through that store's own writer. A marker not kept is a failed run, never a silent one.
if [ -n "$recordWs" ] ; then
	scanTotal="$( printf '%s\n' "$scanRows" | awk 'NF { rowTotal++ ; } END { print rowTotal + 0 ; }' )"
	. "$scanHere/../../sh-lib/supervise/AgentsTools.SuperviseSolidDelta.decl.include"
	AgentsToolsSuperviseSolidDeltaSolidGateMarkerWrite "$recordWs" "$scanTotal" "$( pwd -P )" \
		|| { echo "⛔ ERROR: AgentsSolidBreachScan.sh: the reading could not be kept at ${recordWs%/}/.local/agents/solid-gate.last" >&2 ; exit 1 ; }
fi
exit 0
