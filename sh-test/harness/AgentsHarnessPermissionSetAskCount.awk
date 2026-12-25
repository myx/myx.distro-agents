## Takes lines and -v wantText; gives how often the text stands in them.
{ restText = $0 ; while ( ( hitAt = index( restText, wantText ) ) > 0 ) { hitCount++ ; restText = substr( restText, hitAt + length( wantText ) ) ; } ; }
END { print hitCount + 0 ; }
