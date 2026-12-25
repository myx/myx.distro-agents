#!/usr/bin/env awk
## Takes -v linePrefix and -v lineCount.
## Prints lineCount lines, each linePrefix followed by its number from 0.
BEGIN {
	for ( lineAt = 0 ; lineAt < lineCount ; lineAt++ ) { print linePrefix lineAt ; } ;
}
