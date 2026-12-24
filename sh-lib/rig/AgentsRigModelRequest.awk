#!/usr/bin/env awk

# One `http` frame of a rig client on standard input, read in one pass after AgentsHarnessJsonField.awk (-f it first, LC_ALL=C):
#   -v part=head                              prints the provider, the method and the path, a line each, an empty line for a field the frame lacks.
#   -v part=rest -v work=<folder> -v allow=<csv>   writes <folder>/body and <folder>/headers (`name: value`, the allowed names only, lowercase, at most 40),
#                                             prints the size of the body in bytes.
# rc 1, nothing printed, when the frame does not parse.

BEGIN {
	jfLibrary = 1 ;
	jfDocReset() ;
	if ( part == "rest" ) { printf "" > ( work "/body" ) ; printf "" > ( work "/headers" ) ; }
}

{
	jfDocLine($0) ;
}

function jfNodeHook(hookPath, hookType, hookValue, hookFrom, hookTo,   hookAt, hookName, hookText) {
	if ( hookType != "s" ) { return ; }
	hookText = ( index( hookValue, "\n" ) > 0 ? "" : hookValue ) ;
	if ( part == "head" ) {
		if ( hookPath == "providerName" ) { headProvider = hookText ; }
		else if ( hookPath == "httpMethod" ) { headMethod = hookText ; }
		else if ( hookPath == "requestPath" ) { headPath = hookText ; }
		return ;
	}
	if ( hookPath == "bodyText" ) { printf "%s", hookValue > ( work "/body" ) ; bodySize = length( hookValue ) ; return ; }
	if ( hookPath !~ /^headerLines\.[0-9]+$/ || substr( hookPath, 13 ) + 0 >= 40 ) { return ; }
	hookAt = index( hookValue, ": " ) ;
	hookName = tolower( substr( hookValue, 1, hookAt - 1 ) ) ;
	hookText = substr( hookValue, hookAt + 2 ) ;
	if ( hookAt == 0 || hookName !~ /^[a-z0-9-]+$/ || index( "," allow ",", "," hookName "," ) == 0 || hookText ~ /[\r\n"]/ ) { return ; }
	printf "%s: %s\n", hookName, hookText > ( work "/headers" ) ;
}

END {
	if ( jfDocConsume() != 0 ) { exit 1 ; }
	if ( part == "head" ) { printf "%s\n%s\n%s\n", headProvider, headMethod, headPath ; }
	else { printf "%d\n", bodySize ; }
}
