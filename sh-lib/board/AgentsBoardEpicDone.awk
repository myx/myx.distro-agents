#!/usr/bin/env awk

# Takes -v epicName and an epic document. Gives `<epicName><TAB><line>` for each `- S<digit>` line under its `## Done` heading.
/^## / { doneFlag = ( $0 ~ /^## Done[ \t]*$/ ) ; next ; }
doneFlag && /^- S[0-9]/ { print epicName "\t" $0 ; }
