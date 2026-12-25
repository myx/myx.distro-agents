#!/usr/bin/env awk

# Takes a comparison's checks.tsv (preset, arm, scenario/id, pass|fail), tab separated, read with -F'\t'.
# Prints a line `  <preset> <arm>:` for each preset and arm, then each failing check id as ` <id> <runs failing>/<runs scored>`, or ` none`.

{ groupKey = $1 " " $2 ; runTotal[groupKey, $3]++ ; if ( !( groupKey in seenGroup ) ) { seenGroup[groupKey] = 1 ; groupOrder[++groupCount] = groupKey ; } ; if ( $4 == "fail" ) { if ( !failedCount[groupKey, $3] ) { failedIds[groupKey] = failedIds[groupKey] " " $3 ; } ; failedCount[groupKey, $3]++ ; } ; }

END { for ( groupAt = 1 ; groupAt <= groupCount ; groupAt++ ) { groupKey = groupOrder[groupAt] ; idCount = split( failedIds[groupKey], idList, " " ) ; printf "  %s:", groupKey ; for ( idAt = 1 ; idAt <= idCount ; idAt++ ) { printf " %s %d/%d", idList[idAt], failedCount[groupKey, idList[idAt]], runTotal[groupKey, idList[idAt]] ; } ; printf "%s\n", ( idCount ? "" : " none" ) ; } ; }
