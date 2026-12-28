#!/usr/bin/awk -f
##
## AgentsSessionStateIndex.awk -- the kept session-state index: on stdin the path of each session's
## control/state, one a line; prints `<session id> TAB <state> TAB <state-at>` for each file holding a state.
## The session id is the folder above control, and the word and date are those the manager rows show.
##
BEGIN { OFS = "\t" }
{
	indexStatePath = $0
	if (sub(/\/control\/state$/, "", indexStatePath) != 1) next
	sub(/.*\//, "", indexStatePath)
	if (indexStatePath == "" || indexStatePath ~ /[\/[:space:]]/) next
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
	if (indexStateWord != "") print indexStatePath, indexStateWord, (indexStateDate == "" ? "-" : indexStateDate)
}
