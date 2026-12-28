#!/usr/bin/env bash
## Behavioural check on the console's list of the questions that wait on an answer, run rather than read, against a rig workspace built here: `--manager-pending-reply-read` with none of `--id`
## and the filters `--scope <word>`, `--contact <id>`, `--product <name>` and `--closed`. Held:
##   1. THE LIST: the open questions of the live store and of the questions store, newest asked first: the row `store pending present <count> open`, then for each question its row `ask <id> <status> <kind> <scope> <of> <owner> <address-to> <asked at>`,
##      a row `holder <id> <contact id>` for each holder the record names, a row `answer <id> <who> <verdict> <at>` for each answer the record holds (the settled one, and each `holder-answer:` line, one a person), and the row
##      `quorum <id> <open|closed|withdrawn> <holders> <answers>`. An absent value reads `-`.
##   2. THE FILTERS: `--scope` keeps the questions of that scope word, `--contact` those about the contact, naming it a holder or answered by it, `--product` those of a scope that is the product, each alone and together.
##   3. CLOSED: `--closed` lists the questions that are no longer open, answered or withdrawn, from the live store, its closed folder and the questions store, with who answered, and the filters apply to them too.
##   4. REFUSED: a word that is none of the options, an option with no value, a value that is no scope word, contact id or product id, and a filter beside `--id`: one error line, rc 1, nothing on stdout.
##   5. ONLY A READ: no file of the team data or of the stores of the questions is made, changed or removed. Offline; only the rig’s own tree is read.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigTools="${rigHere%/sh-lib}/sh-scripts/DistroAgentsTools.fn.sh"
rigContacts="${rigHere%/sh-lib}/sh-scripts/DistroAgentsContacts.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTools" ] && [ -f "$rigContacts" ] || rigRefuse "the tools are not at the origin this workspace resolves: ${rigHere%/sh-lib}/sh-scripts"
rigCommon="$( command -v myx.common )" || rigRefuse "myx.common is not on the path of this check, which the source scan of the product map calls"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerPendingReplyListCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigData="$rigTmp/data" rigBare="$rigTmp/bare"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/members/keeper-x" "$rigWs/.local/questions" "$rigBare/.local/.agents" "$rigHome" "$rigData"
rigAcct="$( id -un 2> /dev/null )" || rigAcct="unknown"
rigAcct="$( printf '%s' "$rigAcct" | LC_ALL=C tr -s ' \t\r\n' '_' )"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$rigAcct" > "$rigWs/.local/.agents/magic-team.agent.env"
printf -- '---\nname: keeper-x\ndescription: rig member\n---\n' > "$rigWs/.local/agents/members/keeper-x/SKILL.md"
printf 'rig\n' > "$rigWs/.local/agents/members/keeper-x/keeper-x.basic.md"
rigRc=0
rigEnv(){ ## words -- the call, as a clean child of the rig, its rc in rigRc, its output in out and err
	rigRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="${rigCommon%/*}:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="${rigAt:-$rigWs}" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="${rigDataAt:-$rigData}" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" || rigRc=$?
}
rigRows(){ ## the output rows, a TAB written `|`, a line `/`
	LC_ALL=C grep -v '^SystemContext:' "$rigTmp/out" | LC_ALL=C tr '\t' '|' | LC_ALL=C tr '\n' '/'
}
rigSet(){ ## record file, name, value -- one header of a record written by the owner of the records
	rigEnv bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/questions/AgentsTools.Authority.decl.include" && AgentsToolsAuthorityFieldSet "$@"' rig "$@"
	[ "$rigRc" = 0 ] || rigRefuse "a header of the rig could not be written: $( cat "$rigTmp/err" )"
}
rigOpen(){ ## store, kind, asked at, further words of the open... -- the id of the record opened in rigId
	local openStore="$1" openKind="$2" openAt="$3"
	shift 3
	rigNo=$(( ${rigNo:-0} + 1 ))
	printf '# Ask\n\nMay I?\n' | rigEnv bash "$rigTools" --intern-op-pending-reply-open keeper-x ${openStore:+--store "$openStore"} --to CRIG1 --session-id none --kind "$openKind" --address-to human-owner \
		--channel CRIG1 --question-ts "1.$rigNo" --thread-ts "1.$rigNo" --addressees URIG "$@"
	rigId="$( LC_ALL=C grep -v '^SystemContext:' "$rigTmp/out" | sed -n 1p )"
	[ -n "$rigId" ] || rigRefuse "a pending question of the rig could not be opened: $( cat "$rigTmp/err" )"
	rigFile="$rigWs/.local/agents/pending/$rigId.md"
	[ -n "$openStore" ] && rigFile="$rigWs/.local/questions/$rigId.md"
	rigSet "$rigFile" asked-at "$openAt"
}
rigFile=""
rigId=""
for rigWho in ada boss cy ; do
	rigEnv bash "$rigContacts" --collect-contact --id "$rigWho" --name "$rigWho" --email "$rigWho@example.org" --reached-by keeper-x --tier tier-admin
	[ "$rigRc" = 0 ] || rigRefuse "the contact $rigWho of the rig could not be recorded: $( cat "$rigTmp/err" )"
done
rigEnv bash "$rigContacts" --collect-product --id alpha --name Alpha
[ "$rigRc" = 0 ] || rigRefuse "the product of the rig could not be recorded: $( cat "$rigTmp/err" )"

## A: open tier ask for ada at alpha, held by boss and ada. B: a tier ask for cy at beta settled by boss. C: a plain open question of the live store. D: open tier ask for boss at alpha held by three,
## one has answered. E: a plain question of the live store answered, now in its closed folder. F: a tier ask for ada at alpha its asker withdrew.
rigOpen questions decision "2026-12-26 03:00 +0200" --select one --options 'a: yes' --request-of ada --requester keeper-x --request-mode enqueue --request-what 'the tier of the contact ada for the scope alpha' --request-scope alpha \
	--holders "boss keeper-x D1 1.2 UB
ada keeper-x D2 1.3 UA"
rigA="$rigId"
rigOpen questions decision "2026-12-26 02:50 +0200" --select one --options 'a: yes' --request-of cy --requester keeper-x --request-mode enqueue --request-what 'the tier of the contact cy for the scope beta' --request-scope beta \
	--holders "boss keeper-x D1 1.2 UB"
rigB="$rigId" rigBFile="$rigFile"
rigSet "$rigBFile" status reply-received verdict approved answered-by boss answered-at "2026-12-26 03:10 +0200"
rigOpen "" question "2026-12-26 02:40 +0200"
rigC="$rigId"
rigOpen questions decision "2026-12-26 02:30 +0200" --select one --options 'a: yes' --request-of boss --requester keeper-x --request-mode enqueue --request-what 'the tier of the contact boss for the scope alpha' --request-scope alpha \
	--holders "boss keeper-x D1 1.2 UB
ada keeper-x D2 1.3 UA
cy keeper-x D3 1.4 UC"
rigD="$rigId"
rigSet "$rigFile" holder-answer "boss approved 2026-12-26 03:20 +0200"
## The authority appends a second line inside the header when a person changes their answer; the list shows the latest line of a person. It is written by the authority's own read of the tier ask, with the thread read and the decision stubbed: boss answers declined.
rigEnv bash -c 'export TZ=Etc/GMT-2 ; . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/questions/AgentsTools.Authority.decl.include"
	AgentsToolsEscalation(){ : ; } ; AgentsToolsContactsTiers(){ : ; } ; AgentsToolsContactsTiersTierAskDecide(){ echo open ; }
	AgentsToolsEscalationThreadVerdict(){ if [ "$7" = UB ] ; then printf "declined\nANSWER-TS\t1798248300" ; else printf OPEN ; fi ; }
	AgentsToolsAuthorityTierAskRead "$1"' rig "$rigFile"
[ "$rigRc" = 0 ] || rigRefuse "the changed answer of the rig could not be written: $( cat "$rigTmp/err" )"
rigOpen "" question "2026-12-26 02:00 +0200"
rigE="$rigId"
rigEnv bash "$rigTools" --intern-op-pending-reply-close "$rigE" --status reply-received --verdict yes --answered-by user-rig --quiet --no-decision
[ "$rigRc" = 0 ] || rigRefuse "the question E of the rig could not be closed: $( cat "$rigTmp/err" )"
rigSet "$rigWs/.local/agents/pending/closed/$rigE.md" resolved-at "2026-12-26 02:05 +0200"
rigOpen questions decision "2026-12-26 01:50 +0200" --select one --options 'a: yes' --request-of ada --requester keeper-x --request-mode enqueue --request-what 'the tier of the contact ada for the scope alpha' --request-scope alpha \
	--holders "boss keeper-x D1 1.2 UB"
rigF="$rigId"
rigSet "$rigFile" status withdrawn withdrawn-by keeper-x
rigSums(){ ## -- every file the read looks at as one sum: the team data and the stores of the questions
	( cd "$rigTmp" && find data ws/.local/agents/pending ws/.local/questions -type f -exec cksum {} + | LC_ALL=C sort | cksum )
}
rigBefore="$( rigSums )"
rigRead="--manager-pending-reply-read"
rigRowA="ask|$rigA|reply-pending|decision|alpha|ada|keeper-x|human-owner|2026-12-26 03:00 +0200/holder|$rigA|boss/holder|$rigA|ada/quorum|$rigA|open|2|0/"
rigRowC="ask|$rigC|reply-pending|question|-|-|keeper-x|human-owner|2026-12-26 02:40 +0200/quorum|$rigC|open|0|0/"
rigRowD="ask|$rigD|reply-pending|decision|alpha|boss|keeper-x|human-owner|2026-12-26 02:30 +0200/holder|$rigD|boss/holder|$rigD|ada/holder|$rigD|cy/answer|$rigD|boss|declined|2026-12-26 03:25 +0200/quorum|$rigD|open|3|1/"
rigRowB="ask|$rigB|reply-received|decision|beta|cy|keeper-x|human-owner|2026-12-26 02:50 +0200/holder|$rigB|boss/answer|$rigB|boss|approved|2026-12-26 03:10 +0200/quorum|$rigB|closed|1|1/"
rigRowE="ask|$rigE|reply-received|question|-|-|keeper-x|human-owner|2026-12-26 02:00 +0200/answer|$rigE|user-rig|yes|2026-12-26 02:05 +0200/quorum|$rigE|closed|0|1/"
rigRowF="ask|$rigF|withdrawn|decision|alpha|ada|keeper-x|human-owner|2026-12-26 01:50 +0200/holder|$rigF|boss/quorum|$rigF|withdrawn|1|0/"

echo "-- 1. the list of the open questions --"
rigEnv bash "$rigTools" $rigRead
rigAssert "the open ones of both stores, newest asked first, each with its holders, its answers so far and its quorum state" "$rigRc $( rigRows )" "0 store|pending|present|3|open/$rigRowA$rigRowC$rigRowD"
rigAssert "a question that is answered or withdrawn is not in it" "$( rigRows | LC_ALL=C grep -c -E "$rigB|$rigE|$rigF" || : )" "0"

## The owner of the records gives their rows in one pass: a person's changed answer is one row, the later one.
rigEnv bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/questions/AgentsTools.PendingPaths.decl.include" && AgentsToolsPendingPathsRecordRows open'
rigAssert "the rows of the owner: one record row and one answer row, the later one, for the question D" "$( awk -F'\t' -v wantId="$rigD" '$1 == "record" && $2 == wantId { recordCount++ ; } $1 == "answer" && $2 == wantId { answerCount++ ; lastAnswer = $3 "|" $4 "|" $5 ; } END { print ( recordCount + 0 ) " " ( answerCount + 0 ) " " lastAnswer ; }' "$rigTmp/out" )" "1 1 boss|declined|2026-12-26 03:25 +0200"

echo "-- 2. the filters --"
rigEnv bash "$rigTools" $rigRead --scope alpha
rigAssert "--scope keeps the open questions of that scope word" "$rigRc $( rigRows )" "0 store|pending|present|2|open/$rigRowA$rigRowD"
rigEnv bash "$rigTools" $rigRead --contact cy
rigAssert "--contact keeps the questions that name it a holder" "$rigRc $( rigRows )" "0 store|pending|present|1|open/$rigRowD"
rigEnv bash "$rigTools" $rigRead --contact ada
rigAssert "--contact keeps a question about the contact and one it holds alike" "$rigRc $( rigRows )" "0 store|pending|present|2|open/$rigRowA$rigRowD"
rigEnv bash "$rigTools" $rigRead --product alpha
rigAssert "--product keeps the questions whose scope is the product" "$rigRc $( rigRows )" "0 store|pending|present|2|open/$rigRowA$rigRowD"
rigEnv bash "$rigTools" $rigRead --scope alpha --contact cy --product alpha
rigAssert "the filters together keep what meets every one" "$rigRc $( rigRows )" "0 store|pending|present|1|open/$rigRowD"
mkdir -p "$rigTmp/nodata"
rigDataAt="$rigTmp/nodata" rigEnv bash "$rigTools" $rigRead --product alpha
rigAssert "--product with no store of contacts to name the products: refused in one line, rc 1, nothing on stdout" "$rigRc $( LC_ALL=C grep -v -c '^SystemContext:' "$rigTmp/out" || : ) $( LC_ALL=C grep -c 'ERROR' "$rigTmp/err" || : )" "1 0 1"
rigEnv bash "$rigTools" $rigRead --scope nowhere
rigAssert "a filter nothing meets gives the store row alone" "$rigRc $( rigRows )" "0 store|pending|present|0|open/"

echo "-- 3. the closed questions --"
rigEnv bash "$rigTools" $rigRead --closed
rigAssert "--closed lists what is no longer open, from the live store, its closed folder and the questions store, with who answered" "$rigRc $( rigRows )" "0 store|pending|present|3|closed/$rigRowB$rigRowE$rigRowF"
rigEnv bash "$rigTools" $rigRead --closed --contact boss
rigAssert "the filters apply to them: a holder, and the one that answered" "$rigRc $( rigRows )" "0 store|pending|present|2|closed/$rigRowB$rigRowF"
rigEnv bash "$rigTools" $rigRead --closed --scope beta
rigAssert "a scope of the closed ones" "$rigRc $( rigRows )" "0 store|pending|present|1|closed/$rigRowB"
rigEnv bash "$rigTools" $rigRead --closed --product alpha
rigAssert "a product of the closed ones" "$rigRc $( rigRows )" "0 store|pending|present|1|closed/$rigRowF"
rigAt="$rigBare" rigEnv bash "$rigTools" $rigRead
rigAssert "a workspace with no store of questions says so in its one row" "$rigRc $( rigRows )" "0 store|pending|absent|0|open/"

echo "-- 3b. the project arm of --product --"
## A project of the product alpha, and an open question whose scope is that project: --product alpha keeps it by the project, --product beta does not.
mkdir -p "$rigWs/source/myx/rig-proj"
printf 'Name: myx\n' > "$rigWs/source/myx/repository.inf"
printf 'Name: myx/rig-proj\nDeclares: magic-team:product:alpha\n' > "$rigWs/source/myx/rig-proj/project.inf"
rigOpen questions decision "2026-12-26 01:40 +0200" --select one --options 'a: yes' --request-of ada --requester keeper-x --request-mode enqueue --request-what 'the tier of the contact ada for the scope myx/rig-proj' --request-scope myx/rig-proj \
	--holders "boss keeper-x D1 1.2 UB"
rigP="$rigId" rigPFile="$rigFile"
## A question closed with no reply known is closed, as an answered one is.
rigOpen "" question "2026-12-26 01:30 +0200"
rigG="$rigId"
rigEnv bash "$rigTools" --intern-op-pending-reply-close "$rigG" --status reply-unknown --quiet --no-decision
[ "$rigRc" = 0 ] || rigRefuse "the question G of the rig could not be closed: $( cat "$rigTmp/err" )"
rigEnv bash "$rigTools" $rigRead --closed
rigAssert "a question closed as reply-unknown has the quorum state closed" "$rigRc $( rigRows | LC_ALL=C grep -c -F -- "quorum|$rigG|closed|0|0/" || : )" "0 1"
rigBefore="$( rigSums )"
rigEnv bash "$rigTools" $rigRead --product alpha
rigAssert "--product keeps a question whose scope is a project of the product" "$rigRc $( rigRows | LC_ALL=C grep -c -F -- "ask|$rigP|" || : )" "0 1"
rigEnv bash "$rigTools" $rigRead --product beta
rigAssert "--product of another product drops it" "$rigRc $( rigRows | LC_ALL=C grep -c -F -- "ask|$rigP|" || : )" "0 0"

echo "-- 4. refusals --"
for rigWords in "--bogus" "--scope" "--scope a;b" "--contact" "--contact Ada" "--product" "--product A_b" "--id $rigC --closed" "--closed extra" ; do
	rigEnv bash "$rigTools" $rigRead $rigWords
	rigAssert "refused in one line, nothing on stdout: $rigWords" "$rigRc $( LC_ALL=C grep -v -c '^SystemContext:' "$rigTmp/out" || : ) $( LC_ALL=C grep -c 'ERROR' "$rigTmp/err" || : )" "1 0 1"
done
## A store that is there and cannot be read is an error, never `absent`.
chmod 000 "$rigPFile"
rigEnv bash "$rigTools" $rigRead
chmod 600 "$rigPFile"
rigAssert "a record that cannot be read: an error, nothing on stdout" "$rigRc $( LC_ALL=C grep -v -c '^SystemContext:' "$rigTmp/out" || : ) $( LC_ALL=C grep -c 'ERROR' "$rigTmp/err" || : )" "1 0 1"

echo "-- 5. only a read --"
rigAssert "no file of the team data or of the stores of the questions was made, changed or removed" "$( rigSums )" "$rigBefore"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ MANAGER PENDING REPLY LIST CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_PENDING_REPLY_LIST: OK (%d assertions, offline, rig tree only)\n' "$rigPasses"
