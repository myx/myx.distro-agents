#!/usr/bin/env awk

# Every message a Wait shows from a person outside the team carries who the person is, `[sender: <what the contact store says>]`, on the
# message's own head line, right after the two fields every reader already parses (<ts> | <user> |). The store's answer is made by the tooling,
# once for each account, so a run never starts from a bare Slack id and never has to remember to look: a sender with no record reads
# `no record: do not address by name, escalate`, which is the whole instruction for that sender.
#
# -v labelMapFile=<file>    rows `<slack id><TAB><label>` for the accounts the store knows
# -v ownerId=<id>           the human-owner's account, which is never marked
#
# Read on stdin, printed on stdout, every line kept in its place. A team post (its text names a member as `*_member_*`) and the owner's own
# messages are printed as they stand. A head whose author is no Slack account id is printed as it stands: a sender is never invented.

BEGIN {
	while ( ( getline rowText < labelMapFile ) > 0 ) {
		tabAt = index(rowText, "\t") ;
		if (tabAt > 1) { knownLabel[substr(rowText, 1, tabAt - 1)] = substr(rowText, tabAt + 1) ; }
	}
	close(labelMapFile) ;
}

{
	if ( $0 ~ /^[0-9]+\.[0-9]+ \| U[A-Z0-9]+ \|/ && match($0, /^[0-9]+\.[0-9]+ \| [^|]* \|/) ) {
		headEnd = RLENGTH ;
		headText = substr($0, 1, headEnd) ;
		senderId = headText ;
		sub(/^[0-9]+\.[0-9]+ \| /, "", senderId) ;
		sub(/ \|$/, "", senderId) ;
		## A team post names its member in the header, as `*_member_*` now and as `member @handle` in the older form: either is no outsider.
		if ( senderId != ownerId && $0 !~ /\*_[a-z0-9-]+_\*/ && $0 !~ /(magic|keeper|partner|client)-[a-z0-9-]+\*?_?\*? @[a-z0-9]+/ ) {
			labelText = ( senderId in knownLabel ) ? knownLabel[senderId] : "no record: do not address by name, escalate" ;
			print headText " [sender: " labelText "]" substr($0, headEnd + 1) ;
			next ;
		}
	}
	print ;
}
