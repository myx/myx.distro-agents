#!/usr/bin/env bash
## AgentsRigPortalPartsCheck -- the parts that projects offer to the rig portal, run on a scratch workspace with projects of its own: who may open which part, what a call does, and what is logged.
## The cases are in AgentsRigPortalPartsCheck.py, beside this file. Offline.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalParts.exec.include" ] || rigRefuse "the parts are not at the origin this workspace resolves"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$rigPackage/sh-test/check-fixtures/rig-distro-workspace.include.sh" || exit 1
rigTmp="$( rigDistroTmp AgentsRigPortalPartsCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPath="$( rigDistroPath )" || rigRefuse "no myx.common on PATH, which the source scan needs"
rigDistroWorkspace "$rigTmp/ws" farm || rigRefuse "the scratch workspace could not be made"
mkdir -p "$rigTmp/home" "$rigTmp/data" "$rigTmp/ws/.local/agents/members/keeper-x" "$rigTmp/ws/.local/temp" || exit 1
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$( id -un )" > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
printf '%s\n' '---' 'name: keeper-x' 'description: rig member' '---' > "$rigTmp/ws/.local/agents/members/keeper-x/SKILL.md"
printf 'rig\n' > "$rigTmp/ws/.local/agents/members/keeper-x/keeper-x.basic.md"

rigPart(){ ## project, its Declares words, rows of the list as printf text
	rigDistroProject "$rigTmp/ws" farm "$1" "Declares: $2"$'\n' || rigRefuse "the project $1 could not be made"
	mkdir -p "$rigTmp/ws/source/farm/$1/data/portal"
	printf "$3" > "$rigTmp/ws/source/farm/$1/data/portal/part.list"
	cp "$rigPackage/sh-test/check-fixtures/rig-portal-part.sh" "$rigTmp/ws/source/farm/$1/data/portal/part.sh"
}
rigPart web-one 'magic-team:product:rmm2 magic-team:part:gauge:data/portal' '# a gauge\npart\tThe "gauge"\tline\ttier-client\ncall\thome\tread\ttier-client\ncall\tset\twrite\ttier-client\ncall\treset\twrite\ttier-admin\nabout\tset\tSets the "gauge"\nfield\tset\tlevel\tchoice\trequired\tlow,high\tLevel\nfield\tset\tnote\ttext\toptional\t\tNote\nabout\treset\tStarts again\nfield\thome\tline\ttext\toptional\t\tLine\nfield\tset\tcode\tpassword\toptional\t\tCode\nfield\tset\tkind\tchoice\trequired\t\tKind\nfield\tset\tmood\ttext\tmaybe\t\tMood\nfield\tset\tnote\tnumber\toptional\t\tNote again\nsubject\tset\tno good\nsubject\tset\tlevel\nsubject\tset\tnote\nsubject\thome\tline\nabout\tother\tNo such call\nform\tset\tdata/portal/set.html\nform\tset\tdata/portal/big.html\nform\treset\t../web-two/data/portal/big.html\nform\thome\tdata/portal/none.html\nform\tother\tdata/portal/set.html\n'
rigPart web-two 'magic-team:product:zeta magic-team:part:meter:data/portal magic-team:part:gauge:data/portal' 'part\tMeter\tgroup\ttier-client\ncall\thome\tread\ttier-client\ncall\twaiting\tread\ttier-client\ncall\tturn\twrite\ttier-client\ncall\ttotals\tread\ttier-admin\ninbox\tturn\ninbox\tnothing\ninbox\twaiting\ninbox\thome\ndashboard\ttotals\ndirectory\thome\nabout\tnothing\tNo such call\nform\thome\tdata/portal/big.html\nform\ttotals\tdata/portal/set.html\n'
rigPart web-none 'magic-team:part:notes:data/portal magic-team:part:escape:../web-one/data/portal magic-team:part:absent:data/none' 'part\tNotes\trecord\ttier-contact\ncall\thome\tread\ttier-contact\n'
rigPart web-lamp 'magic-team:part:lamp:data/portal magic-team:access:data/access.list' 'part\tLamp\tlight\nfeature\tlamp-see\ttier-client\ttier-admin\tSee the lamp\tShows it\nfeature\tlamp-dim\tnobody\ttier-admin\tDim the "lamp"\tMakes it darker\nfeature\tlamp-log\tnobody\ttier-admin\tLog\tWho dimmed it\ncall\thome\tread\tlamp-see\ncall\tdim\twrite\tlamp-dim\ncall\tlog\tread\tlamp-log\ncall\tlost\tread\tlamp-none\nabout\tdim\tDims it\nfield\tdim\tlevel\tnumber\trequired\t\tLevel\nfield\tdim\ttimer\tnumber\toptional\t\tMinutes\nneeds\tdim\ttimer\tlamp-log\nneeds\thome\tprice\tlamp-dim\nneeds\thome\tUnit price\tlamp-dim\n'
printf 'role:lighting\ttitle\tLighting\nrole:lighting\trequires\tfeature:lamp-dim, x:lamp:7\nrole:shopper\trequires\tshow:feature:lamp-dim, hide:feature:lamp-see\nuser:lil\tmeta\tDesk 4\n' > "$rigTmp/ws/source/farm/web-lamp/data/access.list"

printf '<h2>How "far"</h2>\n<form-field name="level"></form-field>\n' | tee "$rigTmp/ws/source/farm/web-one/data/portal/set.html" > "$rigTmp/ws/source/farm/web-two/data/portal/set.html"
printf '%08193d' 0 | tee "$rigTmp/ws/source/farm/web-one/data/portal/big.html" > "$rigTmp/ws/source/farm/web-two/data/portal/big.html"

cd "$rigTmp/ws" || exit 1
rigEnv=( env -i MDAT_SCHEDULE_THREAD=off MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigPath" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" )
rigContacts(){ ## the operation, its words...
	"${rigEnv[@]}" MDAT_RIG_CALL_MEMBER=keeper-x bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" "$@" > "$rigTmp/contacts.out" 2>&1 || rigRefuse "$1 $3 failed: $( < "$rigTmp/contacts.out" )"
}
rigContacts --collect-organisation --id acme --name "Acme Works"
rigContacts --collect-product --id rmm2 --name "Remote manager"
rigContacts --collect-product --id zeta --name "Zeta"
rigContacts --collect-contact --id boss --name "The Owner" --organisation acme --tier tier-owner --reached-by keeper-x
rigContacts --collect-contact --id hal --name "Hal Client" --organisation acme --tier tier-client --reached-by keeper-x
rigContacts --collect-contact --id gil --name "Gil Lower" --organisation acme --tier tier-client --scope-tier rmm2=tier-contact --reached-by keeper-x
rigContacts --collect-contact --id ada --name "Ada Scoped" --organisation acme --scope-tier rmm2=tier-admin --reached-by keeper-x
rigContacts --collect-contact --id ben --name "Ben Contact" --organisation acme --reached-by keeper-x
rigContacts --collect-contact --id kim --name "Kim Lowered" --organisation acme --tier tier-admin --scope-tier rmm2=tier-client --reached-by keeper-x
rigContacts --collect-contact --id lil --name "Lil Light" --organisation acme --tier tier-client --keyword role:lighting --keyword role:shopper --reached-by keeper-x
rigContacts --collect-contact --id sam --name "Sam Shopper" --organisation acme --tier tier-client --keyword role:shopper --reached-by keeper-x
rigContacts --collect-contact --id pat --name 'Pat "Console"' --organisation acme --tier tier-client --keyword role:lighting --keyword login:pat-mac --reached-by keeper-x
rigContacts --collect-contact --id dot --name "Dot Shared" --organisation acme --tier tier-admin --keyword login:shared-mac --reached-by keeper-x
rigContacts --collect-contact --id dan --name "Dan Shared" --organisation acme --tier tier-client --keyword login:shared-mac --reached-by keeper-x
rigContacts --collect-contact --id sue --name "Sue Away" --organisation acme --tier tier-client --keyword login:sue-mac --suspended yes --reached-by keeper-x

ssh-keygen -q -t ed25519 -N '' -C rig-client -f "$rigTmp/key" < /dev/null > /dev/null 2>&1 || rigRefuse "a key could not be made"
rigContacts --collect-rig-client --contact hal --workspace Laptop < "$rigTmp/key.pub"
rigSession(){ ## the operation of the session owner, its words...
	"${rigEnv[@]}" bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigSession.decl.include" && "$@"' rig "$@" || rigRefuse "$1 failed"
}
rigOpen="$( rigSession AgentsToolsRigSession ssh )" || exit 1
rigLive="$( rigSession AgentsToolsRigSession ssh )" || exit 1
rigSession AgentsToolsRigSessionAuthenticate "$rigLive" hal-laptop > /dev/null

"${rigEnv[@]}" RIG_OPEN_SESSION="$rigOpen" RIG_LIVE_SESSION="$rigLive" python3 -B "$rigPackage/sh-test/common/AgentsRigPortalPartsCheck.py" "$rigPackage"
