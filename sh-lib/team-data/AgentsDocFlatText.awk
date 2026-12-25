## Takes a document; gives its text as one line of words, a space after the last. Marks of bold and code are dropped, line breaks and runs of
## blanks become one space, so a name that wraps over two lines of the document is found as one.
{ gsub( /[`*]/, "" ) ; flatText = ( flatText == "" ? $0 : flatText " " $0 ) ; }
END { gsub( /[ \t]+/, " ", flatText ) ; print flatText " " ; }
