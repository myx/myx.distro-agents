#!/usr/bin/env awk

# Takes the environment SET_PAIRS (`<key><TAB><value>` rows) and a state file of `<key> <value>` lines. Gives the file with each key of SET_PAIRS set to its value, or dropped where the value is empty, and the keys it lacked added at the end in the order given.
BEGIN { rowCount = split( ENVIRON["SET_PAIRS"], pairRows, "\n" ) ; for ( rowAt = 1 ; rowAt <= rowCount ; rowAt++ ) { if ( pairRows[rowAt] == "" ) { continue ; } split( pairRows[rowAt], pairFields, "\t" ) ; wantValue[pairFields[1]] = pairFields[2] ; keyOrder[++keyCount] = pairFields[1] ; } ; }
{ lineKey = $1 ; if ( lineKey in wantValue ) { if ( ! ( lineKey in keyDone ) && wantValue[lineKey] != "" ) { print lineKey " " wantValue[lineKey] ; } keyDone[lineKey] = 1 ; next ; } print ; }
END { for ( keyAt = 1 ; keyAt <= keyCount ; keyAt++ ) { if ( ! ( keyOrder[keyAt] in keyDone ) && wantValue[keyOrder[keyAt]] != "" ) { print keyOrder[keyAt] " " wantValue[keyOrder[keyAt]] ; keyDone[keyOrder[keyAt]] = 1 ; } ; } ; }
