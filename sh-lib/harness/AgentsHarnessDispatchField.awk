## Takes a dispatch item, with the field wanted in the environment MDAT_HARNESS_WANT_FIELD; gives the value of that field of its frontmatter, trimmed on the left, or nothing.
NR == 1 { if ($0 != "---") exit ; next ; }
$0 == "---" { exit ; }
{
	fieldName = ENVIRON["MDAT_HARNESS_WANT_FIELD"]
	if (index($0, fieldName ":") == 1) {
		fieldValue = substr($0, length(fieldName) + 2)
		sub(/^[ \t]+/, "", fieldValue)
		print fieldValue
		exit
	}
}
