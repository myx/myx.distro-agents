## Takes `grep -H` lines `<record path>:parent-spawn-id: <id>`, with -v childDir (the folder of the lists) and -v childSpawned (the spawned folder with its last `/`); appends the record path, relative to the
## spawned folder, to the list `<childDir>/<parent id>` of each, a line each. A line with no such marker, and a parent id that is empty, `.`, `..` or could name another file, is skipped.
## A list that cannot be opened ends awk non-zero by itself.
{
	markAt = index( $0, ":parent-spawn-id: " )
	if ( !markAt ) next
	childFile = substr( $0, 1, markAt - 1 )
	childParent = substr( $0, markAt + 18 )
	if ( childParent == "" || childParent == "." || childParent == ".." || index( childParent, "/" ) ) next
	if ( index( childFile, childSpawned ) == 1 ) childFile = substr( childFile, length( childSpawned ) + 1 )
	childList = childDir "/" childParent
	print childFile >> childList
	close( childList )
}
