#!/usr/bin/env awk

# Takes a session permission index split by tabs, with rowKind set by -v. Prints each row of that kind with its fields after the first joined by `|`, a `;` after each row.

$1 == rowKind {
	for ( fieldAt = 2 ; fieldAt <= NF ; fieldAt++ ) { printf "%s%s", ( fieldAt > 2 ? "|" : "" ), $fieldAt ; }
	printf ";" ;
}
