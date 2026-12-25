#!/usr/bin/env awk

# One `http` frame of a rig client on standard input, read in one pass after AgentsHarnessJsonField.awk (-f it first, LC_ALL=C):
#   -v framePart=head                              prints the provider, the method and the path, a line each, an empty line for a field the frame lacks.
#   -v framePart=rest -v workFolder=<folder> -v allowNames=<csv>   writes <folder>/body and <folder>/headers (`name: value`, the allowed names only, lowercase, at most 40),
#                                             prints the size of the body in bytes.
# rc 1, nothing printed, when the frame does not parse.

BEGIN {
	jfLibrary = 1 ;
	jfDocReset() ;
	if ( framePart == "rest" ) { printf "" > ( workFolder "/body" ) ; printf "" > ( workFolder "/headers" ) ; }
}

{
	jfDocLine($0) ;
}

function jfNodeHook(hookPath, hookType, hookValue, hookFrom, hookTo,   hookAt, hookName, hookText) {
	if ( hookType != "s" ) { return ; }
	hookText = ( index( hookValue, "\n" ) > 0 ? "" : hookValue ) ;
	if ( framePart == "head" ) {
		if ( hookPath == "providerName" ) { headProvider = hookText ; }
		else if ( hookPath == "httpMethod" ) { headMethod = hookText ; }
		else if ( hookPath == "requestPath" ) { headPath = hookText ; }
		return ;
	}
	if ( hookPath == "bodyText" ) { printf "%s", hookValue > ( workFolder "/body" ) ; bodySize = length( hookValue ) ; return ; }
	if ( hookPath !~ /^headerLines\.[0-9]+$/ || substr( hookPath, 13 ) + 0 >= 40 ) { return ; }
	hookAt = index( hookValue, ": " ) ;
	hookName = tolower( substr( hookValue, 1, hookAt - 1 ) ) ;
	hookText = substr( hookValue, hookAt + 2 ) ;
	if ( hookAt == 0 || hookName !~ /^[a-z0-9-]+$/ || index( "," allowNames ",", "," hookName "," ) == 0 || hookText ~ /[\r\n"]/ ) { return ; }
	printf "%s: %s\n", hookName, hookText > ( workFolder "/headers" ) ;
}

END {
	if ( jfDocConsume() != 0 ) { exit 1 ; }
	if ( framePart == "head" ) { printf "%s\n%s\n%s\n", headProvider, headMethod, headPath ; }
	else { printf "%d\n", bodySize ; }
}
