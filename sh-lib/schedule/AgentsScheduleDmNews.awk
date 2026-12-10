#!/usr/bin/env awk

# Takes a direct conversation's read, with DM_FLOOR, DM_MEMBER, DM_ID, DM_AUTH and DM_TAGGED_ONLY in the
# environment. Prints, TAB-separated: the newest ts that counts, the newest a person typed, the newest read, and the count.

/^[0-9]+\.[0-9]+ \| / {
	if ( $1 + 0 <= ENVIRON["DM_FLOOR"] + 0 ) next
	if ( $1 + 0 > passedTs + 0 ) passedTs = $1
	if ( ENVIRON["DM_TAGGED_ONLY"] == "yes" && ! ( ( ENVIRON["DM_ID"] != "" && index( $0, "<@" ENVIRON["DM_ID"] ">" ) > 0 ) || ( index( $0, " → " ) > 0 && index( $0, "*_" ENVIRON["DM_MEMBER"] "_*" ) > 0 ) ) ) next
	if ( index( $0, "[sender: " ENVIRON["DM_MEMBER"] "]" ) > 0 ) next
	if ( ENVIRON["DM_ID"] != "" && index( $0, $1 " | " ENVIRON["DM_ID"] " |" ) == 1 ) next
	newCount++
	if ( $1 + 0 > newestTs + 0 ) newestTs = $1
	if ( index( $0, "[sender: " ) == 0 && $3 != ENVIRON["DM_AUTH"] && $3 != ENVIRON["DM_ID"] && $0 !~ /:[a-z0-9_+-]+: \*_[a-z0-9-]+_\*/ && $1 + 0 > humanTs + 0 ) humanTs = $1
}
END { print newestTs "\t" humanTs "\t" passedTs "\t" newCount + 0 ; }
