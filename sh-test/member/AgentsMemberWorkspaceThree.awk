## For the member workspace checks: a record's or item's three workspaces and how many lines hold each: e/p/m n/n/n.
## Takes (with -F ': '): the file.
$1 == "executing-workspace" { executingName = $2 ; executingCount++ ; }
$1 == "paying-workspace" { payingName = $2 ; payingCount++ ; }
$1 == "member-workspace" { memberName = $2 ; memberCount++ ; }
END { printf "%s/%s/%s %d/%d/%d", executingName, payingName, memberName, executingCount, payingCount, memberCount ; }
