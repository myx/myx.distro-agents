## Takes the grants index twice (-F TAB), writeSliceNew naming a folder: the first reading collects the members, the
## second writes each member's rows to a file of its name there, the `*` rows to every one and to `.all`.
BEGIN { writeSlicePass = 1 ; writeSliceMemberCount = 0 ; writeSliceOutDir = ENVIRON["writeSliceNew"] ; }
FNR == 1 && NR > 1 { writeSlicePass = 2 ; next ; }
writeSlicePass == 1 {
	if ( FNR > 1 && $1 != "*" && $1 != "end" && ! ( $1 in writeSliceSeen ) ) { writeSliceSeen[$1] = 1 ; writeSliceMember[++writeSliceMemberCount] = $1 ; }
	next ;
}
{
	if ( $1 == "end" ) { next ; }
	if ( $1 == "*" ) { print $0 >> ( writeSliceOutDir "/.all" ) ; for ( writeSliceI = 1 ; writeSliceI <= writeSliceMemberCount ; writeSliceI++ ) { print $0 >> ( writeSliceOutDir "/" writeSliceMember[writeSliceI] ) ; } ; next ; }
	print $0 >> ( writeSliceOutDir "/" $1 ) ;
}
