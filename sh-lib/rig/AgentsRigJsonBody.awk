## AgentsRigJsonBody.awk -- a file as the inside of a JSON string: its lines joined by `\n`, no newline at the end.
## Run as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigJsonBody.awk <file>`.
{ if ( NR > 1 ) { printf "%s", "\\n" ; } emitText( $0 ) ; }
