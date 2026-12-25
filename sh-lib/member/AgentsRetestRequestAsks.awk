#!/usr/bin/env awk

# Takes a retest request file. Gives the number of its `test:` lines, 999999 where it names none but has a `file:` line or is a wording comparison, and 0 where it names nothing.
/^test: ./ { testCount++ ; }
/^file: ./ { hasFile = 1 ; }
/^kind: wording$/ { isWording = 1 ; }
END { print testCount ? testCount : ( ( hasFile || isWording ) ? 999999 : 0 ) ; }
