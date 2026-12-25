#!/usr/bin/env awk
## Takes a document contract file.
## Prints how many rows of its `## Keys` section name a key in backticks.
/^## Keys$/ { inKeys = 1 ; next ; }
inKeys && /^## / { inKeys = 0 ; }
inKeys && /^\| `[^`]+` \|/ { keyRows++ ; }
END { print keyRows + 0 ; }
