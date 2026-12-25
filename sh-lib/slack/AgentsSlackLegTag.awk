## Takes one rendering of a Slack read and -v dmId, -v legIndex, and -v skipNotes=1 to leave out the `## ` lines and the blank lines.
## Gives each line tagged `<ts> TAB <leg> TAB <line number> TAB <conversation> TAB <H head|C continuation> TAB <line>`, for a chronological merge of the legs.
skipNotes && ( /^## / || /^[[:space:]]*$/ ) { next ; }
{
	if ( $0 ~ /^[0-9][0-9]*\.[0-9][0-9]* \| / ) { recTs = $0 ; sub(/ .*/, "", recTs) ; recKind = "H" ; }
	else { recKind = "C" ; }
	print recTs "\t" legIndex "\t" NR "\t" dmId "\t" recKind "\t" $0 ;
}
