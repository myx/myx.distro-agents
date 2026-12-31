## AgentsRigPortalDashboard.awk -- the rows of LocalTools.ManagerDashboard.include, and those of a chart, as the frame `dashboard-panels` {panels} of the rig portal.
## A panel is {name, label, figures, words, chart}, where `words` stand for a panel with no figure. Only that of `chart <name> <label>` has a chart: figures a day that add up, from the rows of AgentsDispatcherStatsTokenTrend.awk after it.
## A figure is {name, label, value, unit, level, share, limit, warnFrom, badFrom}: unit count|bytes|seconds, level ok|warn|bad, share a percent or null, and the last three numbers in the unit of the value, or null where it has no limit.
## Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalDashboard.awk`.
BEGIN {
	FS = "\t"
	printf "{\"command\":\"dashboard-panels\",\"arguments\":{\"panels\":["
}
## a text whose blanks came as `_`, but for a path, which keeps its own
function emitField( fieldName, fieldText ){
	if ( fieldText == "-" ) { fieldText = "" ; }
	if ( fieldText !~ /\// ) { gsub( /_/, " ", fieldText ) ; }
	printf "\"%s\":\"", fieldName ; emitText( fieldText ) ; printf "\""
}
function closePanel(){
	if ( isOpen ) {
		printf "%s", ( momentCount ? "]" restText "}," : "]," ) ; emitField( "words", panelWords ) ; printf "}"
	}
	isOpen = figureCount = momentCount = sourceCount = 0 ; panelWords = restText = ""
}
function numberOf( fieldText ){ return fieldText ~ /^[0-9]+$/ ? fieldText : "null" }
## the figures of a row from its third field on, one for each day
function figureList(   fieldAt, listText ){
	for ( fieldAt = 3 ; fieldAt <= NF ; fieldAt++ ) { listText = listText ( fieldAt > 3 ? "," : "" ) $fieldAt ; }
	return "\"values\":[" listText "]"
}
$1 == "block" || $1 == "chart" {
	closePanel() ; isOpen = 1
	printf "%s{\"name\":\"%s\",", ( panelCount++ ? "," : "" ), $2 ; emitField( "label", $3 ) ; printf ",\"figures\":["
}
$1 == "figure" {
	printf "%s{\"name\":\"%s\",", ( figureCount++ ? "," : "" ), $3
	emitField( "label", $4 ) ; printf "," ; emitField( "value", $5 ) ; printf "," ; emitField( "unit", $6 ) ; printf "," ; emitField( "level", $7 )
	printf ",\"share\":%s,\"limit\":%s,\"warnFrom\":%s,\"badFrom\":%s}", numberOf( $8 ), numberOf( $9 ), numberOf( $10 ), numberOf( $11 )
}
$1 == "chart-moment" {
	if ( !momentCount++ ) { printf "],\"chart\":{\"measure\":{\"kind\":\"number\",\"addsUp\":\"always\"},\"eachLasts\":\"day\",\"isLastUnfinished\":true,\"moments\":[" ; } else { printf "," ; }
	printf "\"%s\"", $2
}
$1 == "chart-source" {
	printf "%s{\"id\":\"", ( sourceCount++ ? "," : "],\"sources\":[" ) ; emitText( $2 ) ; printf "\",\"name\":\"" ; emitText( $2 == "-" ? "" : $2 ) ; printf "\",%s}", figureList()
}
$1 == "chart-rest" { restText = ",\"leftOut\":{\"sources\":{\"count\":" $2 "," figureList() "}}" ; }
$1 == "lead" { panelWords = $4 ; }
END {
	closePanel()
	print "]}}"
}
