#!/usr/bin/env awk

# Takes routine files. Prints the short name of each file, a space after it, that names `--routine-run-inline <routine>` in its steps and does not list the operation as `- `--routine-run-inline <routine>``.

FNR == 1 {
	if ( namedFlag && ! listedFlag ) { printf "%s ", shortName ; }
	namedFlag = 0 ;
	listedFlag = 0 ;
	shortName = FILENAME ;
	sub( /.*\//, "", shortName ) ;
}

/--routine-run-inline [a-z]/ { namedFlag = 1 ; }

/^- `--routine-run-inline <routine>`( \(`[A-Za-z]+`\))?$/ { listedFlag = 1 ; }

END { if ( namedFlag && ! listedFlag ) { printf "%s ", shortName ; } ; }
