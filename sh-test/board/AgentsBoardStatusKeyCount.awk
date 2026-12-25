#!/usr/bin/env awk

# Takes one item file. Prints how many `status: ` lines its frontmatter carries; the body is not the frontmatter.

NR == 1 && $0 != "---" { bodyFlag = 1 ; }
NR > 1 && $0 == "---" { bodyFlag = 1 ; }
!bodyFlag && index( $0, "status: " ) == 1 { keyCount++ ; }

END { print keyCount + 0 ; }
