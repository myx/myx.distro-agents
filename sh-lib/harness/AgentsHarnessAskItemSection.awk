#!/usr/bin/env awk

# Takes the output of a wait, with -v wantItem (an `ask:<pending-id>` source).
# Gives the lines of that source's block, without the lines the wait puts around it.
$0 == "# arrived on: " wantItem { inItem = 1 ; next ; }
inItem && $0 == "# --- what that source holds now follows ---" { next ; }
inItem && $0 == "# --- end ---" { exit ; }
inItem { print ; }
