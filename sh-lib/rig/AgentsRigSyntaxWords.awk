## AgentsRigSyntaxWords.awk -- the words of an operation, one a line, from the values of a part's call: takes the input of the part's program on stdin, and the operation by HELP_PATH, HELP_COMMAND and HELP_OPERATION in the environment.
## A value the syntax line does not have is left out. Exit 10 refuses a value, its reason on stderr, and 2 is a fault.
## Use as `LC_ALL=C awk -f AgentsHarnessJsonField.awk -f AgentsRigSyntaxFields.awk -f AgentsRigSyntaxWords.awk`.
BEGIN { jfLibrary = 1 ; }
{ inputText = inputText $0 "\n" ; }
END {
	if ( jfParseText( inputText ) != 0 ) { print "the input is not JSON" > "/dev/stderr" ; exit 2 ; }
	wordFields = syntaxFields( ENVIRON["HELP_PATH"], ENVIRON["HELP_COMMAND"], ENVIRON["HELP_OPERATION"] )
	if ( wordFields < 0 ) { print "no syntax of " ENVIRON["HELP_OPERATION"] " can be read" > "/dev/stderr" ; exit 2 ; }
	for ( wordIndex = 1 ; wordIndex <= wordFields ; wordIndex++ ) {
		wordValue = jfLeaf["arguments.values." syntaxNames[wordIndex]]
		if ( wordValue == "" || ( syntaxKinds[wordIndex] == "flag" && wordValue != "true" ) ) { continue ; }
		if ( wordValue ~ /[\n\r]/ ) { print syntaxNames[wordIndex] " is a text of one line" > "/dev/stderr" ; exit 10 ; }
		if ( syntaxWords[wordIndex] == "" && wordValue ~ /^-/ ) { print syntaxNames[wordIndex] " cannot start with -" > "/dev/stderr" ; exit 10 ; }
		if ( syntaxWords[wordIndex] != "" ) { print syntaxWords[wordIndex] ; }
		if ( syntaxKinds[wordIndex] != "flag" ) { print wordValue ; }
	}
}
