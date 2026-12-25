## Takes board items; gives `<item name> <owner>` from each one's frontmatter `owner:` line.
FNR == 1 { fenceCount = 0 ; fileId = FILENAME ; sub( /.*\//, "", fileId ) ; sub( /\.md$/, "", fileId ) ; }
$0 == "---" { if ( ++fenceCount > 1 ) { nextfile ; } next ; }
fenceCount == 1 && index( $0, "owner: " ) == 1 { print fileId " " substr( $0, 8 ) ; nextfile ; }
