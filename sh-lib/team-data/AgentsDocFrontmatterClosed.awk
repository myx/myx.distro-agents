#!/usr/bin/env awk

# Takes a document. Gives exit 0 where it opens with `---` and a second `---` line closes the front matter, else exit 1.
NR == 1 && $0 != "---" { exit ; }
NR > 1 && $0 == "---" { closedFm = 1 ; exit ; }
END { exit ! closedFm ; }
