## Takes dispatch items, with the id wanted in the environment MDAT_HARNESS_WANT_ID; gives `own <item>` for an item whose first spawn-id is the id, `sole <item>` for one whose session-id is
## it and names no spawn, `shared <item>` for one whose session-id is it and names another spawn. Only the frontmatter is read, the first session-id and the first spawn-id of each.
function itemSaid() {
	if ( itemFile == "" ) { return ; }
	if ( itemSpawn == wantId ) { print "own " itemFile ; }
	else if ( itemSession == wantId ) { print ( itemSpawn == "" ? "sole " : "shared " ) itemFile ; }
	itemFile = "" ;
}
BEGIN { wantId = ENVIRON["MDAT_HARNESS_WANT_ID"] "" ; }
FNR == 1 { itemSaid() ; itemFile = FILENAME ; itemSpawn = "" ; itemSession = "" ; inFront = ($0 == "---") ; next ; }
!inFront { next ; }
$0 == "---" { inFront = 0 ; next ; }
/^session-id:/ && itemSession == "" { itemSession = $0 ; sub(/^session-id:[ \t]*/, "", itemSession) ; itemSession = itemSession "" ; }
/^spawn-id:/ && itemSpawn == "" { itemSpawn = $0 ; sub(/^spawn-id:[ \t]*/, "", itemSpawn) ; itemSpawn = itemSpawn "" ; }
END { itemSaid() ; }
