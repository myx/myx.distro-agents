## Takes the tools' help file, with -v operationName and -v optionText (the common options, spaces apart); gives, each after a space and on one line, the common options the help
## syntax of the operation names as its own parameter. The placeholders of the common options themselves, such as `[--team-member <team-member>]`, do not count.
BEGIN {
	optCount = split( optionText, optName, " " ) ;
	for ( optIndex = 1 ; optIndex <= optCount ; optIndex++ ) { optRe[optName[optIndex]] = "(^|[^A-Za-z0-9-])" optName[optIndex] "([^A-Za-z0-9-]|$)" ; }
}
$1 == "📘" && $4 == operationName { lineText = $0 ; sub( /^[^ ]+ [^ ]+ [^ ]+ [^ ]+ ?/, "", lineText ) ; gotFlag = 1 ; }
/^\t\t--[a-z]/ && $1 == operationName { lineText = $0 ; sub( /^[ \t]*[^ ]+ ?/, "", lineText ) ; gotFlag = 1 ; }
gotFlag && lineText != "" {
	gsub( /\[?--team-member <(team-)?member>\]?/, "", lineText )
	gsub( /\[?--session-id <session-id>\]?/, "", lineText )
	gsub( /\[?--spawn-id <spawn-id>\]?/, "", lineText )
	gsub( /\[?--select-workspace <place-name\|absolute-path>\]?/, "", lineText )
	gsub( /\[?--tooling-origin <spec\|absolute-path>\]?/, "", lineText )
	for ( optIndex = 1 ; optIndex <= optCount ; optIndex++ ) { optionName = optName[optIndex] ; if ( !( optionName in foundSet ) && lineText ~ optRe[optionName] ) { foundSet[optionName] = 1 ; } ; }
	lineText = "" ; gotFlag = 0
}
END { for ( optIndex = 1 ; optIndex <= optCount ; optIndex++ ) { if ( optName[optIndex] in foundSet ) { printf " %s", optName[optIndex] ; } ; } ; printf "\n" ; }
