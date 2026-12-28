## For the member workspace checks: the console's recorded starts, the rig tree cut out of each path, space separated.
## Takes: workStem, then the sorted lines.
{ while ( ( stemAt = index( $0, workStem ) ) > 0 ) { $0 = substr( $0, 1, stemAt - 1 ) substr( $0, stemAt + length( workStem ) ) ; } ; printf "%s%s", rootSep, $0 ; rootSep = " " ; }
