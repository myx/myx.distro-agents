#!/usr/bin/env awk

# Takes a note. Gives its text after the frontmatter, without the blank lines that open it.
fenceCount < 2 && $0 == "---" { fenceCount++ ; next ; }
fenceCount >= 2 && ( NF || bodyStarted ) { bodyStarted = 1 ; print ; }
