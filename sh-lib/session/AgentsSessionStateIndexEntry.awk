#!/usr/bin/awk -f
##
## AgentsSessionStateIndexEntry.awk -- put one session in the kept state index.
## stdin is the current index; stateIndexId, stateIndexWord and stateIndexAt in
## ENVIRON name the entry. Every other line is printed unchanged.
##
BEGIN { OFS = "\t" ; }
$1 == ENVIRON["stateIndexId"] {
	next
}
{
	print
}
END {
	entryWord = ENVIRON["stateIndexWord"]
	entryAt = ENVIRON["stateIndexAt"]
	gsub(/[ \t]+$/, "", entryWord)
	gsub(/[ \t]+/, "_", entryWord)
	if (entryWord ~ /^[a-z][a-z0-9-]*$/) {
		gsub(/[ \t]+$/, "", entryAt)
		gsub(/[ \t]+/, "_", entryAt)
		print ENVIRON["stateIndexId"], entryWord, (entryAt == "" ? "-" : entryAt)
	}
}
