#!/usr/bin/env bash
# ^^^ for syntax checking in the editor only
##
## Behavioural check on the split of the manager screen into parts (S7.4, sketch 14.1): every
## AgentsManagerScreen.*.py and LocalManagerScreen.*.py file is named by its package's
## screen-parts.list, every listed part exists, and no non-loaded .keep copy sits in the manager folder.
## The screen engine is .local's, and the source, deploy and remote packages name their own lists.
## The main LocalManagerScreen.py and the separate help viewer LocalManagerHelpViewer.py are not parts.
## Offline: reads the source tree's own lists only; no operation is called.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigAgents="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigLocal="$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -d "$rigAgents/manager" ] || rigRefuse "the agents manager folder is missing"
[ -d "$rigLocal/manager" ] || rigRefuse "the local manager folder is missing"

rigPass=0
rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
## The file names a screen-parts.list names, in list order.
rigListed(){
	LC_ALL=C awk '!/^[[:space:]]*#/ && NF { print $1 ; }' "$1"
}
## The screen parts the manager folder holds, sorted: the entry file and the separate help viewer are not parts.
rigFiles(){ ## folder, name prefix
	( cd "$1" && LC_ALL=C find . -maxdepth 1 -type f -name '*.py' -print | LC_ALL=C sed -e 's|^\./||' \
		| LC_ALL=C grep -E '^(AgentsManagerScreen|LocalManagerScreen)\.[^/]+\.py$' \
		| while IFS= read -r rigOne ; do [ "$rigOne" = "LocalManagerHelpViewer.py" ] || printf '%s\n' "$rigOne" ; done \
		| LC_ALL=C sort )
}
rigSame(){ ## list text, file names text
	[ "$1" = "$2" ] && echo same || echo "different: $1 / $2"
}

rigAgentsFiles="$( rigFiles "$rigAgents/manager" AgentsManagerScreen )"
rigAgentsList="$( rigListed "$rigAgents/config/screen-parts.list" | LC_ALL=C grep '^AgentsManagerScreen\.' | LC_ALL=C sort )"
rigAssert "every AgentsManagerScreen.*.py file is named by its screen-parts.list" "$( rigSame "$rigAgentsFiles" "$rigAgentsList" )" "same"
rigLocalFiles="$( rigFiles "$rigLocal/manager" LocalManagerScreen )"
rigLocalList="$( rigListed "$rigLocal/config/screen-parts.list" | LC_ALL=C grep '^LocalManagerScreen\.' | LC_ALL=C sort )"
rigAssert "every LocalManagerScreen.*.py file is named by its screen-parts.list" "$( rigSame "$rigLocalFiles" "$rigLocalList" )" "same"

rigMissing=0
while IFS= read -r rigPart ; do
	[ -f "$rigAgents/manager/$rigPart" ] || rigMissing=$(( rigMissing + 1 ))
done < <( rigListed "$rigAgents/config/screen-parts.list" )
rigAssert "every listed agents part exists" "$rigMissing" "0"
rigMissing=0
while IFS= read -r rigPart ; do
	[ -f "$rigLocal/manager/$rigPart" ] || rigMissing=$(( rigMissing + 1 ))
done < <( rigListed "$rigLocal/config/screen-parts.list" )
rigAssert "every listed local part exists" "$rigMissing" "0"
rigAssert "no non-loaded .keep copy sits in either manager folder" "$( find "$rigAgents/manager" "$rigLocal/manager" -maxdepth 1 -name '*.keep' -print | wc -l | tr -d ' ' )" "0"

rigEngineBad=0
for rigOne in Plugins Looks Styles Windows State Layout Cells List Pane ViewTable ViewFeed ViewMarkdown ViewKinds Draw Dialogs Output Keys Terminal Reads Actions Mouse Menus Roots Glance CliForms Settings Pending Consoles ; do
	rigListed "$rigLocal/config/screen-parts.list" | LC_ALL=C grep -xF "LocalManagerScreen.$rigOne.py" > /dev/null || rigEngineBad=$(( rigEngineBad + 1 ))
	rigListed "$rigAgents/config/screen-parts.list" | LC_ALL=C grep -xF "AgentsManagerScreen.$rigOne.py" > /dev/null && rigEngineBad=$(( rigEngineBad + 1 ))
done
rigAssert "the screen engine is .local's: each of its parts is named there and none is named by the agents list" "$rigEngineBad" "0"

rigSiblingMissing=0
for rigSibling in source deploy remote ; do
	[ -f "$MDLT_ORIGIN/myx/myx.distro-$rigSibling/sh-lib/config/screen-parts.list" ] || rigSiblingMissing=$(( rigSiblingMissing + 1 ))
done
rigAssert "each of the three sibling console packages declares its screen-parts.list" "$rigSiblingMissing" "0"

## The sibling consoles' own parts, where they have any: every part file is named in the list, and every listed part is there.
for rigSibling in source deploy remote ; do
	rigSiblingHere="$MDLT_ORIGIN/myx/myx.distro-$rigSibling/sh-lib"
	[ -d "$rigSiblingHere/manager" ] || continue
	rigSiblingFiles="$( cd "$rigSiblingHere/manager" && find . -maxdepth 1 -type f -name '*ManagerScreen.*.py' -print | LC_ALL=C sed -e 's|^\./||' | LC_ALL=C sort )"
	rigSiblingList="$( rigListed "$rigSiblingHere/config/screen-parts.list" | LC_ALL=C grep 'ManagerScreen\.' | LC_ALL=C sort )"
	rigAssert "every $rigSibling ManagerScreen part file is named by its screen-parts.list" "$( rigSame "$rigSiblingFiles" "$rigSiblingList" )" "same"
	rigSiblingMissingPart=0
	while IFS= read -r rigPart ; do
		[ -f "$rigSiblingHere/manager/$rigPart" ] || rigSiblingMissingPart=$(( rigSiblingMissingPart + 1 ))
	done < <( rigListed "$rigSiblingHere/config/screen-parts.list" )
	rigAssert "every listed $rigSibling part exists" "$rigSiblingMissingPart" "0"
done

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN PARTS CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	exit 1
fi
printf 'MANAGER_SCREEN_PARTS: OK (%d assertions, offline)\n' "$rigPass"
