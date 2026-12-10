## For AgentsHarnessWaitCheck: where one reaction fell against the first thread read.
## Takes: wantLine="<ts> <name>", then the fake Slack's two logs, curl.log and reactions, written in
## lockstep with one reactions.add per reactions line.
## Gives: absent, no-read, before-first-read or after-first-read.
FILENAME == ARGV[1] {
	if ( $0 == "reactions.add" ) { reactCount++ ; reactAt[reactCount] = FNR ; }
	if ( $0 == "conversations.replies" && firstRead == 0 ) { firstRead = FNR ; }
	next
}
FILENAME == ARGV[2] {
	lineCount++
	if ( $0 == wantLine && hitAt == 0 ) { hitAt = lineCount ; }
}
END {
	if ( ! hitAt ) { print "absent" ; }
	else if ( firstRead == 0 ) { print "no-read" ; }
	else if ( reactAt[hitAt] < firstRead ) { print "before-first-read" ; }
	else { print "after-first-read" ; }
}
