#!/usr/bin/env bash
## Behavioural check on `--access-read <contact id> [--role role:<id>]` and `--access-why <contact id> <keyword>`: what a contact has and the way it came. The rules are read from the program on rows made here, a case each, and the
## operations in a rig, with a contact written by the store's own writer and projects that declare their rows. Held:
##   1. a chain of any depth, a circle, a holder of two projects, tier-moot alone, the tiers of the team, a product and a project
##   2. a feature: the default, the person before the roles, the most open role, one role alone, fewer steps, the later layer, the whole word before a star, hide before show before open, an id from before
##   3. `without` on the person, on one role and on a circle; a row of the directory in place of that of a project; the rig over both
##   4. the ways: where a keyword came from, what cut it, what decided a feature
##   5. the operations: a file that is gone counts as last read, a path outside its project is passed over, a contact or a role that is not there is refused
## Offline; only the rig’s own trees are written.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/contacts/AgentsContactsKeywordAccess.awk" ] || rigRefuse "the program is not at the origin this workspace resolves"
. "$rigPackage/sh-test/check-fixtures/rig-distro-workspace.include.sh" || exit 1
rigTmp="$( rigDistroTmp AgentsContactsKeywordAccessCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
mkdir -p "$rigTmp/rows" || exit 1
rigRows(){ ## layer, source, rows as printf text
	printf "$3" > "$rigTmp/rows/$1.$2"
}
rigPerson(){ ## tier, scope tiers, keywords, role, keyword to explain, kinds of rows wanted; the rows wanted on one line
	local askLayer askRows="person"$'\t'"ada"$'\t'"$1"$'\t'"$2"$'\t'"$3" askFiles=()
	askRows+=$'\n'"projprod"$'\t'"farm/one"$'\t'"alpha"$'\n'"projprod"$'\t'"farm/one"$'\t'"beta"
	for askLayer in projects.one projects.two directory.org rig.roles ; do
		askRows+=$'\n'"layer"$'\t'"${askLayer%.*}"$'\t'"farm/${askLayer#*.}"$'\t'"$rigTmp/rows/$askLayer"
		askFiles+=( "$rigTmp/rows/$askLayer" )
	done
	ACCESS_ROLE="$4" ACCESS_WHY="$5" LC_ALL=C awk -f "$rigPackage/sh-lib/contacts/AgentsContactsKeywordAccess.awk" - "${askFiles[@]}" <<< "$askRows" 2> "$rigTmp/err" \
		| wantedKinds=" $6 " LC_ALL=C awk -F '\t' 'index( ENVIRON["wantedKinds"], " " $1 " " ) || index( ENVIRON["wantedKinds"], " " $1 ":" $2 " " ) { gsub( /\t/, " " ) ; printf "%s|", $0 ; }'
}
rigFeature(){ ## keywords, role, feature id: the state of the feature for a client
	local stateRow
	stateRow="$( rigPerson tier-client "" "$1" "$2" "" "feature:$3" )"
	stateRow="${stateRow#feature "$3" }"
	printf '%s' "${stateRow%% *}"
}
rigRows projects one '# the rows of one project
feature\tlist\ttier-client\ttier-admin\tDevices\tThe devices
feature\treset\tnobody\ttier-admin\tReset\tStarts a device anew
feature\tdaily\ttier-client\ttier-admin\tEvery day\tThe day
feature\tpower\ttier-admin\ttier-owner\tPower\tFor admins
feature\tlist\tnobody\ttier-admin\tAgain\tAgain
feature\tbad\teverybody\ttier-admin\tBad\tBad
former\tdaily\toften
role:support\ttitle\tSupport line
role:support\trequires\tfeature:reset, role:reader
role:reader\ttitle\tReader
role:reader\tprovides\tx:dept:7 show:feature:reset
role:shut\trequires\thide:feature:*, feature:list
role:strict\trequires\thide:feature:list, show:feature:list, feature:list
role:tight\trequires\thide:feature:reset
role:halved\trequires\trole:reader, x:own
role:halved\twithout\tx:dept:*
role:round\trequires\trole:other, x:round
role:round\twithout\tx:none
role:other\trequires\trole:round, x:other
team:east\tprovides\trole:support
x:dept:7\tprovides\tx:floor:2
role:shared\tprovides\tx:from-one
role:moved\trequires\tfeature:power, x:old
role:layered\trequires\thide:feature:power
role:listed\tcolour\tred
'
rigRows projects two 'role:shared\tprovides\tx:from-two\n'
rigRows directory org 'role:moved\ttitle\tMoved\nrole:moved\trequires\tx:new\nrole:layered\trequires\tshow:feature:power\nrole:upper\trequires\tx:up\nfeature\tsneaked\ttier-contact\ttier-owner\tSneaked\tFrom outside\n'
rigRows rig roles 'role:layered\trequires\tfeature:power\nrole:upper\twithout\tx:up\nrole:upper\trequires\tx:own-setting\n'

echo "-- 1. what a person has --"
rigAssert "a team gives a role, the role another one, and a word of another system one more" "$( rigPerson tier-client "" "team:east, x:user-id:7" "" "" "role keyword" )" \
	"role support Support line|role reader Reader|keyword team:east|keyword x:user-id:7|keyword role:support|keyword feature:reset|keyword role:reader|keyword x:dept:7|keyword show:feature:reset|keyword x:floor:2|"
rigAssert "a circle ends, and gives each keyword once" "$( rigPerson tier-client "" "role:round" "" "" "keyword" )" "keyword role:round|keyword role:other|keyword x:round|keyword x:other|"
rigAssert "the rows of two projects for one holder add up" "$( rigPerson tier-client "" "role:shared" "" "" "keyword" )" "keyword role:shared|keyword x:from-one|keyword x:from-two|"
rigAssert "who holds tier-moot alone has no keyword and no role" "$( rigPerson tier-moot "alpha=tier-moot" "role:support, x:user-id:7" "" "" "role keyword tier" )" "tier team tier-moot|tier alpha tier-moot|"
rigAssert "a tier for one product is enough to have keywords" "$( rigPerson tier-moot "alpha=tier-client" "x:user-id:7" "" "" "keyword" )" "keyword x:user-id:7|"
rigAssert "a project is held at the highest of its products, where the entry for a product counts before a higher tier of the team" "$( rigPerson tier-admin "alpha=tier-contact, beta=tier-client" "" "" "" "held:farm/one" )" "held farm/one tier-client|"
rigAssert "a product with no entry takes the tier of the team" "$( rigPerson tier-client "alpha=tier-contact" "" "" "" "held:farm/one" )" "held farm/one tier-client|"
rigAssert "the entry for the project itself counts before those of its products" "$( rigPerson tier-admin "farm/one=tier-moot, alpha=tier-owner" "" "" "" "held:farm/one" )" "held farm/one tier-moot|"

echo "-- 2. a feature --"
rigAssert "nothing said: the default by the tier" "$( rigFeature "" "" list ) $( rigFeature "" "" power ) $( rigFeature "" "" reset )" "open hidden hidden"
rigAssert "the default is read against the tier held for the project" "$( rigPerson tier-admin "alpha=tier-contact, beta=tier-contact" "" "" "" "feature:power" ; rigRows projects one.kept '' )" "feature power open farm/one Power For admins|"
rigAssert "a role opens what nobody has" "$( rigFeature role:support "" reset )" "open"
rigAssert "a role that hides all but one leaves that one" "$( rigFeature role:shut "" list ) $( rigFeature role:shut "" daily )" "open hidden"
rigAssert "a word on the person counts before every role" "$( rigFeature "role:support, hide:feature:reset" "" reset ) $( rigFeature "role:shut, feature:daily" "" daily )" "hidden open"
rigAssert "of several roles the most open one counts" "$( rigFeature "role:tight, role:reader" "" reset ) $( rigFeature "role:tight, role:support, role:reader" "" reset )" "shown open"
rigAssert "in one role only that role counts" "$( rigFeature "role:tight, role:support" role:tight reset ) $( rigFeature "role:tight, role:support" role:support reset )" "hidden open"
rigAssert "in one role its keywords and those on the person are there, and no other role’s" "$( rigPerson tier-client "" "role:tight, role:reader, x:user-id:7" role:tight "" keyword )" "keyword role:tight|keyword x:user-id:7|keyword hide:feature:reset|"
rigAssert "a role that comes through another role can be the one" "$( rigFeature role:support role:reader reset )" "shown"
rigAssert "a role nobody gave is refused" "$( rigPerson tier-client "" "role:tight" role:support "" "role keyword feature tier" )" ""
rigAssert "fewer steps count before more" "$( rigFeature role:support "" reset )" "open"
rigAssert "of equal words hiding counts first, then showing" "$( rigFeature role:strict "" list ) $( rigFeature "show:feature:list, feature:list" "" list )" "hidden shown"
rigAssert "a word on an id from before counts for the feature of today" "$( rigFeature "hide:feature:often" "" daily )" "hidden"
rigAssert "a star at the end of a start names what begins so" "$( rigFeature "hide:feature:da*" "" daily ) $( rigFeature "hide:feature:da*" "" list )" "hidden open"
rigPerson tier-client "" "" "" "" feature > /dev/null
rigAssert "a second declaration, a default that is no tier and a list that does not exist are passed over, and said" "$( LC_ALL=C awk '/passed over/ { saidCount++ ; } END { print saidCount + 0 ; }' "$rigTmp/err" )" "3"
rigAssert "the directory declares no feature" "$( rigPerson tier-owner "" "" "" "" feature:sneaked )" ""

echo "-- 3. what is taken away, and the layers --"
rigAssert "without on a role holds for what comes through it, with what that alone brought" "$( rigPerson tier-client "" "role:halved" "" "" "keyword" )" "keyword role:halved|keyword role:reader|keyword x:own|keyword show:feature:reset|"
rigAssert "what another role brings stays" "$( rigPerson tier-client "" "role:halved, role:reader" "" "" "keyword:x:dept:7 keyword:x:floor:2" )" "keyword x:dept:7|keyword x:floor:2|"
rigAssert "a row of the directory stands in place of the whole row of the project" "$( rigPerson tier-client "" "role:moved" "" "" "role keyword feature:power" )" "role moved Moved|keyword role:moved|keyword x:new|feature power hidden farm/one Power For admins|"
rigAssert "the rig adds to what lies below, and its word counts before an earlier layer’s" "$( rigFeature role:layered "" power )" "open"
rigAssert "the rig takes out what the directory gives" "$( rigPerson tier-client "" "role:upper" "" "" "keyword" )" "keyword role:upper|keyword x:own-setting|"
rigRows rig roles 'user:ada\twithout\tx:dept:7\nuser:ada\tmeta\tDesk 4\n'
rigAssert "without on the person holds in every role, and what is said of the person comes along" "$( rigPerson tier-client "" "role:halved, role:reader, role:support" "" "" "keyword:x:dept:7 keyword:x:floor:2 keyword:x:own meta" )" "meta Desk 4|keyword x:own|"

echo "-- 4. the ways --"
rigAssert "each way a keyword came, and what cut one of them" "$( rigPerson tier-client "" "role:halved, team:east" "" "x:dept:7" "way taken state" )" "taken x:dept:7 rig farm/roles user:ada|"
rigRows rig roles ''
rigAssert "with nothing on the person the way through one role stands, and that through the other is cut" "$( rigPerson tier-client "" "role:halved, team:east" "" "x:dept:7" "way taken state" )" \
	"way x:dept:7 projects farm/one user:ada team:east role:support role:reader|taken x:dept:7 projects farm/one user:ada role:halved|"
rigAssert "every word on a feature, and the one that decided" "$( rigPerson tier-client "" "role:support, role:tight" "" "feature:reset" "way taken state" )" \
	"way feature:reset projects farm/one user:ada role:support|way hide:feature:reset projects farm/one user:ada role:tight|way show:feature:reset projects farm/one user:ada role:support role:reader|state reset open feature:reset user:ada role:support|"
rigAssert "the default says the tier it asks for and the one held" "$( rigPerson tier-client "" "" "" "feature:power" "way taken state" )" "state power hidden default:tier-admin tier-client|"

echo "-- 5. the operations --"
rigPath="$( rigDistroPath )" || rigRefuse "no myx.common on PATH, which the source scan needs"
rigDistroWorkspace "$rigTmp/ws" farm || rigRefuse "the scratch workspace could not be made"
mkdir -p "$rigTmp/home" "$rigTmp/data" "$rigTmp/ws/.local/agents/members/keeper-x" "$rigTmp/ws/.local/temp" || exit 1
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$( id -un )" > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
printf '%s\n' '---' 'name: keeper-x' 'description: rig member' '---' > "$rigTmp/ws/.local/agents/members/keeper-x/SKILL.md"
printf 'rig\n' > "$rigTmp/ws/.local/agents/members/keeper-x/keeper-x.basic.md"
rigDistroProject "$rigTmp/ws" farm web-one $'Declares: magic-team:product:rmm2 magic-team:access:data/access.list magic-team:access:../web-two/data/access.list magic-team:access:data/none.list magic-team:portal-part:gauge:data/portal\n' || rigRefuse "the project could not be made"
mkdir -p "$rigTmp/ws/source/farm/web-one/data/portal"
printf 'role:support\ttitle\tSupport line\nrole:support\trequires\thide:feature:gauge-set\n' > "$rigTmp/ws/source/farm/web-one/data/access.list"
printf 'part\tGauge\tline\ttier-client\nfeature\tgauge-set\ttier-client\ttier-admin\tSet the gauge\tSets it\n' > "$rigTmp/ws/source/farm/web-one/data/portal/portal-part.list"
cd "$rigTmp/ws" || exit 1
rigContacts(){ ## the operation, its words...
	env -i MDAT_SCHEDULE_THREAD=off MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigPath" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" MDAT_RIG_CALL_MEMBER=keeper-x \
		bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" "$@" 2> "$rigTmp/err" < /dev/null | LC_ALL=C tr '\t\n' ' |'
	return "${PIPESTATUS[0]}"
}
rigContacts --collect-organisation --id acme --name "Acme Works" > /dev/null || rigRefuse "the organisation could not be recorded: $( < "$rigTmp/err" )"
rigContacts --collect-contact --id hal --name "Hal Client" --organisation acme --tier tier-client --scope-tier rmm2=tier-contact --keyword role:support --keyword x:user-id:7 --reached-by keeper-x > /dev/null || rigRefuse "the contact could not be recorded: $( < "$rigTmp/err" )"
rigWanted='tier team tier-client|tier rmm2 tier-contact|held farm/web-one tier-contact|role support Support line|keyword role:support|keyword x:user-id:7|keyword hide:feature:gauge-set|feature gauge-set hidden farm/web-one Set the gauge Sets it|'
rigAssert "a contact with the rows of a project and the feature of its part" "$( rigContacts --access-read hal ) $?" "$rigWanted 0"
rigAssert "a file outside its project and one that never was are passed over, and said" "$( LC_ALL=C awk '/^access: .*passed over$/ { saidCount++ ; } END { print saidCount + 0 ; }' "$rigTmp/err" )" "2"
mv "$rigTmp/ws/source/farm/web-one/data/access.list" "$rigTmp/access.list"
rigAssert "a file that is gone counts as it was last read" "$( rigContacts --access-read hal ) $?" "$rigWanted 0"
mv "$rigTmp/access.list" "$rigTmp/ws/source/farm/web-one/data/access.list"
rigAssert "the way of one keyword" "$( rigContacts --access-why hal hide:feature:gauge-set ) $?" "way hide:feature:gauge-set projects farm/web-one user:hal role:support| 0"
rigAssert "one role" "$( rigContacts --access-read hal --role role:support ) $?" "$rigWanted 0"
rigAssert "a role that is not held, a contact that is not there, a contact by a path and a word too few are refused" \
	"$( rigContacts --access-read hal --role role:boss ) $? $( rigContacts --access-read nobody ) $? $( rigContacts --access-read ../persons/hal ) $? $( rigContacts --access-why hal ) $?" " 1  1  1  1"

printf 'AgentsContactsKeywordAccessCheck: %s passed, %s failed\n' "$rigPasses" "$rigFails"
[ "$rigFails" = 0 ]
