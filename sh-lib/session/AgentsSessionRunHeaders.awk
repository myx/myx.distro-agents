## Takes the run records, ENVIRON["MDAT_HEADER_RUNS"] (the run ids in the order of the records, spaces apart); gives `<run id> TAB <n> TAB <key> TAB <value>` for
## each frontmatter line of each record, in the order it stands.
BEGIN {
	OFS = "\t" ; runTotal = split(ENVIRON["MDAT_HEADER_RUNS"], runWords, " ") ;
	for (runAt = 1 ; runAt <= runTotal ; runAt++) { if (runWords[runAt] != "") headerRun[++runCount] = runWords[runAt] ; }
}
FNR == 1 { do fileAt++ ; while (ARGV[fileAt] != FILENAME && fileAt < ARGC) ; fenceDepth = 0 ; headerAt = 0 ; }
$0 == "---" { if (++fenceDepth >= 2) nextfile ; next ; }
fenceDepth != 1 { next ; }
{
	colonAt = index($0, ":") ;
	if (colonAt < 2) next ;
	valueText = substr($0, colonAt + 1) ; gsub(/^[ \t]+|[ \t\r]+$/, "", valueText) ;
	print headerRun[fileAt], ++headerAt, substr($0, 1, colonAt - 1), valueText ;
}
