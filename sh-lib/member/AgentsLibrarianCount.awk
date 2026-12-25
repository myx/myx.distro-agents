## Takes a file with no \001 byte, and in AGENTS_LIB_OLD a text followed by one `x`; gives how often the text is in it.
BEGIN { RS = "\001" ; oldText = ENVIRON["AGENTS_LIB_OLD"] ; oldText = substr( oldText, 1, length( oldText ) - 1 ) ; }
{ restText = $0 ; while ( ( matchAt = index( restText, oldText ) ) > 0 ) { matchCount++ ; restText = substr( restText, matchAt + length( oldText ) ) ; } ; }
END { print matchCount + 0 ; }
