## AgentsItemRenameSweep.awk -- the reference sweep of --intern-op-item-rename: every whole occurrence of the old name, prose included, full filename then bare stem; no field whitelist.
## No regex: names arrive via ENVIRON[], never -v (which escape-processes them), and match by index()/substr() with a boundary test on both sides.
## Inputs, all required: ENVIRON MDAT_RENAME_OLD, MDAT_RENAME_NEW (full filenames), MDAT_RENAME_OLD_STEM, MDAT_RENAME_NEW_STEM (without final extension).

function isNameChar(charText) {
	## Enumerated, never a bracket range, whose match depends on collation; `.` counts so a stem before `.<ext>` is no boundary.
	return index("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-.", charText) > 0
}

## `sourceLine` with every whole, boundary-checked occurrence of `fromText` replaced literally by `toText`.
function replaceWhole(sourceLine, fromText, toText,   outText, restText, baseOffset, matchAt, absPos, fromLen, prevOK, nextOK, afterText, nextChar) {
	fromLen = length(fromText)
	if ( fromLen == 0 ) { return sourceLine ; }
	outText = ""
	restText = sourceLine
	baseOffset = 0
	while ( ( matchAt = index(restText, fromText) ) > 0 ) {
		absPos = baseOffset + matchAt

		prevOK = ( absPos == 1 )
		if ( ! prevOK ) { prevOK = ! isNameChar(substr(sourceLine, absPos - 1, 1)) ; }

		afterText = substr(restText, matchAt + fromLen)
		nextOK = ( length(afterText) == 0 )
		if ( ! nextOK ) {
			nextChar = substr(afterText, 1, 1)
			if ( ! isNameChar(nextChar) ) {
				nextOK = 1
			} else if ( nextChar == "." ) {
				## A `.` blocks only when a name character follows (an extension), so sentence punctuation does not; a name before `..` is still skipped.
				nextOK = ( length(afterText) < 2 || ! isNameChar(substr(afterText, 2, 1)) )
			} else {
				nextOK = 0
			}
		}

		if ( prevOK && nextOK ) {
			outText = outText substr(restText, 1, matchAt - 1) toText
		} else {
			## Part of a longer name: emitted untouched.
			outText = outText substr(restText, 1, matchAt - 1) substr(restText, matchAt, fromLen)
		}

		baseOffset = baseOffset + matchAt - 1 + fromLen
		restText = substr(restText, matchAt + fromLen)
	}
	return outText restText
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
	sourceLine = replaceWhole($0, oldFull, newFull)
	sourceLine = replaceWhole(sourceLine, oldStem, newStem)
	print sourceLine
}
