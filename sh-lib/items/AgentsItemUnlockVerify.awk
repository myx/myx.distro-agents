## Takes with awk -F TAB first the header operations of an unlock (standard input, named `-`: `<op> TAB <header> TAB <value>`), then the note; gives what the note misses of them, joined by `; `, and exits 1:
## a header an upsert set that is absent or holds another value, a header a remove took that is still present, and a note with no complete frontmatter. Appends and defaults are not checked. Gives nothing and exits 0 where all stand.
FNR == 1 { fileNo++ ; }
fileNo == 1 {
	if (!($2 in headerAct)) { headerCount++ ; headerOrder[headerCount] = $2 ; } ;
	if ($1 == "upsert") { headerAct[$2] = "set" ; wantValue[$2] = $3 ; }
	else if ($1 == "remove") { headerAct[$2] = "remove" ; }
	else { headerAct[$2] = "skip" ; } ;
	next ;
}
$0 == "---" { fenceCount++ ; if (fenceCount >= 2) exit ; next ; }
fenceCount == 1 { colonAt = index($0, ": ") ; if (colonAt > 0) { headerName = substr($0, 1, colonAt - 1) ; if (!(headerName in haveValue)) { haveValue[headerName] = substr($0, colonAt + 2) ; } ; } ; next ; }
END {
	if (fenceCount < 2) { printf("the note has no complete frontmatter") ; exit 1 ; } ;
	missSeen = 0 ;
	for (headerAt = 1 ; headerAt <= headerCount ; headerAt++) {
		headerName = headerOrder[headerAt] ;
		if (headerAct[headerName] == "set" && !(headerName in haveValue)) { printf("%s%s: missing, want \"%s\"", (missSeen ? "; " : ""), headerName, wantValue[headerName]) ; missSeen = 1 ; }
		else if (headerAct[headerName] == "set" && haveValue[headerName] != wantValue[headerName]) { printf("%s%s: is \"%s\", want \"%s\"", (missSeen ? "; " : ""), headerName, haveValue[headerName], wantValue[headerName]) ; missSeen = 1 ; }
		else if (headerAct[headerName] == "remove" && (headerName in haveValue)) { printf("%s%s: still present", (missSeen ? "; " : ""), headerName) ; missSeen = 1 ; } ;
	} ;
	exit missSeen ;
}
