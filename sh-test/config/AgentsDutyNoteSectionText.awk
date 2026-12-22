## The section text of the duty note template: the fenced block that follows the line `## section`, printed as it stands.
## Shared by the checks of the duty note writer and its installer.
/^## section$/ { got = 1 ; next ; }
got && /^```/ { if ( inFence ) { exit ; } inFence = 1 ; next ; }
got && inFence { print ; }
