#!/usr/bin/env awk
## Takes -v headText (a `## ` heading of the note template) and the template file.
## Prints the first line inside the code fence under that heading.
$0 == headText { sectionOn = 1 ; next ; }
sectionOn && /^```/ { fenceFlag = ! fenceFlag ; next ; }
sectionOn && fenceFlag && NF { print ; exit ; }
