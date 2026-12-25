## Takes a staged awk file, then its base; gives `<staged> <base>`: how many lines of each have a `}` after code with no `;` or brace before it, strings and comments left out.
FNR == 1 { fileAt++ ; }
{
	lineText = $0 ; gsub( /"([^"\\]|\\.)*"/, "", lineText ) ; sub( /#.*/, "", lineText )
	if ( lineText ~ /[^;{}[:space:]][[:space:]]*}/ ) hitCount[fileAt]++
}
END { print hitCount[1] + 0, hitCount[2] + 0 ; }
