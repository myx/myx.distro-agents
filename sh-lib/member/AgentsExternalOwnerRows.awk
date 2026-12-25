#!/usr/bin/env awk

# Takes the environment EXT_MEMBERS (member names, a line each) and item files with a front matter. Gives `<file><TAB><owner><TAB><recheck-date>` for each file whose `owner:` names none of those members.
BEGIN { memberCount = split( ENVIRON["EXT_MEMBERS"], memberList, "\n" ) ; for ( memberIndex = 1 ; memberIndex <= memberCount ; memberIndex++ ) { knownSet[memberList[memberIndex]] = 1 ; } ; }
FNR == 1 { inFront = ( $0 == "---" ) ? 1 : 0 ; ownerName = "" ; recheckDate = "" ; doneFlag = 0 ; next ; }
inFront == 1 && ! doneFlag {
	if ( $0 == "---" ) { doneFlag = 1 ; if ( ownerName != "" && ! ( ownerName in knownSet ) ) { print FILENAME "\t" ownerName "\t" recheckDate ; } ; next ; }
	if ( index( $0, "owner: " ) == 1 ) { ownerName = substr( $0, 8 ) ; } else if ( index( $0, "recheck-date: " ) == 1 ) { recheckDate = substr( $0, 15 ) ; } ;
}
