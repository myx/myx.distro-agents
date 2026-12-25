#!/usr/bin/env awk
## Takes -v fileName and one manual.
## Prints `<fileName>:<line>: <rule>: <text>` for a control character, a syntax line that names no command, a front matter never closed and a code fence never closed.
NR == 1 && $0 == "---" { frontState = 1 ; next ; }
frontState == 1 && $0 == "---" { frontState = 2 ; next ; }
$0 ~ /^```/ { if ( fenceLine ) { fenceLine = 0 ; } else { fenceLine = NR ; } ; }
$0 ~ /[\001-\010\013-\037\177]/ { printf "%s:%d: control-char: a control character (such as a carriage return) is in the line\n", fileName, NR ; }
$0 ~ /^📘 syntax:/ && $0 !~ /^📘 syntax: [A-Za-z][A-Za-z0-9_.-]*( |$)/ { printf "%s:%d: syntax-line: the syntax line names no command: %s\n", fileName, NR, substr( $0, 1, 80 ) ; }
END {
	if ( frontState == 1 ) { printf "%s:1: front-matter: the front matter opened on line 1 is never closed\n", fileName ; } ;
	if ( fenceLine ) { printf "%s:%d: code-fence: the code fence opened here is never closed\n", fileName, fenceLine ; } ;
}
