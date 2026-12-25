## Takes with awk -F TAB the session rows of the dispatcher (`session ...` and `run ...` rows and others), with the filters in the environment: DISPATCH_LIVE (the live session ids, spaced and bordered, empty for none),
## DISPATCH_STATE, DISPATCH_KIND, DISPATCH_KEPT (the sessions of that kind, a line each), DISPATCH_SCOPE_ALL (`yes` for every scope) and DISPATCH_SCOPE_KEPT (the sessions of the scope, a line each);
## gives the session rows that pass, each followed by the run rows of its session, and every other row as it stood. The ten-minute grace survives the live filter: a session whose own row says it ended stays.
BEGIN {
	wantState = ENVIRON["DISPATCH_STATE"] ; wantKind = ENVIRON["DISPATCH_KIND"] ;
	scopeAll = ENVIRON["DISPATCH_SCOPE_ALL"] ;
	keptCount = split( ENVIRON["DISPATCH_KEPT"], keptList, "\n" ) ;
	for (keptAt = 1 ; keptAt <= keptCount ; keptAt++) if (keptList[keptAt] != "") kindOf[keptList[keptAt]] = 1 ;
	scopeCount = split( ENVIRON["DISPATCH_SCOPE_KEPT"], scopeList, "\n" ) ;
	for (scopeAt = 1 ; scopeAt <= scopeCount ; scopeAt++) if (scopeList[scopeAt] != "") scopeOf[scopeList[scopeAt]] = 1 ;
}
$1 == "session" {
	if ( ENVIRON["DISPATCH_LIVE"] != "" && index( ENVIRON["DISPATCH_LIVE"], " " $2 " " ) == 0 && $16 != "ended" ) next ;
	sessionKept = ( ( wantState == "" || $4 == wantState ) && ( wantKind == "" || ( $2 in kindOf ) ) && ( scopeAll == "yes" || ( $2 in scopeOf ) ) ) ;
	if (sessionKept) { keptSession[$2] = 1 ; print ; }
	next ;
}
$1 == "run" { if ($2 in keptSession) print ; next ; }
{ print ; }
