#!/usr/bin/env awk
## Takes a brief file; prints the prompt in it: what stands between the spawn brief block and the sandbox lines.
! pastBrief && $0 == "When done, hand back and Wait until dismissed." { pastBrief = 1 ; firstLine = 1 ; next ; }
pastBrief && firstLine { firstLine = 0 ; if ( $0 == "" ) next ; }
pastBrief && $0 == "## Your sandbox" { exit ; }
pastBrief { heldLine[++heldCount] = $0 ; }
END { if ( heldCount > 0 && heldLine[heldCount] == "" ) heldCount-- ; for ( lineAt = 1 ; lineAt <= heldCount ; lineAt++ ) print heldLine[lineAt] ; }
