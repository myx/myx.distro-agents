## Takes the records of the questions store; gives one line for each open request,
## `<file> <request-of> <requester> <checked-at> <request-what>`, the fields separated by \x1c.
function rowSay() { if ( headStatus == "reply-pending" && headOf != "" ) { print headFile "\034" headOf "\034" headBy "\034" headChecked "\034" headWhat ; } ; }
function headTake( headName, headNow ) { return ( headNow == "" && index( $0, headName ": " ) == 1 ) ? substr( $0, length( headName ) + 3 ) : headNow ; }
FNR == 1 { rowSay() ; headFile = FILENAME ; dashCount = 0 ; headStatus = "" ; headOf = "" ; headBy = "" ; headChecked = "" ; headWhat = "" ; }
$0 == "---" { dashCount++ ; next ; }
dashCount == 1 {
	headStatus = headTake( "status", headStatus ) ; headOf = headTake( "request-of", headOf ) ; headBy = headTake( "requester", headBy ) ;
	headChecked = headTake( "checked-at", headChecked ) ; headWhat = headTake( "request-what", headWhat ) ;
}
END { rowSay() ; }
