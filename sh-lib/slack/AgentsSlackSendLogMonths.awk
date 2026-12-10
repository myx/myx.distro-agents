## The months a send log holds, from the time stamp each line opens with.
## Takes (with -F '\t'): a send log. Gives: each month once as yyyy-mm.
$1 ~ /^[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]T/ {
	logMonth = substr($1, 1, 4) "-" substr($1, 5, 2)
	if ( ! ( logMonth in monthSeen ) ) { monthSeen[logMonth] = 1 ; print logMonth ; }
}
