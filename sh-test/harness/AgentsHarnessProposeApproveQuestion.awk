#!/usr/bin/env awk
## Takes a pending record; prints the first line of its question: under `# Question asked`, past the About part and headings.
/^# Question asked$/ { inBody = 1 ; next ; }
inBody && inAbout { if ( ! NF ) { inAbout = 0 ; } ; next ; }
inBody && $0 == "**📌 About**" { inAbout = 1 ; next ; }
inBody && NF && $0 !~ /^#/ { print ; exit ; }
