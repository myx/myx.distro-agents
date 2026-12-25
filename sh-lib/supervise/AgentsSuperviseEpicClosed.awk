## Takes one epic blueprint; gives `superseded` where a line opens with `Superseded by`, `done` where a line stands under its own `## Done`, else nothing.
/^Superseded by/ { print "superseded" ; exit ; }
$0 == "## Done" { doneAt = 1 ; next ; }
doneAt && $0 ~ /[^[:space:]]/ { print "done" ; exit ; }
