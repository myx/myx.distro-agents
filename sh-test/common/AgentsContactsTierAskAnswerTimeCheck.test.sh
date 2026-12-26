#!/usr/bin/env bash
## Behavioural check on the answer times of a scoped tier ask, in a rig: the thread verdict reader is stubbed, one answer a
## conversation, and the record is read after each poll. Held:
##   1. the first owner by answer time decides, not the first holder line
##   2. the configured owner competes by time as any owner does
##   3. an answer with no time (a click) ranks after the timed ones
##   4. each answer a poll sees is kept once in the record as `holder-answer: <who> <verdict> <at>`, inside its header; a changed answer is added
## Offline; only the rig's own tree is read.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsContactsTierAskAnswerTimeCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
## Person records in the store writer's form, the fields the tier read takes.
mkdir -p "$rigTmp/data/contacts/persons" "$rigTmp/ws/.local/temp" "$rigTmp/home"
for rigId in own1 own2 ; do
	printf -- '---\nid: %s\nname: %s\ntier: tier-contact\nscope-tiers: farm=tier-owner\n---\n' "$rigId" "$rigId" > "$rigTmp/data/contacts/persons/$rigId.md"
done
printf -- '---\nid: low\nname: low\ntier: tier-client\n---\n' > "$rigTmp/data/contacts/persons/low.md"
rigRecord(){ ## holder ids...
	local holderId
	{ printf -- '---\nstatus: reply-pending\nowner: keeper-x\nchannel: COWN\nrequest-scope: farm\n'
		for holderId in "$@" ; do printf 'holder: %s keeper-x C-%s 1.1 U-%s\n' "$holderId" "$holderId" "$holderId" ; done
		printf -- '---\n\n# Question asked\n\nwords\n' ; } > "$rigTmp/ask.md"
	: > "$rigTmp/settle.log"
}
rigPoll(){ ## answers `<conversation>=<verdict>@<ts>`..., the ts empty for a click
	env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin" MDLT_ORIGIN="$MDLT_ORIGIN" MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigTmp/data" MDSC_CMD=rig RIG_TMP="$rigTmp" RIG_ANSWERS="$*" bash -c '
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/questions/AgentsTools.Authority.decl.include" || exit 99
		AgentsToolsEscalation(){ :; }
		AgentsToolsEscalationThreadVerdict(){ ## member, file, id, channel, ...
			local stubRow
			for stubRow in $RIG_ANSWERS ; do
				[ "${stubRow%%=*}" = "$4" ] || continue
				stubRow="${stubRow#*=}"
				printf "%s\tU1\n" "${stubRow%@*}"
				[ -z "${stubRow#*@}" ] || printf "ANSWER-TS\t%s\n" "${stubRow#*@}"
				return 0
			done
			printf "OPEN\t\n"
		}
		AgentsToolsAuthorityRequestSettle(){ printf "%s %s\n" "$2" "$3" >> "$RIG_TMP/settle.log" ; }
		AgentsToolsAuthorityTierAskRead "$RIG_TMP/ask.md"' rig > "$rigTmp/poll.out" 2>&1
	rigRc=$?
}
rigSettled(){ cat "$rigTmp/settle.log" ; }
rigKept(){ ## -- the kept answers, `<who> <verdict>` each, comma separated
	sed -n 's/^holder-answer: \([^ ]* [^ ]*\) .*/\1/p' "$rigTmp/ask.md" | tr '\n' ','
}

echo "-- 1. the first owner by answer time decides --"
rigRecord own1 own2
rigPoll C-own1=no@1700000900.000001 C-own2=yes@1700000800.000001
rigAssert "the later line with the earlier answer decides" "$rigRc $( rigSettled )" "0 yes own2"

echo "-- 2. the configured owner competes by time --"
rigRecord own1
rigPoll COWN=no@1700000900.000001 C-own1=yes@1700000800.000001
rigAssert "an earlier contact owner stands before the configured owner" "$( rigSettled )" "yes own1"
rigRecord own1
rigPoll COWN=no@1700000700.000001 C-own1=yes@1700000800.000001
rigAssert "an earlier configured owner stands before the contact owner" "$( rigSettled )" "no owner"

echo "-- 3. an answer with no time ranks after the timed ones --"
rigRecord own1 own2
rigPoll C-own1=no@ C-own2=yes@1700000800.000001
rigAssert "the timed answer decides over a click" "$( rigSettled )" "yes own2"
rigRecord own1
rigPoll C-own1=no@
rigAssert "a click alone decides" "$( rigSettled )" "no own1"

echo "-- 4. each answer is kept once --"
rigRecord low own1
rigPoll C-low=yes@1700000800.000001
rigPoll C-low=yes@1700000800.000001
rigAssert "one line after two polls that saw one answer, nothing settled" "$( rigKept ) $( rigSettled )" "low yes, "
rigAssert "the line stands inside the header, with its time" "$( sed -n '2,/^---$/p' "$rigTmp/ask.md" | grep -c -E '^holder-answer: low yes [0-9]{4}-[0-9]{2}-[0-9]{2} [0-9:]{5} [+-][0-9]{4}$' || : )" "1"
rigPoll C-low=no@1700000900.000001
rigAssert "a changed answer is added" "$( rigKept )" "low yes,low no,"
rigAssert "the body of the record stands as it was" "$( sed -n '/^# Question asked$/,$p' "$rigTmp/ask.md" | tr '\n' '|' )" "# Question asked||words|"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ CONTACTS TIER ASK ANSWER TIME CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'CONTACTS_TIER_ASK_ANSWER_TIME: OK (%d assertions, offline, rig tree only)\n' "$rigPasses"
