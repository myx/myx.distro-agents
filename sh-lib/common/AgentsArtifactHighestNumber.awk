#!/usr/bin/env awk

# Takes -v wantCode and artifact records, each with front matter. Gives the highest N of the `number: <wantCode>-N` lines of the front matters, or 0.
FNR == 1 { frontCount = 0 ; }
$0 == "---" { frontCount++ ; next ; }
frontCount == 1 && index( $0, "number: " wantCode "-" ) == 1 { numberText = substr( $0, length( wantCode ) + 10 ) ; if ( numberText ~ /^[0-9]+$/ && numberText + 0 > highestNumber ) { highestNumber = numberText + 0 ; } ; }
END { printf "%d", highestNumber ; }
