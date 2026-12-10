## Takes an ask's record; gives the question as asked, every line after its `# Question asked` heading.
seenBody { print ; next ; }
/^# Question asked$/ { seenBody = 1 ; }
