## Takes with awk -F TAB the machine's members registry, with -v memberName and -v hereRoot (this workspace); gives `unknown` where no row names the member, `untracked` where this workspace has no row at all,
## `present` where the member is here or has no switchable row, else `switch` and a line `<root> TAB <link kind>` for each place that has it, a source-declared row left out.
NF < 5 { next ; }
$2 == hereRoot { trackedFlag = 1 ; }
$1 == memberName {
	foundFlag = 1
	if ( $3 == "source-declared" ) { next ; }
	if ( $2 == hereRoot ) { presentFlag = 1 ; }
	switchableFlag = 1 ; rowText = rowText $2 "\t" $3 "\n"
}
END {
	if ( ! foundFlag ) { print "unknown" ; exit ; }
	if ( ! trackedFlag ) { print "untracked" ; exit ; }
	if ( presentFlag || ! switchableFlag ) { print "present" ; exit ; }
	print "switch" ;
	printf "%s", rowText ;
}
