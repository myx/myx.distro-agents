#!/usr/bin/env awk

# Takes a scenario md. Prints it without the `### world/a.md` block of its Conditions section: the heading, the fence and the lines between.

/^## / { secName = $0 ; }
secName == "## Conditions" && $0 == "### world/a.md" { dropFlag = 1 ; next ; }
dropFlag && /^````$/ { dropFlag = 0 ; next ; }
dropFlag { next ; }
{ print ; }
