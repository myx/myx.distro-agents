#!/usr/bin/env awk
## Takes -v executorsText, -v inviteesText, -v maintainersText and a routine file.
## Prints the file with the `executors:` and `invitees:` lines of its front matter set to those values, and its `maintainers:` line too where maintainersText is not empty.
NR == 1 && $0 == "---" { frontFlag = 1 ; print ; next ; }
frontFlag && $0 == "---" { frontFlag = 0 ; }
frontFlag && index( $0, "executors: " ) == 1 { print "executors: " executorsText ; next ; }
frontFlag && index( $0, "invitees: " ) == 1 { print "invitees: " inviteesText ; next ; }
frontFlag && maintainersText != "" && index( $0, "maintainers: " ) == 1 { print "maintainers: " maintainersText ; next ; }
{ print ; }
