#!/usr/bin/env awk

# Takes -F TAB, -v profileName, -v allFlag and the models.tsv of the local AI feature (the kind in column 2, the profiles in column 6 as a comma list, `*` after the default one). Gives `setup.feature-local-ai<TAB><model><TAB>stt<TAB>yes or no` for the speech model, and the same with `chat` for each chat model of the profile, or of every profile where allFlag is yes.
/^#/ || NF < 6 { next ; }
$2 == "stt" { print "setup.feature-local-ai\t" $1 "\tstt\t" ( $6 ~ /\*$/ ? "yes" : "no" ) ; next ; }
$2 == "chat" {
	mineFlag = 0 ; listCount = split( $6, listedParts, "," ) ;
	for ( listIndex = 1 ; listIndex <= listCount ; listIndex++ ) { if ( listedParts[listIndex] == profileName "*" ) { mineFlag = 1 ; } ; } ;
	if ( mineFlag || allFlag == "yes" ) { print "setup.feature-local-ai\t" $1 "\tchat\t" ( mineFlag ? "yes" : "no" ) ; } ;
}
