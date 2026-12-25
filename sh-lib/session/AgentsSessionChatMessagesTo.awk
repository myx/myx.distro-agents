#!/usr/bin/env awk

# Takes -v wantMember, -v sinceStamp and session chat files (AgentsTools.SessionChat.decl.include). Gives `<session><TAB><speaker><TAB><first body line>`
# for each message of another speaker addressed to the member and stamped at or after sinceStamp.
FNR == 1 { chatSession = FILENAME ; sub( /\/[^\/]*$/, "", chatSession ) ; sub( /.*\//, "", chatSession ) ; }
/^20[0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9:]+Z [a-z-]+ -> / {
	chatTo = $0 ; sub( /^[^ ]+ [^ ]+ -> /, "", chatTo ) ;
	if ( index( chatTo, ":" ) == 0 ) { next ; }
	chatTo = substr( chatTo, 1, index( chatTo, ":" ) - 1 ) ;
	if ( index( chatTo, wantMember ) == 0 || $2 == wantMember || $1 < sinceStamp ) { next ; }
	chatSpeaker = $2 ;
	if ( ( getline chatBody ) <= 0 ) { chatBody = "" ; }
	print chatSession "\t" chatSpeaker "\t" chatBody ;
}
