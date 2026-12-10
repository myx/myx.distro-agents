## AgentsPermissionHoldsCheck: takes a closed pending-reply record and gives it back with its first
## `status: reply-received` line turned to `status: reply-pending`, as a stopped apply leaves it.
$0 == "status: reply-received" && ! didReopen { print "status: reply-pending" ; didReopen = 1 ; next ; }
{ print ; }
