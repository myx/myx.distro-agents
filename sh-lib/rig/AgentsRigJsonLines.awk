## AgentsRigJsonLines.awk -- the lines of a file as the inside of a JSON string, each line followed by `\n`. Run as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigJsonLines.awk <file>`.
{ emitText( $0 ) ; printf "%s", "\\n" ; }
