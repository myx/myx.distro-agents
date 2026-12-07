## AgentsItemRenameSweep.awk -- the reference sweep of --intern-op-item-rename: every whole occurrence of the old name, prose included, full filename then bare stem; no field whitelist.
## No regex: names arrive via ENVIRON[], never -v (which escape-processes them), and match by index()/substr() with a boundary test on both sides.
## Inputs, all required: ENVIRON MDAT_RENAME_OLD, MDAT_RENAME_NEW (full filenames), MDAT_RENAME_OLD_STEM, MDAT_RENAME_NEW_STEM (without final extension).

function isNameChar(c) {
	## Enumerated, never a bracket range, whose match depends on collation; `.` counts so a stem before `.<ext>` is no boundary.
	return index("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-.", c) > 0
}

## `line` with every whole, boundary-checked occurrence of `from` replaced literally by `to`.
function replaceWhole(line, from, to,   out, rest, base, p, absP, fromLen, prevOK, nextOK, after, nextChar) {
	fromLen = length(from)
	if ( fromLen == 0 ) { return line ; }
	out = ""
	rest = line
	base = 0
	while ( ( p = index(rest, from) ) > 0 ) {
		absP = base + p

		prevOK = ( absP == 1 )
		if ( ! prevOK ) { prevOK = ! isNameChar(substr(line, absP - 1, 1)) ; }

		after = substr(rest, p + fromLen)
		nextOK = ( length(after) == 0 )
		if ( ! nextOK ) {
			nextChar = substr(after, 1, 1)
			if ( ! isNameChar(nextChar) ) {
				nextOK = 1
			} else if ( nextChar == "." ) {
				## A `.` blocks only when a name character follows (an extension), so sentence punctuation does not; a name before `..` is still skipped.
				nextOK = ( length(after) < 2 || ! isNameChar(substr(after, 2, 1)) )
			} else {
				nextOK = 0
			}
		}

		if ( prevOK && nextOK ) {
			out = out substr(rest, 1, p - 1) to
		} else {
			## Part of a longer name: emitted untouched.
			out = out substr(rest, 1, p - 1) substr(rest, p, fromLen)
		}

		base = base + p - 1 + fromLen
		rest = substr(rest, p + fromLen)
	}
	return out rest
}

BEGIN {
	oldFull = ENVIRON["MDAT_RENAME_OLD"]
	newFull = ENVIRON["MDAT_RENAME_NEW"]
	oldStem = ENVIRON["MDAT_RENAME_OLD_STEM"]
	newStem = ENVIRON["MDAT_RENAME_NEW_STEM"]
	## All four are required and stems are never derived here: a missing stem would silently skip every bare-stem reference.
	if ( length(oldFull) == 0 || length(newFull) == 0 || length(oldStem) == 0 || length(newStem) == 0 ) {
		print "AgentsItemRenameSweep.awk: all four of MDAT_RENAME_OLD, MDAT_RENAME_NEW, MDAT_RENAME_OLD_STEM, MDAT_RENAME_NEW_STEM must be set (stems are never derived here -- see this file's own BEGIN note)" > "/dev/stderr"
		exit 1
	}
}

{
	## Full name first for readability only: the boundary test makes both orders give the same output.
	line = replaceWhole($0, oldFull, newFull)
	line = replaceWhole(line, oldStem, newStem)
	print line
}
