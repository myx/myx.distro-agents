#!/usr/bin/env bash
## Behavioural check on the one addressing rule standing in two texts: owedAddressed in sh-lib/member/AgentsOwedRepliesRule.awk, and
## the copy AgentsToolsOwedRepliesNewest carries in sh-lib/member/AgentsTools.OwedReplies.decl.include, whose call path starts no process.
## Held: over one corpus of rows, the two answer the same for every row, and the corpus spans both answers, so a constant either side
## cannot pass.
## Red recipe: change one text and not the other. A copy of the include with the `*_<member>_*` clause deleted answers no for a row
## whose only naming is that header, where the awk rule answers yes, and this check reports the two lists differ.
## Offline: a temp workspace, no Slack, no network.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigPackage/sh-lib/member/AgentsTools.OwedReplies.decl.include" ] || rigRefuse "the owed-replies include is not in the package"
[ -f "$rigPackage/sh-lib/member/AgentsOwedRepliesRule.awk" ] || rigRefuse "the addressing rule is not in the package"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsOwedRepliesRuleParityCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+rwX -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
mkdir -p "$rigTmp/.local/agents/schedule/owed" "$rigTmp/.local/agents/cache" "$rigTmp/.local/cache/comms/slack" || exit 1
export MMDAPP="$rigTmp"
rigMember="keeper-rig" rigMemberId="USELFRIG1"
printf 'generation 1\n%s=%s=self=-=-=-\nhuman-owner=UOWNERRIG=owner=-=-=-\n' "$rigMember" "$rigMemberId" > "$rigTmp/.local/agents/cache/slack-identities.cache" || exit 1
. "$rigPackage/sh-lib/member/AgentsTools.OwedReplies.decl.include" || exit 1
rigStore="$rigTmp/.local/agents/schedule/owed/$rigMember"
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 )) ; printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
	return 0
}

## The corpus, one row a case: the address, the text, and the `own` field where the row carries one. Between them the rows name the
## member every way the rule allows, and name it in none of them, so both answers appear on each side.
rigCorpus="$rigTmp/corpus"
printf '%s\n' \
	'slack:C0RIGTEAM1:1794217000.000001	a plain line that names nobody	' \
	'slack:C0RIGTEAM1:1794217001.000001	@keeper-rig where does it go?	' \
	'slack:C0RIGTEAM1:1794217002.000001	*_keeper-rig_* a tooling header	' \
	'slack:C0RIGTEAM1:1794217003.000001	[ask: aaaa-0001] an ask	' \
	'slack:C0RIGTEAM1:1794217004.000001	[inbox: keeper-rig] an inbox item	' \
	'slack:C0RIGTEAM1:1794217005.000001	<@USELFRIG1> a mention by account id	' \
	'slack:C0RIGTEAM1:1794217006.000001	yes, go ahead	own' \
	'slack:D0RIGDM01:1794217007.000001	a line of a direct conversation	' \
	'slack:C0RIGTEAM1:1794217008.000001	<@UOTHERRIG> a mention of somebody else	' \
	'slack:C0RIGTEAM1:1794217009.000001	@another-member names another member	' \
	> "$rigCorpus" || rigRefuse "the corpus could not be written"
## What the rule answers for that corpus, one answer a row: every clause keeps its own row, and row 1 with the last two are turned away.
rigWant="0 1 1 1 1 1 1 1 0 0"
## The verdict program is a file, because `awk -f` takes no inline program beside it: a program given as an operand would be read
## as one more input file, and awk would print nothing at all.
printf '{ printf "%%s ", ( owedAddressed( $1, $2, $3 ) ? 1 : 0 ) ; }\n' > "$rigTmp/verdict.awk" || rigRefuse "the verdict program could not be written"

echo "-- 1. the awk rule answers the corpus by the rule --"
rigAwk="$( awk -F'\t' -v memberName="$rigMember" -v memberId="$rigMemberId" \
	-f "$rigPackage/sh-lib/member/AgentsOwedRepliesRule.awk" -f "$rigTmp/verdict.awk" "$rigCorpus" )" || rigRefuse "the awk rule did not run"
rigAssert "owedAddressed, row by row" "${rigAwk% }" "$rigWant"

echo "-- 2. the pick answers the same corpus the same way --"
## The pick's rule is a shell restatement of the awk rule, so its own red is the restatement broken by one clause: the same copy of
## the include with only the `*_<member>_*` clause dropped. A second package carries that copy, and the pick loads it here.
rigChangePackage="$rigTmp/package"
mkdir -p "$rigChangePackage/sh-lib/member" || rigRefuse "the changed package could not be stood up"
LC_ALL=C awk '
	BEGIN { dropText = "|*\"*_${2:-}_*\"*" ; }
	{ lineText = $0 ; }
	index( lineText, dropText ) > 0 { atIndex = index( lineText, dropText ) ; print substr( lineText, 1, atIndex - 1 ) substr( lineText, atIndex + length( dropText ) ) ; next ; }
	{ print lineText ; }
' "$rigPackage/sh-lib/member/AgentsTools.OwedReplies.decl.include" > "$rigChangePackage/sh-lib/member/AgentsTools.OwedReplies.decl.include" \
	|| rigRefuse "the changed copy could not be written"
## Where the tree still holds the clause, the copy must differ from it, or the red case was never built. A tree that already lacks
## the clause gives a copy of the same text, and the assertion below is then red on the tree itself.
if LC_ALL=C grep -q -F -- '*_${2:-}_*' "$rigPackage/sh-lib/member/AgentsTools.OwedReplies.decl.include" ; then
	cmp -s "$rigPackage/sh-lib/member/AgentsTools.OwedReplies.decl.include" "$rigChangePackage/sh-lib/member/AgentsTools.OwedReplies.decl.include" \
		&& rigRefuse "the changed copy is the same text, so the red case was never built"
fi
## One row in the store at a time, so each pick's answer is about that row alone. Every row carries the same old epoch, so no filter but
## the rule decides, and the store is written whole each turn.
rigPick=""
rigPickChanged=""
while IFS=$'\t' read -r rigAddress rigText rigOwn ; do
	if [ -z "$rigOwn" ] ; then
		printf '%s\t%s\t%s\t%s\n' 1794216000 "$rigAddress" UPERSON01 "$rigText" > "$rigStore" || rigRefuse "the store could not be written"
	else
		printf '%s\t%s\t%s\t%s\t%s\n' 1794216000 "$rigAddress" UPERSON01 "$rigText" "$rigOwn" > "$rigStore" || rigRefuse "the store could not be written"
	fi
	rm -f "$rigStore.dismissed"
	if AgentsToolsOwedRepliesNewest rigPicked "$rigMember" 2> /dev/null ; then
		rigPick="$rigPick 1"
	else
		rigPick="$rigPick 0"
	fi
	if ( . "$rigChangePackage/sh-lib/member/AgentsTools.OwedReplies.decl.include" || exit 1 ; AgentsToolsOwedRepliesNewest rigPicked "$rigMember" 2> /dev/null ) ; then
		rigPickChanged="$rigPickChanged 1"
	else
		rigPickChanged="$rigPickChanged 0"
	fi
done < "$rigCorpus"
rigAssert "the pick of a place to answer, row by row" "${rigPick# }" "$rigWant"

echo "-- 3. control: the corpus spans both answers, so a constant either side cannot pass --"
rigAssert "the rule keeps a row and turns a row away" \
	"$( printf '%s\n' $rigWant | LC_ALL=C sort -u | tr '\n' ' ' )" "0 1 "

echo "-- 4. red: the pick with the header clause dropped answers one row the other way --"
rigRowDiff="$( set -- $rigPick ; rigAt=0 ; for rigGot in $rigPickChanged ; do rigAt=$(( rigAt + 1 )) ; [ "$1" = "$rigGot" ] || printf '%s ' "$rigAt" ; shift ; done )"
rigAssert "the header clause is load-bearing: its row answers otherwise without it" "${rigRowDiff% }" "3"

printf '%s: %s passed, %s failed\n' "${0##*/}" "$rigPassCount" "$rigFailCount"
[ "$rigFailCount" = 0 ]
