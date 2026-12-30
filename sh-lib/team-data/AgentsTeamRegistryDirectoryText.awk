## Reads the member-homes registry and the members registry: three TSV inputs, one row per member path.
BEGIN {
		for (dirIndex = 1;dirIndex <= directoryCount;dirIndex++) {
			dirPath = ARGV[dirIndex] ;sub(/\/$/, "", dirPath)
			dirName = dirPath ;sub(/^.*\//, "", dirName)
			if ( dirName != ""&&dirName != "trash"&&!( dirName in seenNames ) ) { seenNames[dirName] = 1;print dirName "\t" dirPath;}
			ARGV[dirIndex] = ""
		}
}
		FILENAME == ARGV[1] { if ( $1 != ""&&!( $1 in seenNames ) ) { seenNames[$1] = 1;print $1 "\t" $2;} next;}
		FILENAME == homePath { if ( NF >= 2 ) homeNames[$1] = $2;next;}
		NF < 6||$3 == "rules-symlink"||$1 == ""||$1 == "trash"||( $1 in seenNames ) { next;}
		!( $1 in otherPaths ) { otherPaths[$1] = $5;otherKind[$1] = $3;otherHome[$1] = ( ( $1 in homeNames )&&homeNames[$1] == $2 );otherPresent[$1] = ( $6 == "present" );otherOrder[++otherCount] = $1;next;}
		$6 != "present" { next;}
		!otherPresent[$1] { otherPaths[$1] = $5;otherKind[$1] = $3;otherHome[$1] = ( ( $1 in homeNames )&&homeNames[$1] == $2 );otherPresent[$1] = 1;next;}
		otherHome[$1] { next;}
		( $1 in homeNames )&&homeNames[$1] == $2 { otherPaths[$1] = $5;otherKind[$1] = $3;otherHome[$1] = 1;next;}
		otherKind[$1] != "source-symlink"&&$3 == "source-symlink" { otherPaths[$1] = $5;otherKind[$1] = $3;}
		END { for ( orderIndex = 1;orderIndex <= otherCount;orderIndex++ ) print otherOrder[orderIndex] "\t" otherPaths[otherOrder[orderIndex]];}
