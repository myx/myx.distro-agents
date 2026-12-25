#!/usr/bin/env awk

# Takes -F TAB, -v keyAddress, -v nowEpoch, -v dismissedFile and the owed store. Gives the store without the rows of keyAddress (column 2). Where a row was taken out and
# dismissedFile does not name the address yet, appends `<nowEpoch><TAB><keyAddress><TAB>answered in its thread` to dismissedFile.
BEGIN { while ( ( getline dismissedLine < dismissedFile ) > 0 ) { split( dismissedLine, fieldList, "\t" ) ; if ( fieldList[2] == keyAddress ) { knownFlag = 1 ; } ; } ; close( dismissedFile ) ; }
$2 == keyAddress { foundFlag = 1 ; next ; }
{ print ; }
END { if ( foundFlag && ! knownFlag ) { printf "%s\t%s\t%s\n", nowEpoch, keyAddress, "answered in its thread" >> dismissedFile ; } ; }
