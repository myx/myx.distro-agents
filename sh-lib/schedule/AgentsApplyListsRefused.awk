#!/usr/bin/env awk

# Takes -v isDarwin, the environment APPLY_CHANGED (the list of changed files) and renames.txt and removals.txt. Gives a `REFUSED:` line for each row that is malformed, a case-only rename on macOS, or a path the changed list lacks. Exits 0 where there is one, else 1.
	BEGIN { changedFile = ENVIRON["APPLY_CHANGED"] ; while ( ( getline listedLine < changedFile ) > 0 ) isListed[listedLine] = 1 ; }
	FILENAME ~ /renames\.txt$/ && $0 != "" {
		if ( NF != 2 || $1 == "" || $2 == "" ) { print "REFUSED: renames.txt: not <old><TAB><new>: " $0 ; hasBad = 1 ; next ; }
		if ( isDarwin && $1 != $2 && tolower( $1 ) == tolower( $2 ) ) { print "REFUSED: renames.txt: a case-only rename, which macOS cannot tell apart: " $0 ; hasBad = 1 ; }
		if ( !( $1 in isListed ) || !( $2 in isListed ) ) { print "REFUSED: renames.txt: a path changed-files.txt does not list: " $0 ; hasBad = 1 ; }
		next ;
	}
	FILENAME ~ /removals\.txt$/ && $0 != "" && !( $0 in isListed ) { print "REFUSED: removals.txt: a path changed-files.txt does not list: " $0 ; hasBad = 1 ; }
	END { exit ( hasBad ? 0 : 1 ) ; }
