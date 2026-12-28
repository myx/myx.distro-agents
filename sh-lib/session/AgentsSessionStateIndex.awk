#!/usr/bin/awk -f
##
## AgentsSessionStateIndex.awk -- the kept session-state index: on stdin the path of each session's
## control/state, one a line. With stateIndexDirectory in ENVIRON it writes one `<prefix>.rows` file there,
## each holding `<session id> TAB <state> TAB <state-at>` rows for the session-id prefix; else it prints them.
## With stateIndexPrefix in ENVIRON it reads only the sessions of that prefix.
## The session id is the folder above control, and the word and date are those the manager rows show.
##
BEGIN { OFS = "\t" ; stateIndexDirectory = ENVIRON["stateIndexDirectory"] ; stateIndexPrefix = ENVIRON["stateIndexPrefix"] ; }
{
	indexStatePath = $0
	if (sub(/\/control\/state$/, "", indexStatePath) != 1) next
	sub(/.*\//, "", indexStatePath)
	if (indexStatePath == "" || indexStatePath ~ /[\/[:space:]]/) next
	if (stateIndexPrefix != "" && substr(indexStatePath, 1, 2) != stateIndexPrefix) next
	indexStateWord = "" ; indexStateDate = ""
	while ((getline indexStateLine < $0) > 0) {
		if (indexStateLine ~ /^state:/) {
			indexStateValue = indexStateLine
			sub(/^state:[ \t]*/, "", indexStateValue)
			gsub(/[ \t]+$/, "", indexStateValue)
			gsub(/[ \t]+/, "_", indexStateValue)
			if (indexStateWord == "" && indexStateValue ~ /^[a-z][a-z0-9-]*$/) indexStateWord = indexStateValue
		} else if (indexStateLine ~ /^state-at:/) {
			indexStateValue = indexStateLine
			sub(/^state-at:[ \t]*/, "", indexStateValue)
			gsub(/[ \t]+$/, "", indexStateValue)
			gsub(/[ \t]+/, "_", indexStateValue)
			if (indexStateDate == "" && indexStateValue != "") indexStateDate = indexStateValue
		}
	}
	close($0)
	if (indexStateWord != "") {
		indexStateRow = indexStatePath "\t" indexStateWord "\t" (indexStateDate == "" ? "-" : indexStateDate)
		if (stateIndexDirectory == "") {
			print indexStateRow
		} else {
			indexStatePartFile = stateIndexDirectory "/" substr(indexStatePath, 1, 2) ".rows"
			print indexStateRow > indexStatePartFile
			stateIndexPartFiles[indexStatePartFile] = 1
		}
	}
}
END {
	for (indexStatePartFile in stateIndexPartFiles) close(indexStatePartFile) ;
}
