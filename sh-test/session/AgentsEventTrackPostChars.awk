## Takes a post's text; gives its length as Slack counts it, in UTF-16 characters, its last newline not part of it.
## LC_ALL=C: a character is its lead byte, and one of four bytes counts as two.
{ lineText = $0 ; gsub( /[\200-\277]/, "", lineText ) ; astralCount = gsub( /[\360-\367]/, "", lineText ) ; charCount += length( lineText ) + 2 * astralCount + 1 ; }
END { print charCount - 1 ; }
