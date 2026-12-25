## Takes a staged shell file, then its base; gives `added` where the staged file holds more places that write by hand under the system temp folder, or more in-place `sed -i`, than its base, comments left out.
{
	fileAt = ( FILENAME == ARGV[1] ) ? 1 : 2 ; lineText = $0 ; sub( /(^|[[:space:]])#.*/, "", lineText )
	if ( lineText ~ /\/tm[p]\// ) tmpCount[fileAt]++
	if ( lineText ~ /sed[[:space:]]+(-[^[:space:]]+[[:space:]]+)*-i([[:space:]]|$)/ ) sedCount[fileAt]++
}
END { if ( tmpCount[1] > tmpCount[2] || sedCount[1] > sedCount[2] ) print "added" ; }
