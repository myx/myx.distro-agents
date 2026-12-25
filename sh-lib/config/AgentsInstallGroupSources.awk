#!/usr/bin/env awk

# Takes `<member> <source folder>` lines, sorted by member. Gives one `<member><TAB><source folders>` row for each member, the folders joined by newlines in the order given.
NF {
	rowMember = $1 ; sub( /^[^ ]+ /, "" ) ; rowSource = $0 ;
	if ( rowMember != heldMember ) { if ( heldMember != "" ) { printf "%s\t%s\n", heldMember, heldSrc ; } ; heldMember = rowMember ; heldSrc = rowSource ; }
	else { heldSrc = heldSrc "\n" rowSource ; } ;
}
END { if ( heldMember != "" ) { printf "%s\t%s\n", heldMember, heldSrc ; } ; }
