## AgentsRigPortalProject.awk -- the limited projects as a frame of the rig portal. Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalProject.awk`. A row of a project is `<project> <state> <digest> <who> <date-time>`, a TAB between.
## With no PROJECT_NAME in the environment the input is such rows, and the frame `projects`: {items: [{project, state, digest, fault, who, when}]}.
## With it the first line is the row of that project, and those of AgentsContactsProjectRows.awk follow: the frame `project`, one such object with `rows: [{mark, row}]`, `row` the fields after the mark as a list of texts.
## `fault` says why a project cannot be approved, and `digest` is empty then.
function emitProject(   isFault ) {
	isFault = ( index( $3, "no digest: " ) == 1 )
	printf "\"project\":\"" ; emitText( $1 )
	printf "\",\"state\":\"" ; emitText( $2 )
	printf "\",\"digest\":\"" ; emitText( isFault ? "" : $3 )
	printf "\",\"fault\":\"" ; emitText( isFault ? substr( $3, 12 ) : "" )
	printf "\",\"who\":\"" ; emitText( $4 )
	printf "\",\"when\":\"" ; emitText( $5 )
	printf "\""
}
BEGIN {
	FS = "\t"
	isOne = ( ENVIRON["PROJECT_NAME"] != "" )
	printf "%s", ( isOne ? "{\"command\":\"project\",\"arguments\":{" : "{\"command\":\"projects\",\"arguments\":{\"items\":[" )
}
$0 == "" { next ; }
! isOne {
	printf "%s{", ( rowCount++ ? "," : "" ) ; emitProject() ; printf "}"
	next
}
NR == 1 { emitProject() ; printf ",\"rows\":[" ; next ; }
{
	printf "%s{\"mark\":\"%s\",\"row\":[", ( rowCount++ ? "," : "" ), $1
	for ( fieldAt = 2 ; fieldAt <= NF ; fieldAt++ ) { printf "%s\"", ( fieldAt > 2 ? "," : "" ) ; emitText( $fieldAt ) ; printf "\"" ; }
	printf "]}"
}
END { print "]}}" ; }
