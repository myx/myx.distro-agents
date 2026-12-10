#!/usr/bin/env awk

# Takes an item, with REW_OLD and REW_NEW. Prints it with the one occurrence replaced. rc 3 not there, 4 there more than
# once, 5 inside ## Decisions.

{ docText = docText $0 "\n" ; }
END {
	oldText = ENVIRON["REW_OLD"] ; newText = ENVIRON["REW_NEW"] ;
	oldAt = index(docText, oldText) ;
	if ( oldAt == 0 ) { exit 3 ; }
	if ( index(substr(docText, oldAt + length(oldText)), oldText) > 0 ) { exit 4 ; }
	decisionsAt = index(docText, "\n## Decisions\n") ;
	if ( decisionsAt > 0 && oldAt > decisionsAt ) { exit 5 ; }
	printf "%s%s%s", substr(docText, 1, oldAt - 1), newText, substr(docText, oldAt + length(oldText)) ;
}
