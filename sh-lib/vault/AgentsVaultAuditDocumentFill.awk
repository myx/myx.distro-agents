#!/usr/bin/env awk
# Fills sh-lib/templates/{audit-item.<type>,vault-item.<type>}.document.format.md from the slots file in VDS_SLOTS via AgentsToolingTemplateFill.awk, loaded first.
# A slot is `key: value`, or a lone `key:` followed by indented lines up to the next column-0 `key:`.
# Exit 3: the template lacks its document block. Exit 4: the slots file cannot be read.

## A multi-line value without edge blank lines and common indentation; a single-line value unchanged.
function vdsClean( v,    lines, n, i, first, last, min, indent, line, out ) {
	n = split( v, lines, "\n" )
	first = 1 ; last = n
	while ( first <= n && lines[first] ~ /^[[:space:]]*$/ ) first++
	while ( last >= first && lines[last] ~ /^[[:space:]]*$/ ) last--
	if ( first > last ) return ""
	min = -1
	for ( i = first ; i <= last ; i++ ) {
		if ( lines[i] ~ /^[[:space:]]*$/ ) continue
		indent = 0
		while ( indent < length( lines[i] ) && ( substr( lines[i], indent + 1, 1 ) == " " || substr( lines[i], indent + 1, 1 ) == "\t" ) ) indent++
		if ( min < 0 || indent < min ) min = indent
	}
	if ( min <= 0 ) {
		out = ""
		for ( i = first ; i <= last ; i++ ) out = out ( i > first ? "\n" : "" ) lines[i]
		return out
	}
	out = ""
	for ( i = first ; i <= last ; i++ ) {
		line = lines[i]
		if ( i > first ) out = out "\n"
		out = out ( line ~ /^[[:space:]]*$/ ? line : substr( line, min + 1 ) )
	}
	return out
}

## The slots, read from VDS_SLOTS into slot[name].
function vdsRead( file,    line, key, val, cur, first ) {
	cur = "" ; first = 1
	while ( ( getline line < file ) > 0 ) {
		if ( line ~ /^[a-z][a-z0-9-]*:[[:space:]]*$/ ) {
			## `key:` alone: a multi-line slot, its value the indented lines that follow.
			key = line ; sub( /:.*$/, "", key )
			slot[key] = "" ; cur = key ; first = 1
		} else if ( line ~ /^[a-z][a-z0-9-]*:[[:space:]]/ ) {
			## `key: value`: a single-line slot.
			key = line ; sub( /:.*$/, "", key )
			val = line ; sub( /^[a-z][a-z0-9-]*:[[:space:]]*/, "", val )
			slot[key] = val ; cur = "" ; first = 1
		} else if ( cur != "" && ( line ~ /^[[:space:]]/ || line ~ /^[[:space:]]*$/ ) ) {
			## an indented or blank line of the open multi-line slot.
			slot[cur] = slot[cur] ( first ? "" : "\n" ) line ; first = 0
		} else {
			cur = "" ; first = 1
		}
	}
	close( file )
	for ( key in slot ) slot[key] = vdsClean( slot[key] )
}

## The slot for AgentsToolingTemplateFill.awk: from the slots file, else VDS_<name> from the environment unless the name has a hyphen.
function ttSlot( name ) {
	if ( name in slot ) return slot[name]
	if ( ( "VDS_" name ) in ENVIRON ) return ENVIRON["VDS_" name]
	return ""
}

BEGIN {
	if ( ! ttRead( ARGV[1] ) ) exit 3
	if ( ! ( ( "Skeleton" SUBSEP "document" ) in ttHas ) ) exit 3
	if ( ENVIRON["VDS_SLOTS"] != "" ) vdsRead( ENVIRON["VDS_SLOTS"] )
	print ttFill( ttBlock["Skeleton", "document"] )
	exit 0
}
