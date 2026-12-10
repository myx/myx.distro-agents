## For AgentsManagerSessionKillCheck: one operation's entry in the help.md.
## Takes: entryHead (its heading line), then the help.md. Gives: the lines under it, up to the next operation's.
$0 == entryHead { insideEntry = 1 ; next ; }
insideEntry && /^\t\t--/ { exit ; }
insideEntry { print ; }
