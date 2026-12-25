## Takes a feature's check text (`key: value` lines), with -v featureName and -v partName; gives the state of that part: installed, not-installed, unsupported or broken; exits 1 where the feature has no such part.
## A part's own `part.<name>.state` line wins, then an engine's `engine.<kind>.state` for `<kind>-engine`; a feature with no parts is its own one part, named as the feature without `setup.feature-`, by its first value.
function normState( stateText ) {
	if ( stateText == "installed" ) { return "installed" ; }
	if ( stateText == "not installed" ) { return "not-installed" ; }
	if ( stateText == "not supported here" ) { return "unsupported" ; }
	return "broken"
}
{
	colonIndex = index( $0, ": " ) ; if ( colonIndex == 0 ) { next ; }
	keyName = substr( $0, 1, colonIndex - 1 ) ; valueText = substr( $0, colonIndex + 2 )
	lineCount++
	if ( firstValue == "" && ( valueText == "installed" || valueText == "not installed" || valueText == "broken" || valueText == "not supported here" ) ) { firstValue = valueText ; next ; }
	if ( keyName ~ /^part\..*\.part$/ ) { partMap[substr( keyName, 6, length( keyName ) - 10 )] = valueText ; anyPartsFlag = 1 ; }
	if ( keyName == "part." partName ".state" ) { foundState = normState( valueText ) ; }
	if ( keyName ~ /^engine\.[a-z]+\.state$/ ) {
		engineName = substr( keyName, 8, length( keyName ) - 13 )
		if ( partName == engineName "-engine" ) { foundState = ( valueText == "running" || valueText == "stopped" ) ? "installed" : ( valueText == "absent" ? "not-installed" : "broken" ) ; }
	}
}
END {
	if ( foundState != "" ) { print foundState ; exit 0 ; }
	if ( anyPartsFlag ) { exit 1 ; }
	oneName = featureName ; sub( /^setup\.feature-/, "", oneName )
	if ( partName != oneName || lineCount == 0 ) { exit 1 ; }
	print normState( firstValue )
}
