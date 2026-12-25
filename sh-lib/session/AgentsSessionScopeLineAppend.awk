## Appends one `key: value` line before the closing `---` of a record's front matter, the rest byte for byte. The key and the value come
## through the environment (SCOPE_KEY and SCOPE_VALUE), never -v, so a backslash n in the value stays two characters and no second line is
## injected. A file with no complete front matter passes through unchanged and it exits 1, so a write is never made over a record whose
## shape it did not recognise.
BEGIN { scopeKey = ENVIRON["SCOPE_KEY"] ; scopeValue = ENVIRON["SCOPE_VALUE"] ; }
NR == 1 { if ( $0 != "---" ) { print ; noFront = 1 ; next ; } inFront = 1 ; print ; next ; }
inFront && $0 == "---" { print scopeKey ": " scopeValue ; print ; inFront = 0 ; closedFront = 1 ; next ; }
{ print ; }
END { exit ( noFront || closedFront != 1 ) ? 1 : 0 ; }
