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
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\nMDAT_ACCESS_PROJECTS=farm/web-lamp\n' "$( id -un )" > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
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
printf 'role:lighting\ttitle\tLighting\nrole:lighting\trequires\tfeature:lamp-dim, x:lamp:7\nrole:shopper\trequires\tshow:feature:lamp-dim, hide:feature:lamp-see\nrole:bench\ttitle\tBench\nrole:bench\trequires\trole:lighting, feature:lamp-see\nuser:ida\tmeta\tDesk 4\n' > "$rigTmp/ws/source/farm/web-lamp/data/access.list"

## every kind, option, trait and condition a part may declare, with a row for each class that is turned away. Its features are of nobody, so that a role of its own alone sees it
formsRows='part\tForms\tline\nfeature\tforms-see\tnobody\ttier-admin\tSee forms\tShows them\nfeature\tforms-more\tnobody\ttier-admin\tMore forms\tShows more\ncall\tfill\twrite\tforms-see\ncall\tsaid\tread\tforms-see\nneeds\tfill\tmode\tforms-more\nabout\tfill\tFills a form\n'
formsRows+='field\tfill\tmode\tchoice\trequired\t\tMode\noption\tfill\tmode\ton\tOn\noption\tfill\tmode\toff\tOff "now"\t\tstop\noption\tfill\tmode\tdim\tDim\tHalf light\trun\tNot "yet"\noption\tfill\tmode\ton\tAgain\noption\tfill\tmode\t-bad\tBad\noption\tfill\tmode\tnameless\t\tNo name\ntrait\tfill\tmode\tshows\tradio\ntrait\tfill\tmode\tvalue\toff\ntrait\tfill\tmode\thint\tPick "one"\n'
formsRows+='field\tfill\ttags\tseveral\toptional\t\tTags\noption\tfill\ttags\ta.1\tFirst\noption\tfill\ttags\tb_2\tSecond\ntrait\tfill\ttags\tvalue\ta.1\ntrait\tfill\ttags\tshows\tmenu\n'
formsRows+='field\tfill\told\tchoice\toptional\tlow,high\tOld\noption\tfill\told\tmid\tMid\ntrait\tfill\told\tvalue\tmid\ntrait\tfill\told\tshows\ttabs\ntrait\tfill\told\tshows\tmenu\nfield\tfill\tempty\tchoice\toptional\t\tEmpty\noption\tfill\tempty\t.x\tBad\n'
formsRows+='field\tfill\tsince\tday\toptional\t\tSince\ntrait\tfill\tsince\tvalue\t2026-01-31\ntrait\tfill\tsince\tmin\t1\nwhen\tfill\tsince\tmode\ton\nfield\tfill\tat\tclock\toptional\t\tAt\ntrait\tfill\tat\tvalue\t08:30\nfield\tfill\twho\tmail\toptional\t\tWho\ntrait\tfill\twho\tvalue\ta@example.test\ntrait\tfill\twho\tmax\t80\nfield\tfill\ttel\tphone\toptional\t\tPhone\ntrait\tfill\ttel\tvalue\t+372 5550000\ntrait\tfill\ttel\tmax\t20\n'
formsRows+='field\tfill\tspot\tmap\toptional\t\tSpot\ntrait\tfill\tspot\thint\tWhere\ntrait\tfill\tspot\tvalue\there\noption\tfill\tspot\tx\tX\nfield\tfill\tamount\tnumber\toptional\t\tAmount\ntrait\tfill\tamount\tvalue\t-0.5\ntrait\tfill\tamount\tmin\t-10\ntrait\tfill\tamount\tmax\t100\ntrait\tfill\tamount\tstep\t0.5\ntrait\tfill\tamount\tdigits\t2\ntrait\tfill\tamount\tunit\tk"W\n'
formsRows+='field\tfill\tbad\tnumber\toptional\t\tBad\ntrait\tfill\tbad\tvalue\t1e5\ntrait\tfill\tbad\tmin\t01\ntrait\tfill\tbad\tmax\t.5\ntrait\tfill\tbad\tstep\t0\ntrait\tfill\tbad\tdigits\t10\ntrait\tfill\tbad\tunit\ntrait\tfill\tbad\topen\ttrue\ntrait\tfill\tbad\tcolour\tred\ntrait\tfill\tnowhere\thint\tx\noption\tfill\tnowhere\tx\tX\n'
formsRows+='trait\tfill\tnote\thint\tx\nfield\tfill\tnote\ttext\toptional\t\tNote\ntrait\tfill\tnote\tvalue\tHi\ntrait\tfill\tnote\tmax\t40\ntrait\tfill\tnote\tmin\t1\nfield\tfill\tbody\tlong\toptional\t\tBody\ntrait\tfill\tbody\tvalue\tLong "text"\ntrait\tfill\tbody\tmax\t1.5\nfield\tfill\tsure\tflag\toptional\t\tSure\ntrait\tfill\tsure\tvalue\tfalse\ntrait\tfill\tsure\topen\ttrue\nfield\tfill\tloud\tflag\toptional\t\tLoud\ntrait\tfill\tloud\tvalue\tyes\ntrait\tfill\tloud\topen\tfalse\nwhen\tfill\tloud\tsure\ttrue,false\n'
formsRows+='field\tfill\tdeep\tchoice\toptional\tyes,no\tDeep\nwhen\tfill\tdeep\tmode\ton,dim\nfield\tfill\tdeeper\ttext\toptional\t\tDeeper\nwhen\tfill\tdeeper\tdeep\tyes\n'
formsRows+='field\tfill\tw1\ttext\toptional\t\tW\nwhen\tfill\tw1\tnote\tHi\nfield\tfill\tw2\ttext\toptional\t\tW\nfield\tfill\tw3\tflag\toptional\t\tW\nwhen\tfill\tw2\tw3\ttrue\nfield\tfill\tw4\ttext\toptional\t\tW\nwhen\tfill\tw4\tnobody\ton\nfield\tfill\tw5\ttext\toptional\t\tW\nwhen\tfill\tw5\tmode\ton,blink\nfield\tfill\tw6\ttext\toptional\t\tW\nwhen\tfill\tw6\tsure\tyes\nfield\tfill\tw7\ttext\toptional\t\tW\nwhen\tfill\tw7\tmode\n'
formsRows+='field\tfill\tw8\ttext\toptional\t\tW\nwhen\tfill\tw8\tsure\ttrue\nwhen\tfill\tw8\tsure\tfalse\nwhen\tfill\tw9\tsure\ttrue\nfield\tfill\tw9\ttext\toptional\t\tW\nfield\tfill\tw10\ttext\toptional\t\tW\nwhen\tfill\tw10\tw1\tx\nfield\tfill\tw11\ttext\toptional\t\tW\nwhen\tfill\tw11\ttags\ta.1\n'
formsRows+='about\tsaid\tSays it\nsyntax\tsaid\tdata/help.txt\tThing.fn.sh\t--say\ntrait\tsaid\tloud\topen\ttrue\ntrait\tsaid\tcount\tmin\t1\ntrait\tsaid\tcount\tunit\tx\ntrait\tsaid\tmode\tvalue\ttwo\noption\tsaid\tmode\tthree\tThree\nwhen\tsaid\tmode\tloud\tfalse\n'
rigPart web-form 'magic-team:part:forms:data/portal magic-team:access:data/access.list' "$formsRows"
printf 'echo "📘 syntax: Thing.fn.sh --say [--loud] <count> [--mode one|two]" >&2\n' > "$rigTmp/ws/source/farm/web-form/data/help.txt"
printf 'role:forms\ttitle\tForms\nrole:forms\trequires\tfeature:forms-see, feature:forms-more\nrole:forms-some\ttitle\tSome forms\nrole:forms-some\trequires\tfeature:forms-see\n' > "$rigTmp/ws/source/farm/web-form/data/access.list"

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
rigContacts --collect-contact --id ida --name "Ida Bench" --organisation acme --tier tier-client --keyword role:bench --reached-by keeper-x
rigContacts --collect-contact --id sam --name "Sam Shopper" --organisation acme --tier tier-client --keyword role:shopper --reached-by keeper-x
rigContacts --collect-contact --id pat --name 'Pat "Console"' --organisation acme --tier tier-client --keyword role:lighting --keyword login:pat-mac --reached-by keeper-x
rigContacts --collect-contact --id dot --name "Dot Shared" --organisation acme --tier tier-admin --keyword login:shared-mac --reached-by keeper-x
rigContacts --collect-contact --id dan --name "Dan Shared" --organisation acme --tier tier-client --keyword login:shared-mac --reached-by keeper-x
rigContacts --collect-contact --id fay --name "Fay Forms" --organisation acme --tier tier-client --keyword role:forms --reached-by keeper-x
rigContacts --collect-contact --id gus --name "Gus Forms" --organisation acme --tier tier-client --keyword role:forms-some --reached-by keeper-x
rigContacts --collect-contact --id sue --name "Sue Away" --organisation acme --tier tier-client --keyword login:sue-mac --suspended yes --reached-by keeper-x

## the limited projects, which the owner of the rig approves for their files
"${rigEnv[@]}" bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" --access-projects > "$rigTmp/waiting.out" 2> "$rigTmp/contacts.out" || rigRefuse "the projects could not be listed: $( < "$rigTmp/contacts.out" )"
while read -r rigProject rigState rigDigest ; do
	"${rigEnv[@]}" bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" --access-project-approve "$rigProject" "$rigDigest" < /dev/null > "$rigTmp/contacts.out" 2>&1 || rigRefuse "$rigProject could not be approved: $( < "$rigTmp/contacts.out" )"
done < "$rigTmp/waiting.out"

ssh-keygen -q -t ed25519 -N '' -C rig-client -f "$rigTmp/key" < /dev/null > /dev/null 2>&1 || rigRefuse "a key could not be made"
rigContacts --collect-rig-client --contact hal --workspace Laptop < "$rigTmp/key.pub"
rigSession(){ ## the operation of the session owner, its words...
	"${rigEnv[@]}" bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigSession.decl.include" && "$@"' rig "$@" || rigRefuse "$1 failed"
}
rigOpen="$( rigSession AgentsToolsRigSession ssh )" || exit 1
rigLive="$( rigSession AgentsToolsRigSession ssh )" || exit 1
rigSession AgentsToolsRigSessionAuthenticate "$rigLive" hal-laptop > /dev/null

"${rigEnv[@]}" RIG_OPEN_SESSION="$rigOpen" RIG_LIVE_SESSION="$rigLive" python3 -B "$rigPackage/sh-test/common/AgentsRigPortalPartsCheck.py" "$rigPackage"
