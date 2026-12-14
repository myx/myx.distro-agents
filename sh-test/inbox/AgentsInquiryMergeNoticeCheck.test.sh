#!/usr/bin/env bash
## Behavioural check on the merge notice of --upsert-inbox-inquiry: a filing whose subject matches an open inquiry
## from the same sender is merged into it, and the merge notice is said only where the write is stored.
## Held, against a temp store only:
##   1. Control: a filing on a new subject is stored, and the call says it wrote it -- so the rig can write.
##   2. A filing on the open inquiry's own subject is merged into it, and a merge the store refuses (neither its inbox folder nor
##      the item can be written) is not stored: the refusal is the store's, never the contract's on the merged item's own frontmatter.
##   3. The refused merge says no success notice: the output holds no "instead of a second item".
##   4. The refused merge names the filing as not stored.
##   5. The target item is unchanged: it holds the first filing's text and no "## Added" heading.
##   6. No second item of the merged filing's name is left in the inbox.
##   7. The merge stores (match, then append): the same filing, the folder writable again, is appended to the open
##      inquiry under "## Added", the inquiry whole with its own frontmatter, and the success notice is said.
##   9. An addressee the schedule starts no duty for is said to the sender, the item filed where it was filed: a member on vacation is disabled in
##      this workspace (and the line names the tooling-requests address where the settings name one, and the warning-* way where not), a member that
##      is not standing runs no standing duty, a standing member with no flag is said nothing of, and magic-coordinator is told the member is not started.
##      A member whose directory the lookup does not find is told the lookup failed, and nothing of a duty or a start.
##   8. A queue request joins only one of its own target: two update requests of one wording and two targets are two items, since the
##      librarian's queue takes one target an item, and a second request of the first's target still joins it.
## Every call goes through one `env -i` whose child refuses to run outside this rig's mktemp tree; no Slack, no mail.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigFn="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsItems.fn.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -x "$rigFn" ] || rigRefuse "dispatcher not found: $rigFn"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsInquiryMergeNoticeCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
## The inbox folder is made unwritable for one call below: its mode is given back before the tree goes, whatever ends the run.
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
rigData="$rigTmp/data"
rigSkills="$rigTmp/skills"
## The inbox's folder is the write's own to make (AgentsToolsInboxPlaceReady): the control below makes it through the operation.
mkdir -p "$rigTmp/ws/.local" "$rigTmp/home" "$rigSkills/rig-member" "$rigSkills/magic-coordinator" "$rigData"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigSaid(){ ## fixed text -- how many lines of the last call's output hold it
	grep -c -F -- "$2" "$rigTmp/out" 2> /dev/null || :
}
rigHolds(){ ## file, fixed text
	[ -f "$1" ] && grep -q -F -- "$2" "$1" && printf yes || printf no
}
rigIn(){ ## item filename -- yes where it is in the target's incoming/, no otherwise
	[ -f "$rigData/inboxes/magic-coordinator/incoming/$1" ] && printf yes || printf no
}
rigTile(){ ## file -- the hash of the item's bytes, so an unchanged item is told from a rewritten one
	shasum -a 256 "$1" 2> /dev/null | LC_ALL=C cut -c 1-64
}
rigOp(){ ## args... -- stdout and stderr in out, rc in rigRc
	rigRc=0
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="/usr/bin:/bin" MMDAPP="$rigTmp/ws" ${rigEnvFile:+BASH_ENV="$rigEnvFile"} \
		MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SPAWN_AGENT="${rigAgent:-rig-member}" \
		MDAT_TEAM_DATA_COMMIT_THREAD=off MDAT_WAIT_REMIND=off \
		RIG_TMP="$rigTmp" RIG_FN="$rigFn" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$HOME" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$RIG_FN" "$@"
		' rig "$@" > "$rigTmp/out" 2>&1
	rigRc=$?
}
rigFile(){ ## title, body -- a whole inquiry document, as a caller files it
	printf -- '---\ntype: inquiry\nfrom: rig-member\n---\n\n# Inquiry: %s\n\n%s\n' "$1" "$2"
}

## 1. Control: the rig's write path stores a filing and says so.
echo "-- 1. control: a filing on a new subject is stored --"
rigFile "rig unrelated subject" "The rig can write." > "$rigTmp/other.md"
rigOp --upsert-inbox-inquiry magic-coordinator inquiry-20261116T1000Z-rig-unrelated.md --from-file "$rigTmp/other.md"
rigAssert "the filing is stored and the call succeeds" "$rigRc:$( rigIn inquiry-20261116T1000Z-rig-unrelated.md )" "0:yes"
rigAssert "and it says it wrote the item" "$( rigSaid x 'member-inbox-upsert: wrote inquiry-20261116T1000Z-rig-unrelated.md' )" 1

## 2. The open inquiry on this subject, whose own filing is the merge target.
echo "-- 2. the open inquiry the next filing is merged into --"
rigFile "rig merge notice subject" "The first filing." > "$rigTmp/first.md"
rigOp --upsert-inbox-inquiry magic-coordinator inquiry-20261116T1001Z-rig-merge-subject.md --from-file "$rigTmp/first.md"
rigTarget="$rigData/inboxes/magic-coordinator/incoming/inquiry-20261116T1001Z-rig-merge-subject.md"
rigAssert "the target inquiry is stored" "$rigRc:$( [ -f "$rigTarget" ] && printf yes || printf no )" "0:yes"
rigBefore="$( rigTile "$rigTarget" )"

## 3. The second filing on that same subject: merged, and the store refuses the write (the inbox folder cannot be written for this call).
echo "-- 3. a second filing on the same subject is merged, and the store refuses the merge --"
rigFile "rig merge notice subject" "The second filing." > "$rigTmp/second.md"
rigIncoming="$rigData/inboxes/magic-coordinator/incoming"
if [ "$( id -u )" = 0 ] ; then
	## Root writes through a folder's mode, so no store refusal can be driven this way: the section is skipped, and says so.
	echo "  SKIP  section 3: this run is root, which writes through the folder's mode, so the refused merge cannot be driven -- its rows are not asserted"
else
	## The store rewrites an item in place as well as beside it: both the folder and the item are made unwritable, so no write of the merge can land.
	chmod a-w "$rigIncoming" "$rigTarget"
	rigOp --upsert-inbox-inquiry magic-coordinator inquiry-20261116T1002Z-rig-merge-subject.md --from-file "$rigTmp/second.md"
	chmod u+w "$rigIncoming" "$rigTarget"
	rigAssert "the refused merge exits non-zero" "$rigRc" 1
	rigAssert "the refusal is the store's: the merged item keeps its frontmatter, so no contract-frontmatter fires" "$( rigSaid x 'contract-frontmatter' )" 0
	rigAssert "NO SUCCESS NOTICE: the output holds no 'instead of a second item'" "$( rigSaid x 'instead of a second item' )" 0
	rigAssert "the refusal names the filing as not stored" "$( rigSaid x 'inquiry-20261116T1002Z-rig-merge-subject.md is not stored' )" 1
	rigAssert "the target is unchanged: not one byte of it" "$( rigTile "$rigTarget" )" "$rigBefore"
	rigAssert "the target holds the first filing's text" "$( rigHolds "$rigTarget" 'The first filing.' )" yes
	rigAssert "and no '## Added' heading was written into it" "$( rigHolds "$rigTarget" '## Added ' )" no
	rigAssert "no second item of the merged filing's name is left in the inbox" "$( rigIn inquiry-20261116T1002Z-rig-merge-subject.md )" no
	rigAssert "the inbox folder's and the item's modes are given back after the refused write" "$( [ -w "$rigIncoming" ] && [ -w "$rigTarget" ] && printf writable || printf unwritable )" writable
fi

## 4. The same filing, the folder writable: the merge stores.
echo "-- 4. the merge stores: the open inquiry whole, the filing under its Added heading --"
rigOp --upsert-inbox-inquiry magic-coordinator inquiry-20261116T1002Z-rig-merge-subject.md --from-file "$rigTmp/second.md"
rigAssert "the merge is stored and the call succeeds" "$rigRc" 0
rigAssert "the success notice is said" "$( rigSaid x 'instead of a second item' )" 1
rigAssert "the target holds both filings, the second under an Added heading" "$( rigHolds "$rigTarget" 'The first filing.' ):$( rigHolds "$rigTarget" 'The second filing.' ):$( rigHolds "$rigTarget" '## Added ' )" "yes:yes:yes"
rigAssert "the target keeps its own frontmatter, one block, its type and author" "$( awk '$0 == "---" { fenceCount++ ; } END { print fenceCount + 0 ; }' "$rigTarget" ):$( rigHolds "$rigTarget" 'type: inquiry' ):$( rigHolds "$rigTarget" 'from: rig-member' )" "2:yes:yes"
rigAssert "and still no second item of the merged filing's name" "$( rigIn inquiry-20261116T1002Z-rig-merge-subject.md )" no

## 8. Queue requests: one wording, two targets.
echo "-- 8. a queue request never merges, whatever its target --"
rigRequest(){ ## target, body -- an update request, as the librarian's request writes it
	printf -- '---\ntype: inquiry\nfrom: rig-member\nupdate-kind: skill\nupdate-target: %s\nupdate-form: edit\n---\n\n# Inquiry: rig-member asks for an update of a skill file\n\n%s\n' "$1" "$2"
}
rigRequest rig-member:rig-a.routine.md "The request for rig-a." > "$rigTmp/req-a.md"
rigRequest rig-member:rig-b.routine.md "The request for rig-b." > "$rigTmp/req-b.md"
rigRequest rig-member:rig-a.routine.md "A second request for rig-a." > "$rigTmp/req-a2.md"
rigOp --upsert-inbox-inquiry magic-coordinator inquiry-20261116T1100Z-update-skill-rig-a.md --from-file "$rigTmp/req-a.md"
rigOp --upsert-inbox-inquiry magic-coordinator inquiry-20261116T1101Z-update-skill-rig-b.md --from-file "$rigTmp/req-b.md"
rigAssert "the request of another target is an item of its own" "$( rigIn inquiry-20261116T1101Z-update-skill-rig-b.md ):$( rigSaid x 'instead of a second item inquiry-20261116T1101Z' )" "yes:0"
rigOp --upsert-inbox-inquiry magic-coordinator inquiry-20261116T1102Z-update-skill-rig-a.md --from-file "$rigTmp/req-a2.md"
rigAssert "a second request of the first's target is an item of its own too" "$( rigIn inquiry-20261116T1102Z-update-skill-rig-a.md ):$( rigHolds "$rigData/inboxes/magic-coordinator/incoming/inquiry-20261116T1100Z-update-skill-rig-a.md" 'A second request for rig-a.' )" "yes:no"

## 9. The addressee's state: a vacation flag, a member with no armed skill, a standing member, and the coordinator as the sender.
echo "-- 9. an addressee the schedule starts no duty for is told to the sender; the filing stands where it was filed --"
mkdir -p "$rigSkills/keeper-stand" "$rigSkills/keeper-vac" "$rigSkills/partner-rig" "$rigTmp/ws/.local/.agents"
printf 'rig\n' > "$rigSkills/keeper-stand/keeper-stand.armed.md"
printf 'rig\n' > "$rigSkills/keeper-vac/keeper-vac.armed.md"
printf 'MDAT_SCHEDULE_VACATION_KEEPER_VAC=on\n' > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
rigInOf(){ ## target, item filename -- yes where it is in that member's own incoming/
	[ -f "$rigData/inboxes/$1/incoming/$2" ] && printf yes || printf no
}
rigCoFile(){ ## title -- a whole inquiry from the coordinator
	printf -- '---\ntype: inquiry\nfrom: magic-coordinator\n---\n\n# Inquiry: %s\n\nThe coordinator writes.\n' "$1"
}
rigFile "rig vacation addressee" "A finding for a member on vacation." > "$rigTmp/vac.md"
rigOp --upsert-inbox-inquiry keeper-vac inquiry-20261116T1200Z-rig-vacation.md --from-file "$rigTmp/vac.md"
rigAssert "VACATION: the call succeeds and the item is filed in the vacation member's own inbox" "$rigRc:$( rigInOf keeper-vac inquiry-20261116T1200Z-rig-vacation.md )" "0:yes"
rigAssert "the item is stored whole, its text and its sender" "$( rigHolds "$rigData/inboxes/keeper-vac/incoming/inquiry-20261116T1200Z-rig-vacation.md" 'A finding for a member on vacation.' ):$( rigHolds "$rigData/inboxes/keeper-vac/incoming/inquiry-20261116T1200Z-rig-vacation.md" 'from: rig-member' )" "yes:yes"
rigAssert "the line says the member is disabled in this workspace and its domain is not worked here" "$( rigSaid x 'keeper-vac is disabled in this workspace (flagged on vacation), so its domain is not worked here' )" 1
rigAssert "it says nobody here will work the item, and to queue no more work for the member and ask no access to do its work" "$( rigSaid x 'nobody here will work it. Do not queue further work for keeper-vac and do not ask for access to do its work yourself.' )" 1
rigAssert "it names magic-coordinator, once, and the way a problem the team lives with is recorded" "$( rigSaid x 'tell magic-coordinator once, naming inquiry-20261116T1200Z-rig-vacation.md' ):$( rigSaid x 'record it once as a warning-* board item through magic-coordinator' )" "1:1"
rigAssert "with no tooling-requests address in the settings, the line says nothing of email" "$( rigSaid x 'DistroAgentsMail' )" 0
printf 'MDAT_SCHEDULE_VACATION_KEEPER_VAC=on\nMDAT_TOOLING_REQUESTS_EMAIL=rig@example.invalid\n' > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
rigFile "tooling address line for a member on leave" "A second finding for a member on vacation." > "$rigTmp/vac2.md"
rigOp --upsert-inbox-inquiry keeper-vac inquiry-20261116T1201Z-rig-vacation-mail.md --from-file "$rigTmp/vac2.md"
rigAssert "with the address set, the line says to send a tooling request there by email, once, with the evidence" "$( rigSaid x 'send by email to rig@example.invalid (DistroAgentsMail --email-send), once, with the evidence' )" 1
rigAssert "the item is filed as before" "$( rigInOf keeper-vac inquiry-20261116T1201Z-rig-vacation-mail.md )" yes
rigFile "rig partner addressee" "A finding for a member that is not standing." > "$rigTmp/par.md"
rigOp --upsert-inbox-inquiry partner-rig inquiry-20261116T1202Z-rig-partner.md --from-file "$rigTmp/par.md"
rigAssert "NOT STANDING: the call succeeds and the item is filed in that member's own inbox" "$rigRc:$( rigInOf partner-rig inquiry-20261116T1202Z-rig-partner.md ):$( rigHolds "$rigData/inboxes/partner-rig/incoming/inquiry-20261116T1202Z-rig-partner.md" 'A finding for a member that is not standing.' )" "0:yes:yes"
rigAssert "the line says the member runs no standing duty and the item stands unread until it is started" "$( rigSaid x 'partner-rig runs no standing duty here (a partner or client is tasked or invited when needed), so inquiry-20261116T1202Z-rig-partner.md stands unread until that member is started.' )" 1
rigAssert "it sends work that needs an answer now to magic-coordinator, with the inquiry's name" "$( rigSaid x 'Work that needs an answer now goes to magic-coordinator, naming inquiry-20261116T1202Z-rig-partner.md' )" 1
rigFile "rig standing addressee" "A finding for a standing member." > "$rigTmp/stand.md"
rigOp --upsert-inbox-inquiry keeper-stand inquiry-20261116T1203Z-rig-standing.md --from-file "$rigTmp/stand.md"
rigAssert "STANDING: the call succeeds and the item is filed in that member's own inbox" "$rigRc:$( rigInOf keeper-stand inquiry-20261116T1203Z-rig-standing.md ):$( rigHolds "$rigData/inboxes/keeper-stand/incoming/inquiry-20261116T1203Z-rig-standing.md" 'A finding for a standing member.' )" "0:yes:yes"
rigAssert "a standing member with no flag gets no such line: nothing about a duty, a vacation or a start" "$( rigSaid x 'runs no standing duty' ):$( rigSaid x 'is disabled in this workspace' ):$( rigSaid x 'is not started' )" "0:0:0"
## A member's directory is found when the write is gated, and not found when the notice looks again: the lookup is stood in for by one that fails for the caller of the notice only.
mkdir -p "$rigSkills/keeper-lookup"
printf 'rig\n' > "$rigSkills/keeper-lookup/keeper-lookup.armed.md"
## The gate of the file this stand-in replaces: defined, so the guarded load leaves the stand-in as it is.
printf '%s\n' 'AgentsToolsTeamRegistry(){ : ; }' 'AgentsToolsTeamRegistryDirectory(){ case "${BASH_SOURCE[1]:-}" in *AgentsTools.OpUpsertInboxInquiry.exec.include) return 1 ;; esac ; [ -d "$MDAT_SKILLSET_ROOT/$1" ] || return 1 ; printf "%s\n" "$MDAT_SKILLSET_ROOT/$1" ; }' > "$rigTmp/lookup-stub.sh"
rigFile "rig addressee whose directory is not found" "A finding for a member whose directory the lookup does not return." > "$rigTmp/lookup.md"
rigEnvFile="$rigTmp/lookup-stub.sh"
rigOp --upsert-inbox-inquiry keeper-lookup inquiry-20261116T1206Z-rig-lookup.md --from-file "$rigTmp/lookup.md"
rigEnvFile=""
rigAssert "LOOKUP FAILED: the call succeeds and the item is filed in that member's own inbox" "$rigRc:$( rigInOf keeper-lookup inquiry-20261116T1206Z-rig-lookup.md )" "0:yes"
rigAssert "the line says the lookup failed, and that it is not known whether the schedule starts the member" "$( rigSaid x 'the directory of keeper-lookup could not be found, so it is not known whether the schedule starts it' )" 1
rigAssert "it states no fact about the member: no standing duty, no vacation, no start" "$( rigSaid x 'runs no standing duty' ):$( rigSaid x 'is disabled in this workspace' ):$( rigSaid x 'is not started' )" "0:0:0"
rigAgent=magic-coordinator
rigCoFile "rig coordinator to a partner" > "$rigTmp/co-par.md"
rigOp --upsert-inbox-inquiry partner-rig inquiry-20261116T1204Z-rig-co-partner.md --from-file "$rigTmp/co-par.md"
rigAssert "COORDINATOR: the item is filed in the partner's own inbox, as before" "$rigRc:$( rigInOf partner-rig inquiry-20261116T1204Z-rig-co-partner.md )" "0:yes"
rigAssert "the line says the member is not started, and names the team Agent tool through spawn-one-dispatch" "$( rigSaid x 'partner-rig runs no standing duty here, so it is not started by the schedule and inquiry-20261116T1204Z-rig-co-partner.md stands unread. Start it for this inquiry with the team Agent tool (spawn-one-dispatch).' )" 1
rigAssert "and it holds none of the line a member that is not the coordinator is given" "$( rigSaid x 'goes to magic-coordinator' )" 0
rigCoFile "rig coordinator to a vacation member" > "$rigTmp/co-vac.md"
rigOp --upsert-inbox-inquiry keeper-vac inquiry-20261116T1205Z-rig-co-vacation.md --from-file "$rigTmp/co-vac.md"
rigAssert "the coordinator's item to a vacation member is filed, and the line says the member is disabled and not started" "$rigRc:$( rigInOf keeper-vac inquiry-20261116T1205Z-rig-co-vacation.md ):$( rigSaid x 'keeper-vac is disabled in this workspace (flagged on vacation) and is not started' )" "0:yes:1"
rigAgent=""

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ INQUIRY MERGE NOTICE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'INQUIRY_MERGE_NOTICE: OK (%d assertions, offline, temp store only)\n' "$rigPassCount"
