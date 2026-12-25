## Takes an epic file, then the build brief template, with -v spanFirst and -v spanLast (the lines of the feature in the epic) and in the environment BRIEF_EPIC (the epic's name) and BRIEF_FEATURE (the feature id);
## gives the template's skeleton, the fenced block under `# Skeleton`, with `{{epic-file}}`, `{{feature-id}}` and `{{feature-text}}` filled by a literal replace. The values come through ENVIRON, which -v would
## backslash-decode, and no character of a feature's text is read as a pattern. Exits 1 with a word on stderr where the template holds no closed skeleton block.
function slotFill(lineText, slotName, slotValue,   slotAt, filledText) {
	filledText = ""
	while ( ( slotAt = index( lineText, slotName ) ) > 0 ) {
		filledText = filledText substr( lineText, 1, slotAt - 1 ) slotValue
		lineText = substr( lineText, slotAt + length( slotName ) )
	}
	return filledText lineText
}
FNR == NR { if ( FNR >= spanFirst && FNR <= spanLast ) featureText = featureText ( featureText == "" ? "" : "\n" ) $0 ; next ; }
$0 == "# Skeleton" { inSkeleton = 1 ; next ; }
inSkeleton && $0 == "```" { if ( fenced ) { closed = 1 ; exit ; } fenced = 1 ; next ; }
fenced {
	lineText = slotFill( $0, "{{epic-file}}", ENVIRON["BRIEF_EPIC"] )
	lineText = slotFill( lineText, "{{feature-id}}", ENVIRON["BRIEF_FEATURE"] )
	print slotFill( lineText, "{{feature-text}}", featureText )
}
END { if ( ! closed ) { print "⛔ ERROR: the build brief template holds no closed skeleton block" > "/dev/stderr" ; exit 1 ; } ; }
