## The lines of an item's `## Decisions` sections, in file order. Takes one item file; prints each `- ` line under that heading, up to the next heading.
/^## Decisions[[:space:]]*$/ { inSection = 1 ; next ; }
inSection && /^##? / { inSection = 0 ; }
inSection && /^- / { print ; }
