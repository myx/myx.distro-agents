#!/usr/bin/env awk
## Takes an item file.
## Prints its body: the lines after its front matter and the one blank line the writer puts under it, or every line of a file with no front matter.
NR == 1 && $0 != "---" { bodyFlag = 1 ; }
! bodyFlag && $0 == "---" { fenceCount++ ; next ; }
! bodyFlag && fenceCount >= 2 { bodyFlag = 1 ; if ( $0 == "" ) { next ; } ; }
bodyFlag { print ; }
