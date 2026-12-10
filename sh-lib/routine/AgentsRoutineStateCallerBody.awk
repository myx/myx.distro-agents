## Takes a written state record; gives its body, which is the whole text where it opens with no frontmatter.
NR == 1 { if ( $0 == "---" ) { hasFront = 1 ; } ; }
hasFront {
	if ( $0 == "---" ) { fenceCount++ ; next ; }
	if ( fenceCount >= 2 ) { print ; }
	next ;
}
{ print ; }
