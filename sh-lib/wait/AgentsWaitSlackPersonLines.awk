#!/usr/bin/env awk

# Takes -v dmIdentity, the environment ASKED_PERSON and a rendering of a direct conversation. Gives its messages without the `## target=` first line: all of them where dmIdentity is not `bot`, else only those whose author (field 2) is ASKED_PERSON.
NR == 1 && /^## target=/ { next ; }
/^[0-9]+\.[0-9]+ \| / { split( $0, lineFields, " \\| " ) ; keepLine = ( dmIdentity != "bot" || lineFields[2] == ENVIRON["ASKED_PERSON"] ) ; }
keepLine { print ; }
