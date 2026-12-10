#!/usr/bin/env awk
## Takes the manager's session rows and DISPATCH_KEPT (a session id a line); prints the rows of those sessions and their runs,
## and every row that is neither a session nor a run.
BEGIN {
	keptCount = split( ENVIRON["DISPATCH_KEPT"], keptList, "\n" ) ;
	for (keptAt = 1 ; keptAt <= keptCount ; keptAt++) if (keptList[keptAt] != "") keptOf[keptList[keptAt]] = 1 ;
}
$1 == "session" { if ($2 in keptOf) { keptSession[$2] = 1 ; print ; } next ; }
$1 == "run" { if ($2 in keptSession) print ; next ; }
{ print ; }
