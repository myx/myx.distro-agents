## Takes an ask's record; gives the body posted, what follows `# Question asked` and the blank line under it.
seenBody { print ; next ; }
$0 == "# Question asked" { seenBody = 1 ; getline ; }
