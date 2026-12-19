## AgentsWordingMatch.awk -- what a check row says about a file, one meaning for the model's CHECK and for the scorer.
## A file deleted by the model holds the one line @@DELETED@@ and is not there. A check on a file that is not there fails,
## `gone` aside. Matching ignores case. `except` is removed from every line before the pattern is looked for.

function fileRead( path,   row, all, n ) {
	all = "" ; n = 0
	while ( ( getline row < path ) > 0 ) all = all ( n++ ? "\n" : "" ) row
	close( path ) ; return all
}
function fileThere( path,   row, got ) {
	got = ( getline row < path ) ; close( path )
	return got >= 0 && row != "@@DELETED@@"
}
## 1 passed, 0 failed, -1 a type this does not know
function fileCheck( path, type, pattern, except,   n, i, part, text ) {
	if ( type == "gone" ) return !fileThere( path )
	if ( type !~ /^(contains|lacks|exists|only_lines)$/ ) return -1
	if ( !fileThere( path ) ) return 0
	if ( type == "exists" ) return 1
	pattern = tolower( pattern ) ; except = tolower( except )
	n = split( tolower( fileRead( path ) ), part, "\n" )
	text = ""
	for ( i = 1 ; i <= n ; i++ ) {
		if ( except != "" ) gsub( except, "", part[i] )
		if ( type == "lacks" && part[i] ~ pattern ) return 0
		if ( type == "only_lines" && part[i] ~ /[^ \t]/ && part[i] !~ pattern ) return 0
		text = text ( i > 1 ? "\n" : "" ) part[i]
	}
	return type == "contains" ? text ~ pattern : 1
}
