#!/usr/bin/env awk
## Takes the output of a death question post, with a line `asked <id>`. Prints the id of the last such line, and an empty line where there is none.
sub( /^asked /, "" ) {
	askedId = $0 ;
}
END {
	print askedId ;
}
