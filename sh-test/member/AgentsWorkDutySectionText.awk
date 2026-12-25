#!/usr/bin/env awk

# Takes the text of a work-duty scan, with sectionHeading set by -v. Prints the section from its heading to the next `## ` heading, with no blank line at its end.

$0 == sectionHeading { onFlag = 1 ; }
onFlag && /^## / && $0 != sectionHeading { onFlag = 0 ; }
onFlag { keptList[++keptCount] = $0 ; }

END { while ( keptCount > 0 && keptList[keptCount] == "" ) { keptCount-- ; } ; for ( keptIndex = 1 ; keptIndex <= keptCount ; keptIndex++ ) { print keptList[keptIndex] ; } ; }
