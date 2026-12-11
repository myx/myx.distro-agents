## AgentsApplyReportCheck.awk -- a report that says a file was applied names that file, its workspace, and reads it
## back. A file is named by an absolute path or by a place path, `<place>:<relative path>`; a relative path names no
## tree. The workspace is named by that place path itself, which is a tree, or by a `workspace: <name>` field.
## Reads text on stdin. Silent and exit 0 when every such line carries all three; one fault line per violation and
## exit 1 otherwise. Three fault kinds: applied-without-file-path, applied-without-workspace,
## applied-without-read-back. A line claiming no apply, and a line naming no file, are not measured: ordinary
## status talk is left alone. The words are matched whatever their case, because a report opens a sentence with them.

BEGIN {
	applyWords = "applied|landed|put in place|fixed|wrote back|written back|written to|wrote to"
	readWords = "cmp|cksum|sha1|sha2|sha256|sha512|md5|hash|read back|read-back|reads back|readback"
	faultCount = 0
}

{
	lowerLine = tolower( $0 )
	if ( lowerLine !~ applyWords ) next
	if ( $0 !~ /[A-Za-z0-9_.-]+\.[A-Za-z]/ && $0 !~ /:[0-9]+/ && $0 !~ /(^|[ \t(\[`'"<>])\/[^ \t]*\// ) next
	if ( $0 !~ /(^|[ \t(\[`'"<>])(\/[^ \t]*\/|[A-Za-z0-9][A-Za-z0-9._-]*:[^ \t\/:][^ \t:]*\/)/ ) { printf "applied-without-file-path: %s\n", $0 ; faultCount = 1 ; }
	if ( lowerLine !~ /(^|[ \t(\[`'"<>])workspace:[ \t]*[A-Za-z0-9][A-Za-z0-9._+-]*/ && $0 !~ /(^|[ \t(\[`'"<>])[A-Za-z0-9][A-Za-z0-9._-]*:[^ \t\/:][^ \t:]*\// ) { printf "applied-without-workspace: %s\n", $0 ; faultCount = 1 ; }
	if ( lowerLine !~ readWords ) { printf "applied-without-read-back: %s\n", $0 ; faultCount = 1 ; }
}

END { exit ( faultCount ? 1 : 0 ) ; }
