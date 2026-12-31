## AgentsRigPortalDashboard.awk -- the rows of LocalTools.ManagerDashboard.include, and those of a chart, as the frame `dashboard-panels` {panels} of the rig portal.
## A panel is {name, label, figures, words, chart}, where `words` stand for a panel with no figure. Only that of `chart <name> <label>` has a chart: figures over time that add up, from the rows of AgentsDispatcherStatsTokenTrend.awk after it.
## Where those rows say what may be asked, the chart has it as `askFields`, and CHART_RECORD, the JSON object that was asked, as `askedFor`. With -v frameName the frame has that name.
## A figure is {name, label, value, unit, level, share, limit, warnFrom, badFrom}: unit count|bytes|seconds, level ok|warn|bad, share a percent or null, and the last three numbers in the unit of the value, or null where it has no limit.
## Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalDashboard.awk`.
BEGIN {
	FS = "\t"
	printf "{\"command\":\"%s\",\"arguments\":{\"panels\":[", ( frameName == "" ? "dashboard-panels" : frameName )
}
## a text whose blanks came as `_`, but for a path, which keeps its own
function emitField( fieldName, fieldText ){
	if ( fieldText == "-" ) { fieldText = "" ; }
	if ( fieldText !~ /\// ) { gsub( /_/, " ", fieldText ) ; }
	printf "\"%s\":\"", fieldName ; emitText( fieldText ) ; printf "\""
}
function closePanel(){
	if ( isOpen ) {
		closeFields()
		printf "%s", ( hasChart ? ( momentCount ? "]" : "" ) restText "}," : "]," ) ; emitField( "words", panelWords ) ; printf "}"
	}
	isOpen = figureCount = hasChart = momentCount = sourceCount = 0 ; panelWords = restText = ""
}
## the end of what may be asked, before the figures or in their place
function closeFields(){
	if ( fieldCount ) { printf "]}],\"askedFor\":%s", ENVIRON["CHART_RECORD"] ; }
	fieldCount = 0
}
function numberOf( fieldText ){ return fieldText ~ /^[0-9]+$/ ? fieldText : "null" }
## the figures of a row from its third field on, one for each moment
function figureList(   fieldAt, listText ){
	for ( fieldAt = 3 ; fieldAt <= NF ; fieldAt++ ) { listText = listText ( fieldAt > 3 ? "," : "" ) $fieldAt ; }
	return "\"values\":[" listText "]"
}
$1 == "block" || $1 == "chart" {
	closePanel() ; isOpen = 1
	printf "%s{\"name\":\"%s\",", ( panelCount++ ? "," : "" ), $2 ; emitField( "label", $3 ) ; printf ",\"figures\":["
}
## the console names folders of its machine, which say nothing to a person at a page
$1 == "figure" && $5 !~ /^\// {
	printf "%s{\"name\":\"%s\",", ( figureCount++ ? "," : "" ), $3
	emitField( "label", $4 ) ; printf "," ; emitField( "value", $5 ) ; printf "," ; emitField( "unit", $6 ) ; printf "," ; emitField( "level", $7 )
	printf ",\"share\":%s,\"limit\":%s,\"warnFrom\":%s,\"badFrom\":%s}", numberOf( $8 ), numberOf( $9 ), numberOf( $10 ), numberOf( $11 )
}
$1 == "chart-lasts" {
	hasChart = 1
	printf "],\"chart\":{\"measure\":{\"kind\":\"number\",\"addsUp\":\"always\"},\"eachLasts\":\"%s\",\"isLastUnfinished\":%s", $2, ( $3 ? "true" : "false" )
}
## a field of the kind `several` is a dimension of the chart: its sources are made of those that are joined
$1 == "chart-field" {
	printf "%s{\"name\":\"%s\",\"kind\":\"%s\",%s\"options\":[", ( fieldCount++ ? "]}," : ",\"askFields\":[" ), $2, $3, ( $3 != "several" ? "\"value\":\"" $4 "\"," ( $3 == "timeSpan" ? "\"takesDates\":true," : "" ) : "\"isDimension\":true," ( $4 == "joined" ? "\"isJoined\":true," : "" ) )
	optionCount = 0
}
$1 == "chart-option" { printf "%s\"", ( optionCount++ ? "," : "" ) ; emitText( $2 ) ; printf "\"" ; }
$1 == "chart-empty" { closeFields() ; printf ",\"state\":\"empty\"" ; }
$1 == "chart-moment" {
	closeFields()
	printf "%s\"%s\"", ( momentCount++ ? "," : ",\"moments\":[" ), $2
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
