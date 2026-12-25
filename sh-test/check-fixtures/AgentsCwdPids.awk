#!/usr/bin/env awk
## Takes -v wantRoot and the output of `lsof -a -d cwd -Fpn`.
## Prints the pid of each process whose working folder lies under wantRoot.
/^p/ { treePid = substr( $0, 2 ) ; }
/^n/ { if ( index( substr( $0, 2 ) "/", wantRoot ) == 1 ) { print treePid ; } ; }
