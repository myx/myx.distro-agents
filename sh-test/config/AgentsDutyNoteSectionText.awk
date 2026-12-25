## The section text of the duty note template: the fenced block that follows the line `## section`, printed as it stands.
## Shared by the checks of the duty note writer and its installer.
/^## section$/ { sectionSeen = 1 ; next ; }
sectionSeen && /^```/ { if ( inFence ) { exit ; } inFence = 1 ; next ; }
sectionSeen && inFence { print ; }
