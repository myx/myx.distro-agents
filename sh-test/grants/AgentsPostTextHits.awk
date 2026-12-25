#!/usr/bin/env awk

# Takes a text, with wantText set by -v. Prints how many times wantText stands in it, the matches not overlapping.

{
	restText = $0 ;
	while ( ( findAt = index( restText, wantText ) ) > 0 ) {
		hitCount++ ;
		restText = substr( restText, findAt + length( wantText ) ) ;
	}
}

END { print hitCount + 0 ; }
