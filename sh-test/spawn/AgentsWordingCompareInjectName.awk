#!/usr/bin/env awk

# Takes a scenario md, with tmpDir set by -v. Prints it with the first `#### world/a.md` case block of its Cases section turned into a case file whose name
# holds an apostrophe and a shell command that would write tmpDir/WROTE, naming the reference file as its body.

BEGIN { quoteChar = "'" ; headLine = "#### world/z" quoteChar ";touch " tmpDir "/WROTE;echo " quoteChar ; }
/^## / { secName = $0 ; }
secName == "## Cases" && $0 == "#### world/a.md" && !doneFlag { doneFlag = 1 ; print headLine ; print "Same as reference: world/a.md" ; dropFlag = 1 ; next ; }
dropFlag && /^````/ { dropFlag = 0 ; next ; }
dropFlag { next ; }
{ print ; }
