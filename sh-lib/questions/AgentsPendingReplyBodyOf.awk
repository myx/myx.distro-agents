#!/usr/bin/env awk

# Takes the output of one wait. Gives the lines between the marks that open and close what the source holds now.
$0 == "# --- what that source holds now follows ---" { inBody = 1 ; next ; }
$0 == "# --- end ---" { inBody = 0 ; next ; }
inBody { print ; }
