#!/usr/bin/env bash
## Behavioural check on the gate by product, run rather than read: a board item names CDCI projects (`mdsc-select-projects`, `mdsc-project-selector`), a project belongs to products (`Declares: magic-team:product:<id>`
## in its `project.inf`), and a contact reads the item where its tier at one product of each project the item names is enough, else where the contact holds a grant. A project in no product, and an item that names no
## project, are read at the team tier, and so is an item that is not there. An item whose projects cannot be read is refused. Over a stand-in carrier, the rig’s helper run in the rig, which is a small workspace of
## five projects; no network. Held:
##   1. one product of each project is enough: a contact with the tier at one of the two products of a project reads the item; a contact whose tier at the only product is too low is refused, the product named
##   2. the tier at a product stands above the tier at the team, in both ways: a contact low at the team and admin at the product reads, and a contact admin at the team and low at the product does not
##   3. a project in no product, an item with no key and an item that is not there are read at the team tier; a project that declares `rmm20` is no `rmm2`
##   4. an item that names a project by a selector (`--select-declares`) is read by the projects the selector gives
##   5. an item whose selector the rig does not hold (a word outside the selector family) is refused as `unreadable`
##   6. a listing is not an item: it needs the team tier
## Offline; only the rig’s own trees are written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigPackage="${rigHere%/sh-lib}"
rigTool="$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh"
rigTools="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigItems="$rigPackage/sh-scripts/DistroAgentsItems.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] && [ -f "$rigTools" ] && [ -f "$rigItems" ] || rigRefuse "the tool is not at the origin this workspace resolves"
rigKeygen="$( PATH=/usr/bin:/bin command -v ssh-keygen )" || rigRefuse "this machine has no ssh-keygen"
rigCommon="$( command -v myx.common )" || rigRefuse "myx.common is not on the path of this check"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigProductGateCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigHoldersEnd "$rigTmp" ; chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigAcct="$( id -un 2> /dev/null )" || rigAcct="unknown"
rigAcct="$( printf '%s' "$rigAcct" | LC_ALL=C tr -s ' \t\r\n' '_' )"
rigSide(){ ## side, [url] -- a workspace of that name: its tree, the owner’s console account, the URL where one is given, and a member the rig can name
	mkdir -p "$rigTmp/$1/ws/.local/.agents" "$rigTmp/$1/ws/.local/agents" "$rigTmp/$1/ws/.local/temp" "$rigTmp/$1/home" "$rigTmp/$1/data"
	printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n%s' "$rigAcct" "${2:+MDAT_RIG_URL=$2
}" > "$rigTmp/$1/ws/.local/.agents/magic-team.agent.env"
	mkdir -p "$rigTmp/$1/ws/.local/agents/members/keeper-x"
	printf -- '---\nname: keeper-x\ndescription: rig member\n---\n' > "$rigTmp/$1/ws/.local/agents/members/keeper-x/SKILL.md"
	printf 'rig\n' > "$rigTmp/$1/ws/.local/agents/members/keeper-x/keeper-x.basic.md"
}
rigPath="$rigTmp/bin:${rigCommon%/*}:/usr/bin:/bin:/usr/sbin:/sbin" rigIn=""
rigAs(){ ## side, mode, words... -- one call as a clean child of that side, on the PATH rigPath: stdout in out, stderr in err
	local asSide="$1" asMode="$2" ; shift 2
	( cd "$rigTmp/$asSide/ws" && env -i MDAT_WORKSPACE_MODE="$asMode" HOME="$rigTmp/$asSide/home" PATH="$rigPath" MMDAPP="$rigTmp/$asSide/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/$asSide/data" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < "${rigIn:-/dev/null}"
	rigRc=$?
}
rigSide rig
## the five projects of the rig’s workspace
mkdir -p "$rigTmp/rig/ws/source/myx"
printf 'Name: myx\n' > "$rigTmp/rig/ws/source/myx/repository.inf"
rigProject(){ ## name, the declares... -- a project of the namespace, with those declares
	local projName="$1" projDeclare ; shift
	mkdir -p "$rigTmp/rig/ws/source/myx/$projName"
	{ printf 'Name: myx/%s\n' "$projName" ; if [ $# -gt 0 ] ; then printf 'Declares:' ; for projDeclare in "$@" ; do printf ' \\\n\t%s' "$projDeclare" ; done ; printf '\n' ; fi ; } > "$rigTmp/rig/ws/source/myx/$projName/project.inf"
}
rigProject proj.one magic-team:product:rmm2 magic-team:product:alpha
rigProject proj.two magic-team:product:rmm20
rigProject proj.three
rigProject proj.four magic-team:product:rmm2
rigClients="ada bob cleo"
for rigClient in $rigClients ; do
	rigSide "client-$rigClient" "ssh://rig-client@rig.example"
	rigAs "client-$rigClient" rig-client bash "$rigTools" --manager-keys-generate rig-client
	[ "$rigRc" = 0 ] || rigRefuse "the key of client $rigClient could not be made: $( cat "$rigTmp/err" )"
done
rigAs rig team-rig bash "$rigTool" --collect-product --id rmm2 --name RMM2
rigAs rig team-rig bash "$rigTool" --collect-product --id alpha --name Alpha
rigAs rig team-rig bash "$rigTool" --collect-contact --id ada --name Ada --email ada@example.org --tier tier-contact --scope-tier rmm2=tier-admin --reached-by keeper-x
rigAs rig team-rig bash "$rigTool" --collect-contact --id bob --name Bob --email bob@example.org --tier tier-admin --scope-tier rmm2=tier-client --reached-by keeper-x
rigAs rig team-rig bash "$rigTool" --collect-contact --id cleo --name Cleo --email cleo@example.org --tier tier-admin --reached-by keeper-x
for rigClient in $rigClients ; do
	rigIn="$rigTmp/client-$rigClient/ws/.local/agents/rig-client/key.pub" rigAs rig team-rig bash "$rigTool" --collect-rig-client --contact "$rigClient" --workspace "Laptop"
	[ "$rigRc" = 0 ] || rigRefuse "the key of client $rigClient could not be registered: $( cat "$rigTmp/err" )"
done
rigIn=""
rigTask(){ ## name, header option... -- a task of the rig’s board with those headers
	local taskName="$1" ; shift
	printf 'body of %s\n' "$taskName" > "$rigTmp/body"
	rigIn="$rigTmp/body" rigAs rig team-rig bash "$rigItems" --create-running --team-member keeper-x "$taskName.md" --upsert-from-stdin "$@"
	[ "$rigRc" = 0 ] && [ -f "$rigTmp/rig/data/board/running/$taskName.md" ] || rigRefuse "a board item could not be made: $( cat "$rigTmp/err" )"
	rigIn=""
}
rigTask task-20261007T0900Z-one "--header:upsert:mdsc-select-projects:myx/proj.one"
rigTask task-20261007T0910Z-two "--header:upsert:mdsc-select-projects:myx/proj.two"
rigTask task-20261007T0920Z-three "--header:upsert:mdsc-select-projects:myx/proj.three"
rigTask task-20261007T0930Z-none
rigTask task-20261007T0940Z-four "--header:upsert:mdsc-select-projects:myx/proj.four"
rigTask task-20261007T0950Z-bad "--header:upsert:mdsc-project-selector:--select-execute-command rm"
rigTask task-20261007T0960Z-sel "--header:upsert:mdsc-project-selector:--select-declares magic-team:product:alpha"
cat > "$rigTmp/carrier.sh" <<RIG_CARRIER
#!/usr/bin/env bash
cd "$rigTmp/rig/ws" && exec env -i MDAT_WORKSPACE_MODE=team-rig MDAT_RIG_CALL_MEMBER=keeper-x HOME="$rigTmp/rig/home" PATH="${rigCommon%/*}:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/rig/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \\
	MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/rig/data" bash "$rigTools" --intern-rig-gateway --stdio --rig-name rig.example
RIG_CARRIER
chmod +x "$rigTmp/carrier.sh"
mkdir -p "$rigTmp/bin"
printf '#!/usr/bin/env bash\nexec bash "%s/carrier.sh"\n' "$rigTmp" > "$rigTmp/bin/ssh"
chmod +x "$rigTmp/bin/ssh"
rigRead(){ ## client, task name -- the read of one board item through the tool in rig-client mode: the answer as `allow` or the first REFUSED line
	rigAs "client-$1" rig-client bash "$rigItems" --get-board-item "$2.md"
	if [ "$rigRc" = 0 ] && cmp -s "$rigTmp/out" "$rigTmp/rig/data/board/running/$2.md" ; then printf 'allow'
	else printf '%s' "$( grep -m 1 '^REFUSED' "$rigTmp/err" || echo "rc $rigRc" )" ; fi
}

echo "-- 1. one product of each project --"
rigAssert "ada: admin at rmm2, low at alpha: the project of rmm2 and alpha is read (one product is enough)" "$( rigRead ada task-20261007T0900Z-one )" "allow"
rigAssert "bob: client at rmm2, admin at the team, so at alpha: read through alpha" "$( rigRead bob task-20261007T0900Z-one )" "allow"
rigAssert "bob: client at rmm2, the only product of proj.four: refused, the product named" "$( rigRead bob task-20261007T0940Z-four )" "REFUSED tier rmm2 tier-admin"
rigAssert "ada: admin at rmm2, the only product of proj.four: read, though low at the team" "$( rigRead ada task-20261007T0940Z-four )" "allow"

echo "-- 3. no product, no key, not there; rmm20 is no rmm2 --"
rigAssert "ada: a project in no product is read at the team tier: refused" "$( rigRead ada task-20261007T0920Z-three )" "REFUSED tier tier-admin"
rigAssert "ada: an item with no key is read at the team tier: refused" "$( rigRead ada task-20261007T0930Z-none )" "REFUSED tier tier-admin"
rigAssert "ada: rmm20 is no rmm2, so her tier at rmm20 is the team’s: refused, rmm20 named" "$( rigRead ada task-20261007T0910Z-two )" "REFUSED tier rmm20 tier-admin"
rigAssert "bob: admin at the team reads the project in no product, the item with no key and the project of rmm20" "$( rigRead bob task-20261007T0920Z-three ) $( rigRead bob task-20261007T0930Z-none ) $( rigRead bob task-20261007T0910Z-two )" "allow allow allow"
rigAs client-ada rig-client bash "$rigItems" --get-board-item task-20261007T0999Z-missing.md
rigAssert "ada: an item that is not there is read at the team tier: refused, and nothing is said of it" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" )" "125 REFUSED tier tier-admin"

echo "-- 2. the tier at a product stands above the team’s --"
rigAssert "cleo: admin at the team and no scope entry reads every item that is readable" "$( rigRead cleo task-20261007T0900Z-one ) $( rigRead cleo task-20261007T0940Z-four ) $( rigRead cleo task-20261007T0930Z-none )" "allow allow allow"

echo "-- 4. a selector --"
rigAssert "ada: --select-declares for alpha gives proj.one, where her tier at rmm2 reads it" "$( rigRead ada task-20261007T0960Z-sel )" "allow"
rigAssert "bob: the same item, read through alpha at the team tier" "$( rigRead bob task-20261007T0960Z-sel )" "allow"

echo "-- 5. an item whose projects cannot be read --"
rigAssert "cleo: refused as unreadable, though admin at the team" "$( rigRead cleo task-20261007T0950Z-bad )" "REFUSED unreadable"

echo "-- 6. a listing is not an item --"
rigAs client-ada rig-client bash "$rigItems" --get-my-board-items keeper-x
rigAssert "ada: a listing needs the team tier: refused" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" )" "125 REFUSED tier tier-admin"
rigAs client-cleo rig-client bash "$rigItems" --get-my-board-items keeper-x
rigAssert "cleo: a listing at the team tier: read" "$rigRc" "0"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
