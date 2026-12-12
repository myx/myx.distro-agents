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
		awk -F: '{ m = $3 ; sub(/.*\/myx\//, "", m) ; sub(/\/$/, "", m) ; printf "foreign-package\t%s:%s\tpath into %s\n", $1, $2, m ; }'
	LC_ALL=C grep -rnE --include='*.include' --include='*.sh' -e '\b(LocalTools[A-Za-z]+|DistroLocal[A-Za-z]+)\b' sh-lib sh-scripts |
		allowed="$allowedForeignFunctions" LC_ALL=C awk -F: '
			BEGIN { n = split(ENVIRON["allowed"], allowedLines, "\n") ; for (allowedAt = 1 ; allowedAt <= n ; allowedAt++) { if (allowedLines[allowedAt] == "") continue ; allowedName = allowedLines[allowedAt] ; sub(/\|.*/, "", allowedName) ; allowedFn[allowedName] = 1 ; } ; }
			{
				line = $0 ; sub(/^[^:]*:[^:]*:/, "", line)
				if (line ~ /^[[:space:]]*#/) next
				rest = line
				while (match(rest, /(LocalTools[A-Za-z]+|DistroLocal[A-Za-z]+)/)) {
					fn = substr(rest, RSTART, RLENGTH)
					before = (RSTART > 1) ? substr(rest, RSTART - 1, 1) : ""
					rest = substr(rest, RSTART + RLENGTH)
					if (before ~ /[A-Za-z0-9_]/) continue
					if (rest ~ /^[A-Za-z0-9_.]/) continue
					if (fn in allowedFn) continue
					printf "foreign-package\t%s:%s\t%s, myx.distro-.local\x27s internal\n", $1, $2, fn
				}
			}'
	## foreign-store: code only. A `#` comment line and the trailing comment of a code line are dropped, a `#` opening a
	## comment only at the start of a word and outside quotes. The quotes left are dropped before the store names are matched,
	## so `"$MMDAPP/.local/agents/spawned"/*/"$run.spawn.md"` is read as `spawned/`. Quote state is read one line at a time.
## A data store name (/board/, /inboxes/, /vault/) counts only in a store path: its path word starts from a variable or a
## printf %s, and the store name does not follow sh-lib. So a load of a package file under sh-lib/board/, and a literal
## URL or API path such as the Jira /rest/agile/1.0/board/ID, are no row.
	find sh-lib -type f \( -name '*.include' -o -name '*.sh' -o -name '*.py' -o -name '*.awk' \) | LC_ALL=C sort |
		stores="$stores" sessionParts="$sessionParts" LC_ALL=C awk '
			BEGIN {
				n = split(ENVIRON["stores"], storeLines, "\n")
				for (s = 1 ; s <= n ; s++) { k = split(storeLines[s], w, " ") ; storePat[s] = w[1] ; storeOwner[s] = w[2] ; storeName[s] = w[1] ; gsub(/\\/, "", storeName[s]) ; storeAlso[s] = " " ; for (j = 2 ; j <= k ; j++) storeAlso[s] = storeAlso[s] w[j] " " ; }
				partN = split(ENVIRON["sessionParts"], partLines, "\n")
				for (j = 1 ; j <= partN ; j++) { split(partLines[j], w, " ") ; partPat[j] = "^(" w[1] ")$" ; partOwner[j] = w[2] ; partLabel[j] = w[3] ; }
			}
			## sessionOwners: for each `sessions/<id>/<part>` in the code, the part owner and the label a row names, one `owner\tlabel`
			## a line. The id is one path segment, a `${...}` read whole so a `:-/` default inside it does not end it.
			function sessionOwners(code,    rest, id, seg, j, out, owner, label, depth, c, i) {
				rest = code ; out = ""
				while (match(rest, /sessions\//)) {
					rest = substr(rest, RSTART + RLENGTH) ; i = 1 ; depth = 0
					while (i <= length(rest)) { c = substr(rest, i, 1) ; if (c == "{") depth++ ; else if (c == "}" && depth > 0) depth-- ; else if (depth == 0 && c ~ /[\/ \t;|&()<>]/) break ; i++ ; }
					owner = "session" ; label = ""
					if (substr(rest, i, 1) == "/") {
						seg = substr(rest, i + 1) ; sub(/[\/ \t;|&()<>].*/, "", seg)
						for (j = 1 ; j <= partN ; j++) if (seg ~ partPat[j]) { owner = partOwner[j] ; label = partLabel[j] ; break ; }
					}
					out = out owner "\t" label "\n"
				}
				return out
			}
			function codeOf(text,    i, c, q, prev, out) {
				q = "" ; prev = " " ; out = ""
				for (i = 1 ; i <= length(text) ; i++) {
					c = substr(text, i, 1)
					if (q == "" && c == "#" && prev ~ /[ \t;&|()]/) break
					if (c == "\\" && q != "\x27") { out = out c substr(text, i + 1, 1) ; i++ ; prev = "x" ; continue ; }
					if (q == "" && (c == "\"" || c == "\x27")) q = c
					else if (q != "" && c == q) q = ""
					else out = out c
					prev = c
				}
				gsub(/["\x27]/, "", out)
				return out
			}
			function inStorePath(code, pat,    rest, word, found) {
				if (pat !~ /^\/(board|inboxes|vault)\/$/) return code ~ pat
				rest = code ; found = 0
				while (match(rest, pat)) {
					word = substr(rest, 1, RSTART - 1) ; sub(/.*[ \t=(<>|;&]/, "", word)
					if (word ~ /(\$|%s)/ && word !~ /sh-lib$/) found = 1
					rest = substr(rest, RSTART + 1)
				}
				return found
			}
			{
				file = $0 ; split(file, p, "/") ; at = 0
				while ((getline line < file) > 0) {
					at++ ; code = codeOf(line)
					for (s = 1 ; s <= n ; s++) {
						if (!inStorePath(code, storePat[s])) continue
						if (storeName[s] == "sessions/") {
							split("", told) ; m = split(sessionOwners(code), found, "\n")
							for (j = 1 ; j <= m ; j++) {
								if (found[j] == "" || (found[j] in told)) continue
								told[found[j]] = 1 ; split(found[j], f, "\t")
								if (p[2] != f[1]) printf "foreign-store\t%s:%d\tsessions/%s owned by %s\n", file, at, f[2], f[1]
							}
							continue
						}
						if (storeOwner[s] == "-" || index(storeAlso[s], " " p[2] " ") == 0)
							printf "foreign-store\t%s:%d\t%s owned by %s\n", file, at, storeName[s], (storeOwner[s] == "-" ? "the distro tooling" : storeOwner[s])
					}
				}
				close(file)
			}'
	## duplicate: an awk program of more than ten lines, one row per extra file carrying it. A shorter one is a trivial, repeated inline where it is used. The files selected are those
	## whose awk invocation opens its program quote within 40 characters, and each is read whole so that a program
	## split over several lines is read on to its closing quote rather than being cut at the line end.
	grep -rlE --include='*.include' --include='*.sh' "awk [^|]{0,40}'" sh-lib | LC_ALL=C sort |
		LC_ALL=C awk '
			BEGIN { quoteChar = "\x27" ; trivialLines = 10 ; headMost = 40 }
			{
				bodyFile = $0 ; lineCount = 0
				while ((getline bodyText < bodyFile) > 0) { lineCount++ ; bodyLine[lineCount] = bodyText }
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
						if (!(programText in firstFile)) { firstFile[programText] = bodyFile ; firstLine[programText] = lineAt ; continue }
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
				n = split(ENVIRON["allowedFabricatedSites"], reasonedLines, "\n")
				for (reasonedAt = 1 ; reasonedAt <= n ; reasonedAt++) {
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
	LC_ALL=C awk -F'\t' 'BEGIN { p["foreign-package"] = "P1" ; p["foreign-store"] = "P2" ; p["duplicate"] = "P4" ; p["trivial"] = "P4" ; p["fabricated"] = "P5" ; p["unreached"] = "P0" ; p["silent-load"] = "P0" ; p["optional-call"] = "P0" ; p["dual-use"] = "P0" ; p["undefined-call"] = "P0" ; p["guard-target"] = "P0" ; p["guard-name"] = "P0" ; p["guarded-op"] = "P0" ; p["load-missing"] = "P0" ; p["duplicate-def"] = "P4" ; p["dead"] = "P6" ; } { print p[$1] "\t" $0 ; }' | LC_ALL=C sort -t "$(printf '\t')" -k1,1 -s
}
if [ -n "$summary" ] || [ -n "$recordWs" ] ; then
	scanRows="$( rows | prioritise )"
	printf '%s\n' "$scanRows" | awk -F'\t' 'NF { n[$1 " " $2]++ ; t++ ; split($3, f, "/") ; d[$1 " " $2 " " f[1] "/" f[2]]++ ; } END { for (c in n) printf "class %s %d\n", c, n[c] ; for (k in d) printf "where %s %d\n", k, d[k] ; printf "total %d\n", t + 0 ; }' | LC_ALL=C sort -k1,1 -k2,2
else
	rows | prioritise
fi
## THE READING KEPT FOR THE SUPERVISOR, through that store's own writer. A marker not kept is a failed run, never a silent one.
if [ -n "$recordWs" ] ; then
	scanTotal="$( printf '%s\n' "$scanRows" | awk 'NF { t++ ; } END { print t + 0 ; }' )"
	. "$scanHere/../../sh-lib/supervise/AgentsTools.SuperviseSolidDelta.decl.include"
	AgentsToolsSuperviseSolidDeltaolidGateMarkerWrite "$recordWs" "$scanTotal" "$( pwd -P )" \
		|| { echo "⛔ ERROR: AgentsSolidBreachScan.sh: the reading could not be kept at ${recordWs%/}/.local/agents/solid-gate.last" >&2 ; exit 1 ; }
fi
exit 0
