#!/usr/bin/env bash
## Behavioural check on `--access-read <contact id> [--role role:<id>|team|product:<id>]` and `--access-why <contact id> <keyword>`: what a contact has and the way it came. The rules are read from the program on rows made here, a case each, and the
## operations in a rig, with a contact written by the store's own writer and projects that declare their rows. Held:
##   1. a chain of any depth, a circle, a holder of two projects, tier-moot alone, the tiers of the team, a product and a project
##   2. a feature: the default, the person before the roles, the most open role, one role alone, the role of a product, fewer steps, the later layer, the whole word before a star, hide before show before open, an id from before
##   3. `without` on the person, on one role and on a circle; a row of the directory in place of that of a project; the rig over both
##   4. the ways: where a keyword came from, what cut it, what decided a feature
##   5. who may give a keyword: a feature, a former id, a star, a role by what it brings, a circle, two declarations that differ, a word nobody declares
##   6. the operations: a file that is gone counts as last read, a path outside its project is passed over, a contact or a role that is not there is refused
##   7. who has a keyword, by whatever way: on the record, by a role, a team or a row on the person, by its start and by a star, and not where it is cut or the person has no tier
##   8. what one of a lower tier sees of it, who looks at the Hub as that person or as a role
##   9. a person who is suspended has what one with no tier has, no keyword, and is no holder of one
##  10. a feature that everyone has, and what each role hides of it
##  11. a limited project: rows for its own roles alone, which bring its own features and roles; which projects are not limited
##  12. what one keyword would change for a person, given or taken: the features, the roles and the other keywords, and nothing where another way stays
## Offline; only the rig’s own trees are written.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/parts/LocalPartsAccess.awk" ] || rigRefuse "the program is not at the origin this workspace resolves"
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
rigPerson(){ ## tier, scope tiers, keywords, role, keyword to explain, kinds of rows wanted, tier of who looks; the rows wanted on one line
	local askLayer askRows="tiers"$'\t'"${rigTiers-tier-moot tier-contact tier-client tier-admin tier-owner}"$'\n'"person"$'\t'"ada"$'\t'"$1"$'\t'"$2"$'\t'"$3" askFiles=()
	askRows+=$'\n'"groups"$'\t'"${rigGroups-product}"$'\n'"group"$'\t'"farm/one"$'\t'"alpha"$'\n'"group"$'\t'"farm/one"$'\t'"beta"
	for askLayer in ${rigLayers:-projects.one projects.two directory.org rig.roles} ; do
		askRows+=$'\n'"layer"$'\t'"${askLayer%.*}"$'\t'"farm/${askLayer#*.}"$'\t'"$rigTmp/${rigFolder:-rows}/$askLayer"
		askFiles+=( "$rigTmp/${rigFolder:-rows}/$askLayer" )
	done
	ACCESS_ROLE="$4" ACCESS_WHY="$5" ACCESS_SEEN_BY="${7:-}" LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/parts/LocalPartsAccess.awk" - "${askFiles[@]}" <<< "$askRows" 2> "$rigTmp/err" \
		| wantedKinds=" $6 " LC_ALL=C awk -F '\t' 'index( ENVIRON["wantedKinds"], " " $1 " " ) || index( ENVIRON["wantedKinds"], " " $1 ":" $2 " " ) { gsub( /\t/, " " ) ; printf "%s|", $0 ; }'
}
rigFeature(){ ## keywords, role, feature id, tier of who looks: the state of the feature for a client
	local stateRow
	stateRow="$( rigPerson tier-client "" "$1" "$2" "" "feature:$3" "${4:-}" )"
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
feature\tshy\ttier-client\ttier-client\tShy\tShy
keyword\tx:dept:\tnumber\tone\ttier-client\tDepartment
keyword\tx:floor:\tnumber\tone\ttier-admin\tFloor
keyword\tx:round\tflag\tone\ttier-client\tRound
keyword\tx:other\tflag\tone\ttier-client\tOther
keyword\tx:clash\tflag\tone\ttier-client\tClash
keyword\tx:odd\tflag\tone\teverybody\tOdd
role:support\ttitle\tSupport line
role:support\trequires\tfeature:reset, role:reader
role:reader\ttitle\tReader
role:reader\tmeta\tSaid of the role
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
rigRows projects two 'role:shared\tprovides\tx:from-two\nformer\tlist\ttaken-over\nfeature\tshy\ttier-client\ttier-admin\tShy\tShy\nkeyword\tx:clash\tflag\tone\ttier-admin\tClash\nfeature\thall\teveryone\ttier-admin\tHall\tThe hall\nfeature\tyard\teveryone\ttier-admin\tYard\tThe yard\nrole:quiet\trequires\thide:feature:hall\n'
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
rigAssert "a project of no product takes the tier of the team, or its own entry" "$( rigPerson tier-client "" "" "" "" "held:farm/two" )$( rigPerson tier-client "farm/two=tier-admin" "" "" "" "held:farm/two" )" "held farm/two tier-client|held farm/two tier-admin|"
rigHeldIn(){ ## role, scope tiers: the tiers an admin of the team holds for both projects in that role
	rigPerson tier-admin "$2" "" "$1" "" "held:farm/one held:farm/two"
}
rigAssert "in the role of a product its projects are held at the tier for that product alone, and every other project at none" "$( rigHeldIn product:alpha "alpha=tier-contact, beta=tier-client" )$( rigHeldIn product:beta "alpha=tier-contact" )$( rigHeldIn product:gamma "farm/one=tier-owner, farm/two=tier-owner" )" \
	"held farm/one tier-contact|held farm/two -|held farm/one tier-admin|held farm/two -|held farm/one -|held farm/two -|"
rigAssert "there too the entry for the project itself counts first" "$( rigHeldIn product:alpha "farm/one=tier-moot, alpha=tier-owner" )" "held farm/one tier-moot|held farm/two -|"
rigAssert "a role may be of several products" "$( rigHeldIn "product:gamma product:beta" "alpha=tier-owner, beta=tier-client" )" "held farm/one tier-client|held farm/two -|"
rigAssert "in the tier of the team, what is held at another tier alone is not there" "$( rigHeldIn team "alpha=tier-contact, beta=tier-owner" )$( rigHeldIn team "alpha=tier-owner" )$( rigHeldIn team "" )" \
	"held farm/one -|held farm/two tier-admin|held farm/one tier-admin|held farm/two tier-admin|held farm/one tier-admin|held farm/two tier-admin|"
rigAssert "in a role by keyword nothing is held above the lowest tier" "$( rigPerson tier-admin "alpha=tier-owner" role:tight role:tight "" "held:farm/one held:farm/two" )$( rigPerson tier-moot "alpha=tier-client" role:tight role:tight "" "held:farm/one held:farm/two" )" \
	"held farm/one tier-contact|held farm/two tier-contact|held farm/one tier-contact|held farm/two tier-moot|"

mkdir -p "$rigTmp/named" || exit 1
for rigNamed in "$rigTmp/rows/"* ; do sed -e 's/tier-moot/level-a/g' -e 's/tier-contact/level-b/g' -e 's/tier-client/level-c/g' -e 's/tier-admin/level-d/g' -e 's/tier-owner/level-e/g' "$rigNamed" > "$rigTmp/named/${rigNamed##*/}" ; done
rigSameNamed(){ ## what is asserted, then the words of rigPerson with its tiers as `level-a` to `level-e`: the same rows under both sets of names
	local sameText="$1" sameWord sameWords=()
	shift
	for sameWord in "$@" ; do
		sameWord="${sameWord//level-a/tier-moot}" ; sameWord="${sameWord//level-b/tier-contact}" ; sameWord="${sameWord//level-c/tier-client}" ; sameWord="${sameWord//level-d/tier-admin}"
		sameWords+=( "${sameWord//level-e/tier-owner}" )
	done
	rigAssert "$sameText" "$( rigFolder=named rigTiers="level-a level-b level-c level-d level-e" rigPerson "$@" | sed -e 's/level-a/tier-moot/g' -e 's/level-b/tier-contact/g' -e 's/level-c/tier-client/g' -e 's/level-d/tier-admin/g' -e 's/level-e/tier-owner/g' )" "$( rigPerson "${sameWords[@]}" )"
}
rigKinds="tier held role keyword feature hides"
rigSameNamed "tiers of other names give the same rows: a client with a role" level-c "" "role:support, team:east" "" "" "$rigKinds"
rigSameNamed "and so with entries for products" level-d "alpha=level-b, beta=level-c, farm/two=level-e" "" "" "" "$rigKinds"
rigSameNamed "and so for the lowest, who has no keyword" level-a "" "role:support" "" "" "$rigKinds"
rigSameNamed "and so for one that somebody looks at" level-c "" "role:support, feature:power, x:floor:2" "" "" "$rigKinds" level-d
for rigWord in x:floor: feature:power feature:unknown role:support ; do
	ACCESS_GIVER="$rigWord" rigSameNamed "and so for who may give $rigWord" level-c "" "" "" "" giver
done
rigRows projects odd-giver 'feature\toddly\tnobody\teverybody\tOddly\tOddly\n'
rigAssert "a feature whose giver is no tier is given by the highest alone" "$( ACCESS_GIVER=feature:oddly rigLayers=projects.odd-giver rigPerson tier-client "" "" "" "" giver )" "giver feature:oddly tier-owner|"
rm -- "$rigTmp/rows/projects.odd-giver"
rigAssert "with no row of tiers no feature opens by one" "$( rigTiers="" rigPerson tier-owner "" "" "" "" "feature:list feature:power" )" "feature list hidden farm/one Again Again|"

echo "-- 2. a feature --"
rigAssert "nothing said: the default by the tier" "$( rigFeature "" "" list ) $( rigFeature "" "" power ) $( rigFeature "" "" reset )" "open hidden hidden"
rigAssert "the default is read against the tier held for the project: lowered there it closes, raised there it opens" \
	"$( rigPerson tier-admin "alpha=tier-contact, beta=tier-contact" "" "" "" "feature:power" )$( rigPerson tier-client "alpha=tier-admin" "" "" "" "feature:power" )" \
	"feature power hidden farm/one Power For admins|feature power open farm/one Power For admins|"
rigAssert "a role opens what nobody has" "$( rigFeature role:support "" reset )" "open"
rigAssert "a role that hides all but one leaves that one" "$( rigFeature role:shut "" list ) $( rigFeature role:shut "" daily )" "open hidden"
rigAssert "a word on the person counts before every role" "$( rigFeature "role:support, hide:feature:reset" "" reset ) $( rigFeature "role:shut, feature:daily" "" daily )" "hidden open"
rigAssert "of several roles the most open one counts" "$( rigFeature "role:tight, role:reader" "" reset ) $( rigFeature "role:tight, role:support, role:reader" "" reset )" "shown open"
rigAssert "in one role only that role counts" "$( rigFeature "role:tight, role:support" role:tight reset ) $( rigFeature "role:tight, role:support" role:support reset )" "hidden open"
rigAssert "in one role its keywords and those on the person are there, and no other role’s" "$( rigPerson tier-client "" "role:tight, role:reader, x:user-id:7" role:tight "" keyword )" "keyword role:tight|keyword x:user-id:7|keyword hide:feature:reset|"
rigAssert "a role that comes through another role can be the one" "$( rigFeature role:support role:reader reset )" "shown"
rigAssert "in the role of a product a feature of another one is hidden, whatever stands on the person" "$( rigFeature feature:list product:alpha list ) $( rigFeature feature:list product:gamma list ) $( rigFeature "" product:gamma list )" "open hidden hidden"
rigAssert "in the role of a product the words on the person count, and those of no role" "$( rigPerson tier-client "" "role:tight, x:user-id:7, feature:power" product:alpha "" "role keyword feature:power" )" "role tight tight|keyword x:user-id:7|keyword feature:power|feature power open farm/one Power For admins|"
rigAssert "in the tier of the team the words on the person count, and those of no role" "$( rigPerson tier-client "" "role:support, x:user-id:7, feature:power" team "" "keyword feature:power feature:reset" )" "keyword x:user-id:7|keyword feature:power|feature reset hidden farm/one Reset Starts a device anew|feature power open farm/one Power For admins|"
rigAssert "a role nobody gave is refused" "$( rigPerson tier-client "" "role:tight" role:support "" "role keyword feature tier" )" ""
rigAssert "fewer steps count before more" "$( rigFeature role:support "" reset )" "open"
rigAssert "of equal words hiding counts first, then showing" "$( rigFeature role:strict "" list ) $( rigFeature "show:feature:list, feature:list" "" list )" "hidden shown"
rigAssert "a word on an id from before counts for the feature of today" "$( rigFeature "hide:feature:often" "" daily )" "hidden"
rigAssert "no other project gives a feature an id from before" "$( rigFeature "hide:feature:taken-over" "" list )" "open"
rigAssert "a star at the end of a start names what begins so" "$( rigFeature "hide:feature:da*" "" daily ) $( rigFeature "hide:feature:da*" "" list )" "hidden open"
rigPerson tier-client "" "" "" "" feature > /dev/null
rigAssert "a second declaration, a default that is no tier and a list that does not exist are passed over, and said" "$( LC_ALL=C awk '/passed over/ { saidCount++ ; } END { print saidCount + 0 ; }' "$rigTmp/err" )" "4"
rigAssert "the directory declares no feature" "$( rigPerson tier-owner "" "" "" "" feature:sneaked )" ""

echo "-- 3. what is taken away, and the layers --"
rigAssert "without on a role holds for what comes through it, with what that alone brought" "$( rigPerson tier-client "" "role:halved" "" "" "keyword" )" "keyword role:halved|keyword role:reader|keyword x:own|keyword show:feature:reset|"
rigAssert "what another role brings stays" "$( rigPerson tier-client "" "role:halved, role:reader" "" "" "keyword:x:dept:7 keyword:x:floor:2" )" "keyword x:dept:7|keyword x:floor:2|"
rigAssert "a row of the directory stands in place of the whole row of the project" "$( rigPerson tier-client "" "role:moved" "" "" "role keyword feature:power" )" "role moved Moved|keyword role:moved|keyword x:new|feature power hidden farm/one Power For admins|"
rigAssert "the rig adds to what lies below, and its word counts before an earlier layer’s" "$( rigFeature role:layered "" power )" "open"
rigAssert "the rig takes out what the directory gives" "$( rigPerson tier-client "" "role:upper" "" "" "keyword" )" "keyword role:upper|keyword x:own-setting|"
rigRows rig roles 'user:ada\twithout\tx:dept:7\nuser:ada\tmeta\tDesk 4\n'
rigAssert "without on the person holds in every role, and what is said of the person comes along, not what is said of a role" "$( rigPerson tier-client "" "role:halved, role:reader, role:support" "" "" "keyword:x:dept:7 keyword:x:floor:2 keyword:x:own meta" )" "meta Desk 4|keyword x:own|"

echo "-- 4. the ways --"
rigAssert "each way a keyword came, and what cut one of them" "$( rigPerson tier-client "" "role:halved, team:east" "" "x:dept:7" "way taken state" )" "taken x:dept:7 rig farm/roles user:ada|"
rigRows rig roles ''
rigAssert "with nothing on the person the way through one role stands, and that through the other is cut" "$( rigPerson tier-client "" "role:halved, team:east" "" "x:dept:7" "way taken state" )" \
	"way x:dept:7 projects farm/one user:ada team:east role:support role:reader|taken x:dept:7 projects farm/one user:ada role:halved|"
rigAssert "every word on a feature, and the one that decided" "$( rigPerson tier-client "" "role:support, role:tight" "" "feature:reset" "way taken state" )" \
	"way feature:reset projects farm/one user:ada role:support|way hide:feature:reset projects farm/one user:ada role:tight|way show:feature:reset projects farm/one user:ada role:support role:reader|state reset open feature:reset user:ada role:support|"
rigAssert "the default says the tier it asks for and the one held" "$( rigPerson tier-client "" "" "" "feature:power" "way taken state" )" "state power hidden default:tier-admin tier-client|"

echo "-- 5. who may give a keyword --"
rigGivers(){ ## keywords...: the tier of each, without `tier-`
	local giverWord giverRow
	for giverWord in "$@" ; do
		giverRow="$( ACCESS_GIVER="$giverWord" rigPerson "" "" "" "" "" "giver" )"
		giverRow="${giverRow##* tier-}"
		printf '%s ' "${giverRow%|}"
	done
}
rigAssert "a feature, a word that hides one, and an id from before take the giver of the feature" "$( rigGivers feature:reset hide:feature:power feature:often )" "admin owner admin "
rigAssert "a star that hides or shows takes the highest of the features it names, and one that opens is the owner’s" "$( rigGivers "hide:feature:da*" "show:feature:*" "feature:da*" "feature:*" )" "admin owner owner owner "
rigAssert "a feature nobody declares, a word nobody declares, and a role that brings nothing are the owner’s" "$( rigGivers feature:none x:none role:listed )" "owner owner owner "
rigAssert "a word is known by its start" "$( rigGivers x:dept:9 x:floor:9 x:round:9 )" "client admin owner "
rigAssert "a role takes the highest over all it brings, at any depth, and what is cut out of it does not count" "$( rigGivers role:reader role:support role:layered team:east )" "admin admin owner admin "
rigAssert "a circle ends" "$( rigGivers role:round )" "client "
rigAssert "of two declarations the stricter counts, and a giver that is no tier is the owner" "$( rigGivers feature:shy x:clash x:odd )" "admin admin owner "
ACCESS_GIVER=x:clash rigPerson "" "" "" "" "" "giver" > /dev/null
rigAssert "and the clash is said" "$( awk '/the stricter counts/ { saidCount++ ; } END { print saidCount + 0 ; }' "$rigTmp/err" )" "1"

echo "-- 12. what a keyword would change --"
rigChange(){ ## tier, keywords, give or take, keyword
	ACCESS_CHANGE="$3" ACCESS_WORD="$4" rigPerson "$1" "" "$2" "" "" "change person tier keyword feature"
}
rigAssert "a role that is given opens a feature, and brings a role and the words of that one" "$( rigChange tier-client "x:user-id:7" give role:support )" \
	"change feature reset hidden open Reset Starts a device anew|change role role:reader - held Reader |change keyword x:dept:7 - held x:dept:7 |change keyword x:floor:2 - held x:floor:2 |"
rigAssert "one that is taken closes it again" "$( rigChange tier-client "role:support, role:tight" take role:support )" \
	"change feature reset open hidden Reset Starts a device anew|change role role:reader held - Reader |change keyword x:dept:7 held - x:dept:7 |change keyword x:floor:2 held - x:floor:2 |"
rigAssert "a word that hides a feature" "$( rigChange tier-client "" give hide:feature:list )" "change feature list open hidden Devices The devices|"
rigAssert "what comes by another way too does not change" "$( rigChange tier-client "role:support, team:east" take role:support )" ""
rigAssert "nor does anything by a word that is held, that nobody knows, or for one with no tier" "$( rigChange tier-client "role:support" give role:support )$( rigChange tier-client "" give x:nobody )$( rigChange tier-moot "" give role:support )" ""

echo "-- 6. the operations --"
rigPath="$( rigDistroPath )" || rigRefuse "no myx.common on PATH, which the source scan needs"
rigDistroWorkspace "$rigTmp/ws" farm || rigRefuse "the scratch workspace could not be made"
mkdir -p "$rigTmp/home" "$rigTmp/data" "$rigTmp/ws/.local/agents/members/keeper-x" "$rigTmp/ws/.local/temp" || exit 1
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\nMDAT_ACCESS_PROJECTS=farm/web-one\n' "$( id -un )" > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
printf '%s\n' '---' 'name: keeper-x' 'description: rig member' '---' > "$rigTmp/ws/.local/agents/members/keeper-x/SKILL.md"
printf 'rig\n' > "$rigTmp/ws/.local/agents/members/keeper-x/keeper-x.basic.md"
rigDistroProject "$rigTmp/ws" farm web-one $'Declares: magic-team:product:rmm2 magic-team:access:data/access.list magic-team:access:../web-two/data/access.list magic-team:access:data/none.list magic-team:part:gauge:data/portal\n' || rigRefuse "the project could not be made"
mkdir -p "$rigTmp/ws/source/farm/web-one/data/portal" "$rigTmp/ws/source/farm/web-two/data"
printf 'role:support\trequires\tx:from-outside\n' > "$rigTmp/ws/source/farm/web-two/data/access.list"
printf 'role:support\ttitle\tSupport line\nrole:support\trequires\thide:feature:gauge-set\n' > "$rigTmp/ws/source/farm/web-one/data/access.list"
printf 'part\tGauge\tline\ttier-client\nfeature\tgauge-set\ttier-client\ttier-admin\tSet the gauge\tSets it\n' > "$rigTmp/ws/source/farm/web-one/data/portal/part.list"
cd "$rigTmp/ws" || exit 1
rigContacts(){ ## the operation, its words...
	env -i MDAT_SCHEDULE_THREAD=off MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigPath" MMDAPP="${rigWs:-$rigTmp/ws}" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" MDAT_RIG_CALL_MEMBER=keeper-x \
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
rigAssert "who may give one keyword, with no contact named" "$( rigContacts --access-giver hide:feature:gauge-set ) $? $( rigContacts --access-giver role:support ) $? $( rigContacts --access-giver ) $?" "giver hide:feature:gauge-set tier-admin| 0 giver role:support tier-admin| 0  1"
rigAssert "all of it for one card, with what decides on a feature and what the projects offer" "$( rigContacts --access-card hal ) $?" \
	"way role:support rig contact user:hal|way x:user-id:7 rig contact user:hal|way hide:feature:gauge-set projects farm/web-one user:hal role:support|${rigWanted%Sets it|}Sets it hide:feature:gauge-set user:hal role:support|offer feature:gauge-set feature one Set the gauge|offer role:support role one Support line| 0"
rigAssert "what one keyword would change, for a contact and for a role, and nothing where the feature stays closed" "$( rigContacts --access-change hal give feature:gauge-set ) $? $( rigContacts --access-change role:support give feature:gauge-set ) $? $( rigContacts --access-change hal take role:support ) $?" \
	"change feature gauge-set hidden open Set the gauge Sets it| 0 change feature gauge-set hidden open Set the gauge Sets it| 0  0"
rigAssert "with no contact, no such contact, no keyword or another act it is refused" "$( rigContacts --access-change ) $? $( rigContacts --access-change nobody give role:support ) $? $( rigContacts --access-change hal give ) $? $( rigContacts --access-change hal keep role:support ) $?" " 1  1  1  1"
rigAssert "a card is of one contact" "$( rigContacts --access-card ) $? $( rigContacts --access-card hal role:support ) $?" " 1  1"
rigAssert "one role" "$( rigContacts --access-read hal --role role:support ) $?" "$rigWanted 0"
rigAssert "the role of a product" "$( rigContacts --access-read hal --role product:rmm2 ) $?" "tier team tier-client|tier rmm2 tier-contact|held farm/web-one tier-contact|role support Support line|keyword x:user-id:7|feature gauge-set hidden farm/web-one Set the gauge Sets it| 0"
rigAssert "a role that is not held, a contact that is not there, a contact by a path and a word too few are refused" \
	"$( rigContacts --access-read hal --role role:boss ) $? $( rigContacts --access-read nobody ) $? $( rigContacts --access-read ../persons/hal ) $? $( rigContacts --access-why hal ) $?" " 1  1  1  1"
rigContacts --collect-contact --id zoe --name Zoe --organisation acme --tier tier-client --keyword "show:feature:*" --reached-by keeper-x > /dev/null || rigRefuse "the contact could not be recorded: $( < "$rigTmp/err" )"
rigAssert "a star may end a keyword of features on a record, and no other keyword" "$( rigContacts --access-why zoe "show:feature:*" ) $( rigContacts --collect-contact --id zoe --keyword "x:floor:*" --reached-by keeper-x ) $?" "way show:feature:* rig contact user:zoe|  1"

echo "-- 7. who has a keyword --"
printf 'team:east\tprovides\trole:support\nrole:muted\trequires\trole:support\nrole:muted\twithout\tx:floor:2\nrole:support\tprovides\tx:floor:2 feature:gauge-*\nuser:moe\trequires\tx:user-id:70\n' >> "$rigTmp/ws/source/farm/web-one/data/access.list"
rigContacts --collect-contact --id una --name "Una East" --organisation acme --keyword team:east --reached-by keeper-x > /dev/null || rigRefuse "the contact could not be recorded: $( < "$rigTmp/err" )"
rigContacts --collect-contact --id kim --name "Kim Quiet" --organisation acme --tier tier-client --keyword role:muted --reached-by keeper-x > /dev/null || rigRefuse "the contact could not be recorded: $( < "$rigTmp/err" )"
rigContacts --collect-contact --id moe --name Moe --organisation acme --tier tier-client --reached-by keeper-x > /dev/null || rigRefuse "the contact could not be recorded: $( < "$rigTmp/err" )"
rigContacts --collect-contact --id ivy --name Ivy --organisation acme --tier tier-moot --keyword role:support --reached-by keeper-x > /dev/null || rigRefuse "the contact could not be recorded: $( < "$rigTmp/err" )"
rigAssert "everyone with a role, by the record, another role and a team, and nobody without a tier" "$( rigContacts --access-holders role:support ) $?" \
	"holder hal Hal Client role:support rig contact user:hal|holder kim Kim Quiet role:support projects farm/web-one user:kim role:muted|holder una Una East role:support projects farm/web-one user:una team:east| 0"
rigAssert "a whole keyword is that one alone, and a start with a colon is all that begin so, a row on the person too" "$( rigContacts --access-holders x:user-id:7 ) $? $( rigContacts --access-holders x:user-id: ) $?" \
	"holder hal Hal Client x:user-id:7 rig contact user:hal| 0 holder hal Hal Client x:user-id:7 rig contact user:hal|holder moe Moe x:user-id:70 projects farm/web-one user:moe| 0"
rigAssert "who had it taken away does not have it" "$( rigContacts --access-holders x:floor:2 ) $?" "holder hal Hal Client x:floor:2 projects farm/web-one user:hal role:support|holder una Una East x:floor:2 projects farm/web-one user:una team:east role:support| 0"
rigAssert "a feature is had by a star that names it, and not by what hides it" "$( rigContacts --access-holders feature:gauge-set ) $?" \
	"holder hal Hal Client feature:gauge-* projects farm/web-one user:hal role:support|holder kim Kim Quiet feature:gauge-* projects farm/web-one user:kim role:muted role:support|holder una Una East feature:gauge-* projects farm/web-one user:una team:east role:support| 0"
rigAssert "nobody gives nothing, and no keyword or two are refused" "$( rigContacts --access-holders x:none ) $? $( rigContacts --access-holders "" ) $? $( rigContacts --access-holders x:floor:2 hal ) $?" " 0  1  1"

echo "-- 8. as one who looks sees it --"
rigLooked="feature:power, feature:reset, x:dept:3, x:odd, x:none"
rigAssert "an admin who looks sees open what an admin could give and what the tier opens, and a feature of the owner closed, by a star too" \
	"$( rigFeature "$rigLooked" "" reset tier-admin ) $( rigFeature "$rigLooked" "" list tier-admin ) $( rigFeature "$rigLooked" "" power tier-admin ) $( rigFeature "feature:*" "" reset tier-admin ) $( rigFeature "feature:*" "" power tier-admin )" "open open shown open shown"
rigAssert "an owner who looks sees it as the person does" "$( rigFeature "$rigLooked" "" power tier-owner )" "open"
rigAssert "what is hidden from the person is hidden there too" "$( rigFeature "feature:power, hide:feature:power" "" power tier-admin ) $( rigFeature "hide:feature:list" "" list tier-admin )" "hidden hidden"
rigAssert "a keyword that only the owner gives, or that nobody declares, is not told" "$( rigPerson tier-client "" "$rigLooked" "" "" keyword tier-admin )" "keyword feature:reset|keyword x:dept:3|"
rigRows rig roles 'role:chief\trequires\tfeature:power hide:feature:reset\n'
rigAssert "a role that brings what only the owner gives is not told either, and what hides is" "$( rigPerson tier-client "" "role:chief" "" "" keyword tier-admin ) $( rigPerson tier-client "" "role:chief" "" "" keyword tier-owner )" \
	"keyword hide:feature:reset| keyword role:chief|keyword feature:power|keyword hide:feature:reset|"
rigAssert "a tier stands for somebody who has it alone, and only to be read" \
	"$( rigContacts --access-read tier:tier-client ) $? $( rigContacts --access-read tier:tier-contact ) $? $( rigContacts --access-read tier:tier-none ) $? $( rigContacts --access-card tier:tier-owner ) $? $( rigContacts --access-why tier:tier-owner role:support ) $?" \
	"tier team tier-client|held farm/web-one tier-client|feature gauge-set open farm/web-one Set the gauge Sets it| 0 tier team tier-contact|held farm/web-one tier-contact|feature gauge-set hidden farm/web-one Set the gauge Sets it| 0  1  1  1"
rigAssert "a role stands for somebody at the lowest tier who has it alone" "$( rigContacts --access-read role:muted ) $?" \
	"tier team tier-contact|held farm/web-one tier-contact|role muted muted|role support Support line|keyword role:muted|keyword role:support|keyword hide:feature:gauge-set|keyword feature:gauge-*|feature gauge-set hidden farm/web-one Set the gauge Sets it| 0"
rigLooked="tier team tier-client|tier rmm2 tier-contact|held farm/web-one tier-contact|role support Support line|keyword hide:feature:gauge-set|feature gauge-set hidden farm/web-one Set the gauge Sets it| 0"
rigAssert "the operation takes the tier of one who looks, beside a role too" "$( rigContacts --access-read hal --seen-by tier-admin ) $? $( rigContacts --access-read hal --role role:support --seen-by tier-admin ) $?" "$rigLooked $rigLooked"
rigAssert "a word that is no tier, none at all, another option beside a role, and a role that is no keyword, are refused" \
	"$( rigContacts --access-read hal --seen-by boss ) $? $( rigContacts --access-read hal --seen-by "" ) $? $( rigContacts --access-read hal --role role:support --none tier-admin ) $? $( rigContacts --access-read "role:a b" ) $? $( rigContacts --access-read role: ) $?" " 1  1  1  1  1"

echo "-- 9. a person who is suspended --"
rigContacts --collect-contact --id noa --name Noa --reached-by keeper-x > /dev/null || rigRefuse "the contact could not be recorded: $( < "$rigTmp/err" )"
rigLooked="$( rigContacts --access-read noa )"
rigAssert "the owner suspends one, who then has what a person with no tier has, and no keyword" \
	"$( rigContacts --collect-contact --id hal --suspended yes --reached-by keeper-x ) $? $( rigContacts --access-read hal ) $? $( rigContacts --access-holders x:user-id:7 ) $?" "CONTACT: hal updated| 0 $rigLooked 0  0"

echo "-- 10. a feature that everyone has --"
rigAssert "it is open to whoever signs in, in the role of a product too, and a word on the person closes it there" \
	"$( rigPerson tier-moot "" "" "" "" feature:hall )$( rigFeature "" product:alpha hall ) $( rigFeature hide:feature:hall product:alpha hall )" "feature hall open farm/two Hall The hall|open hidden"
rigAssert "a role that hides it does so in that role, and not in another one or in a tier" "$( rigPerson tier-client "" "role:quiet, role:tight" "" "" hides )" "hides role:quiet hall|"
rigAssert "a word on the person hides it in every tier and role" "$( rigPerson tier-client "" "role:tight, hide:feature:hall" "" "" hides )" "hides - hall|hides role:tight hall|"
rigAssert "the word for a group is that of the caller, and with none there is no role of a group" "$( rigGroups=crew rigPerson tier-client "alpha=tier-admin" "" crew:alpha "" held )$( rigGroups="" rigPerson tier-client "alpha=tier-admin" "" crew:alpha "" held )" "held farm/one tier-admin|held farm/two -|held farm/one -|held farm/two -|"
rigAssert "a star hides all of them" "$( rigPerson tier-client "" role:shut "" "" hides )" "hides role:shut hall|hides role:shut yard|"
rigAssert "a card says it too, and a read in one role does not" "$( ACCESS_CARD=1 rigPerson tier-client "" role:quiet "" "" hides )$( rigPerson tier-client "" role:quiet role:quiet "" hides )" "hides role:quiet hall|"

echo "-- 11. a limited project --"
rigRows projects lead 'feature\tdoor\tnobody\ttier-client\tDoor\tThe door
role:staff\ttitle\tStaff
role:boss\ttitle\tBoss
role:boss\trequires\tx:boss
user:ada\tprovides\trole:staff, role:first, role:lamp
'
rigFirst='feature\taaa-own\tnobody\ttier-client\tOwn\tOwn
role:first\ttitle\tFirst
user:ada\trequires\tfeature:aaa-own
role:staff\trequires\tfeature:aaa-own
'
rigLamp='role:first\trequires\tfeature:bbb-first
role:staff\ttitle\tTaken over
role:lamp\ttitle\tLamp
role:lamp\trequires\tfeature:lamp-see, role:bulb
role:lamp\trequires\tfeature:door, role:boss, feature:*, feature:lamp-*, feature:lamp-dim
role:lamp\tprovides\tshow:feature:door, hide:feature:door, x:from-lamp, show:feature:lamp-see
role:lamp\twithout\tfeature:lamp-dim, role:boss
role:bulb\trequires\tfeature:lamp-see
role:bare\ttitle\tBare
feature\tbbb-first\tnobody\ttier-client\tFirst\tFirst
feature\tlamp-see\tnobody\ttier-client\tSee\tSee
feature\tlamp-dim\tnobody\ttier-client\tDim\tDim
keyword\trole:bare\tflag\tone\ttier-client\tBare
keyword\tx:foreign\tflag\tone\ttier-client\tForeign
'
rigRows limited aaa "$rigFirst"
rigRows limited bbb "$rigLamp"
rigRows projects aaa "$rigFirst"
rigRows projects bbb "$rigLamp"
rigLayers="projects.lead limited.aaa limited.bbb"
rigAssert "a limited project gives rows to its own roles alone, which bring its own features and roles, one declared further down too" \
	"$( rigPerson tier-client "" "" "" "" "role keyword" )" \
	"role staff Staff|role first First|role lamp Lamp|role bulb bulb|keyword role:staff|keyword role:first|keyword role:lamp|keyword feature:lamp-see|keyword role:bulb|keyword show:feature:lamp-see|"
rigAssert "each row and word left out is said once" "$( LC_ALL=C tr '\n' '|' < "$rigTmp/err" )" \
	"access: farm/aaa: the row user:ada requires: passed over|access: farm/aaa: the row role:staff requires: passed over|access: farm/bbb: the row role:first requires: passed over|access: farm/bbb: the row role:staff title: passed over|access: farm/bbb: role:lamp requires feature:door: passed over|access: farm/bbb: role:lamp requires role:boss: passed over|access: farm/bbb: role:lamp requires feature:*: passed over|access: farm/bbb: role:lamp requires feature:lamp-*: passed over|access: farm/bbb: role:lamp provides show:feature:door: passed over|access: farm/bbb: role:lamp provides hide:feature:door: passed over|access: farm/bbb: role:lamp provides x:from-lamp: passed over|access: farm/bbb: role:lamp without role:boss: passed over|access: farm/bbb: the keyword x:foreign: passed over|"
rigAssert "its keyword rows count for its own words alone" "$( rigGivers x:foreign role:bare )" "owner client "
rigRows limited ccc 'feature\tdoor\tnobody\ttier-owner\tMine\tMine\nfeature\tccc-own\tnobody\ttier-owner\tOwn\tOwn\nformer\tccc-own\tdoor\nformer\tccc-own\tlamp-see\nformer\tccc-own\tccc-old\n'
rigLayers="projects.lead limited.ccc limited.bbb"
rigAssert "it does not change who gives the feature of another project, by a second declaration or by a former id" "$( rigGivers feature:door feature:lamp-see feature:ccc-old )" "client client owner "
rigLayers="projects.lead projects.aaa projects.bbb"
rigAssert "the same rows of a project that is not limited all count" "$( rigPerson tier-client "" "" "" "" "role keyword" ) $( rigGivers x:foreign role:bare )" \
	"role staff Taken over|role first First|role lamp Lamp|role bulb bulb|keyword role:staff|keyword role:first|keyword role:lamp|keyword feature:aaa-own|keyword feature:bbb-first|keyword feature:lamp-see|keyword role:bulb|keyword feature:door|keyword feature:*|keyword feature:lamp-*|keyword show:feature:door|keyword hide:feature:door|keyword x:from-lamp|keyword show:feature:lamp-see| client client "
rigLayers=""
## the operation, in a workspace of its own: farm/aaa-lamp is limited and comes first by name, farm/web-one is named in the setting, myx/myx.lamp is trusted by its name
rigWs="$rigTmp/ws-limited"
rigDistroWorkspace "$rigWs" farm || rigRefuse "the second scratch workspace could not be made"
mkdir -p "$rigWs/.local/agents/members/keeper-x" "$rigWs/.local/temp" "$rigWs/source/myx" "$rigWs/source/farm/web-one/data" "$rigWs/source/farm/aaa-lamp/data" "$rigWs/source/myx/myx.lamp/data" || exit 1
cp "$rigTmp/ws/.local/agents/members/keeper-x/SKILL.md" "$rigTmp/ws/.local/agents/members/keeper-x/keeper-x.basic.md" "$rigWs/.local/agents/members/keeper-x/" || exit 1
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\nMDAT_ACCESS_PROJECTS=farm/web-one\n' "$( id -un )" > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'Name: myx\n' > "$rigWs/source/myx/repository.inf"
rigDistroProject "$rigWs" farm web-one $'Declares: magic-team:access:data/access.list\n' && rigDistroProject "$rigWs" farm aaa-lamp $'Declares: magic-team:access:data/access.list\n' && rigDistroProject "$rigWs" myx myx.lamp $'Declares: magic-team:access:data/access.list\n' || rigRefuse "the projects could not be made"
printf 'feature\tgauge-set\ttier-client\ttier-admin\tSet the gauge\tSets it\nuser:bo\tprovides\trole:lamp\n' > "$rigWs/source/farm/web-one/data/access.list"
printf 'feature\tgauge-set\tnobody\ttier-admin\tTaken\tTaken\nfeature\tlamp-see\tnobody\ttier-admin\tLamp\tLamp\nuser:bo\trequires\tx:lamp-grab\nrole:lamp\trequires\tfeature:lamp-see\n' > "$rigWs/source/farm/aaa-lamp/data/access.list"
printf 'user:bo\trequires\tx:from-myx\n' > "$rigWs/source/myx/myx.lamp/data/access.list"
cd "$rigWs" || exit 1
rigContacts --collect-contact --id bo --name Bo --organisation acme --tier tier-client --reached-by keeper-x > /dev/null || rigRefuse "the contact could not be recorded: $( < "$rigTmp/err" )"
## a limited project, so the owner of the rig approves its files first
rigContacts --access-project-approve farm/aaa-lamp "$( rigContacts --access-projects | LC_ALL=C awk '{ print $3 ; }' )" > /dev/null || rigRefuse "the project could not be approved: $( < "$rigTmp/err" )"
rigBrought(){ ## the keyword and feature rows of bo
	rigContacts --access-read bo | LC_ALL=C tr '|' '\n' | LC_ALL=C awk '/^(keyword|feature) / { printf "%s|", $0 ; }'
}
rigAssert "a limited project takes no word and no feature of a trusted one, and a myx project or a named one is trusted" "$( rigBrought )" \
	"keyword role:lamp|keyword x:from-myx|keyword feature:lamp-see|feature gauge-set open farm/web-one Set the gauge Sets it|feature lamp-see open farm/aaa-lamp Lamp Lamp|"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\nMDAT_ACCESS_PROJECTS=farm/web-one, farm/aaa-lamp\n' "$( id -un )" > "$rigWs/.local/.agents/magic-team.agent.env"
rigAssert "a project named in MDAT_ACCESS_PROJECTS is trusted" "$( rigBrought )" \
	"keyword x:lamp-grab|keyword role:lamp|keyword x:from-myx|keyword feature:lamp-see|feature gauge-set hidden farm/aaa-lamp Taken Taken|feature lamp-see open farm/aaa-lamp Lamp Lamp|"

printf 'AgentsContactsKeywordAccessCheck: %s passed, %s failed\n' "$rigPasses" "$rigFails"
[ "$rigFails" = 0 ]
