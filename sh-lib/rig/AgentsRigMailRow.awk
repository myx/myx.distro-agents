## Takes one message of a rig mailbox (a first line `---`, the headers, a line `---`, the body), with -v mailId (its file's name without `.md`); gives `<id> TAB <from> TAB <at> TAB <first line of the body, blanks as _>`.
BEGIN { sub( /\.md$/, "", mailId ) ; }
NR == 1 { next ; }
/^---$/ { bodyFlag = 1 ; next ; }
!bodyFlag && /^from: / { fromText = substr( $0, 7 ) ; }
!bodyFlag && /^at: / { atText = substr( $0, 5 ) ; }
bodyFlag && firstLine == "" { firstLine = $0 ; }
END { gsub( /[ \t]/, "_", firstLine ) ; printf "%s\t%s\t%s\t%s\n", mailId, fromText, atText, firstLine ; }
