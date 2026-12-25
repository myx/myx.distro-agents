#!/usr/bin/env bash
## Behavioural check on a whole-item filing that lands on an open inquiry (`--upsert-inbox-inquiry`):
## `--reply` appends its own text under a dated heading and the earlier body survives, and any write that
## replaces an earlier body names it in its own result line instead of reporting a plain write.
## Held, against a temp store only:
##   1. Control: a whole inquiry is filed new, and the call says it wrote it and nothing of a replaced body -- so the rig writes.
##   2. THE APPEND: a `--reply` filing naming that same item keeps the earlier `## What is asked` section, adds a `## Added <date>`
##      heading holding the reply's own text, and writes neither the reply's front matter nor its title line a second time.
##   3. Its front matter matches its text: one block, the inquiry's own type, sender and owner, and `reply-requested: yes`.
##   4. THE REPLACE: a filing with no `--reply` rewrites the body whole, and its own result line names the section it dropped.
##   5. The replaced item still parses as one item: one front matter block and one title line, so the notice is the line's.
##   6. A reply file carrying only the block, on an inquiry of five sections: every earlier section survives once,
##      exactly one `## Added` heading is added, and the block alone is taken with no item front matter.
## Every call goes through one `env -i` whose child refuses to run outside this rig's mktemp tree; no Slack, no mail.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigFn="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsItems.fn.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -x "$rigFn" ] || rigRefuse "dispatcher not found: $rigFn"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsInquiryReplyAppendCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
rigData="$rigTmp/data"
rigSkills="$rigTmp/skills"
mkdir -p "$rigTmp/ws/.local" "$rigTmp/home" "$rigData" "$rigSkills/rig-member" "$rigSkills/magic-coordinator"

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
rigCount(){ ## file, fixed text -- how many lines of it hold it
	[ -f "$1" ] || { printf 0 ; return 0 ; }
	grep -c -F -- "$2" "$1" 2> /dev/null || :
}
rigFences(){ ## file -- how many front matter fences it holds
	awk '$0 == "---" { fenceCount++ ; } END { print fenceCount + 0 ; }' "$1" 2> /dev/null
}
rigOp(){ ## args... -- stdout and stderr in out, rc in rigRc
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="/usr/bin:/bin" MMDAPP="$rigTmp/ws" \
		MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SPAWN_AGENT=rig-member \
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
	printf -- '---\ntype: inquiry\nfrom: rig-member\ndate: 2026-11-16 10:00 +0100\nowner: magic-coordinator\ndocument-contract: inbox-item.inquiry\n---\n\n# Inquiry: %s\n\n%s\n' "$1" "$2"
}

rigItem="inquiry-20261116T1000Z-rig-reply-append.md"
rigTarget="$rigData/inboxes/magic-coordinator/incoming/$rigItem"

## 1. Control: the rig's write path stores a whole inquiry and says so, with nothing said of a replaced body.
echo "-- 1. control: a whole inquiry is filed new --"
rigFile "rig reply append subject" "## What is asked

The first filing asks this, and this section must survive a reply." > "$rigTmp/first.md"
rigOp --upsert-inbox-inquiry magic-coordinator "$rigItem" --from-file "$rigTmp/first.md"
rigAssert "the inquiry is stored, one front matter block, and the call succeeds" "$rigRc:$( [ -f "$rigTarget" ] && printf yes || printf no ):$( rigFences "$rigTarget" )" "0:yes:2"
rigAssert "it says it wrote the item" "$( rigSaid x "member-inbox-upsert: wrote $rigItem" )" 1
rigAssert "and says nothing of a replaced body, there being none" "$( rigSaid x 'replacing the earlier body' )" 0

## 2. The reply: the same item, corrected with --reply.
echo "-- 2. the reply appends under a dated heading, the earlier body kept --"
rigFile "rig reply append subject" "## Correction

The reply adds this section, and the earlier one stays." > "$rigTmp/reply.md"
rigOp --upsert-inbox-inquiry magic-coordinator "$rigItem" --reply --from-file "$rigTmp/reply.md"
rigAssert "the reply is stored and the call succeeds" "$rigRc" 0
rigAssert "THE EARLIER SECTION SURVIVES: ## What is asked is still there, once" "$( rigCount "$rigTarget" '## What is asked' )" 1
rigAssert "the reply's own text lands under a '## Added ' heading" "$( rigCount "$rigTarget" '## Added ' ):$( rigCount "$rigTarget" 'The reply adds this section' )" "1:1"
rigAssert "the earlier text is untouched, not merely present" "$( rigHolds "$rigTarget" 'The first filing asks this, and this section must survive a reply.' )" yes
rigAssert "the reply is not reported as a replaced body" "$( rigSaid x 'replacing the earlier body' )" 0

## 3. The item still reads as one inquiry: its front matter matches its text.
echo "-- 3. the surviving item's front matter matches its text --"
rigAssert "one front matter block, and the reply's own block is not written inside the body" "$( rigFences "$rigTarget" )" 2
rigAssert "the front matter names the inquiry's own type, sender and owner" "$( rigHolds "$rigTarget" 'type: inquiry' ):$( rigHolds "$rigTarget" 'from: rig-member' ):$( rigHolds "$rigTarget" 'owner: magic-coordinator' )" "yes:yes:yes"
rigAssert "the reply's asking for its outcome is recorded on the item" "$( rigHolds "$rigTarget" 'reply-requested: yes' )" yes
rigAssert "and the item's title line stands once, over the body it heads" "$( rigCount "$rigTarget" '# Inquiry: rig reply append subject' )" 1

## 4. The replace: a filing that rewrites the body names what it dropped.
echo "-- 4. a write that replaces an earlier body names it in its own result line --"
rigFile "rig reply append subject" "## Corrected answer

The whole body is rewritten, and the earlier sections are gone." > "$rigTmp/rewrite.md"
rigOp --upsert-inbox-inquiry magic-coordinator "$rigItem" --from-file "$rigTmp/rewrite.md"
rigAssert "the rewrite is stored and the call succeeds" "$rigRc" 0
rigAssert "the earlier sections are gone from the item" "$( rigCount "$rigTarget" '## What is asked' ):$( rigCount "$rigTarget" '## Added ' )" "0:0"
rigAssert "the new body is there" "$( rigHolds "$rigTarget" 'The whole body is rewritten' )" yes
rigAssert "ITS OWN RESULT LINE NAMES WHAT IT DROPPED: the sections the earlier body held" "$( rigSaid x 'replacing the earlier body' ):$( rigSaid x '## What is asked' ):$( rigSaid x '## Added ' )" "1:1:1"
rigAssert "and the write is still reported, so the notice is no replacement for it" "$( rigSaid x "member-inbox-upsert: wrote $rigItem" )" 1

## 5. The replaced item still parses as one item: the notice is the line's, not the item's damage.
echo "-- 5. the replaced item still reads as one item --"
rigAssert "one front matter block after the replace" "$( rigFences "$rigTarget" )" 2
rigAssert "and its title line stands once" "$( rigCount "$rigTarget" '# Inquiry: rig reply append subject' )" 1

## 6. A reply file of the block alone, onto an inquiry of many sections.
echo "-- 6. a block-only reply keeps every section of an item of many sections --"
rigManyItem="inquiry-20261116T1100Z-many-section-survival.md"
rigManyTarget="$rigData/inboxes/magic-coordinator/incoming/$rigManyItem"
rigManyHeads='What is asked
Why it matters
Wanted
Not established
Boundary'
rigManyBody="" rigManyWant=""
while IFS= read -r rigManyHead ; do
	printf -v rigManyBody '%s## %s\n\nText of %s.\n\n' "$rigManyBody" "$rigManyHead" "$rigManyHead"
	printf -v rigManyWant '%s## %s\n' "$rigManyWant" "$rigManyHead"
done <<< "$rigManyHeads"
rigManyWant="${rigManyWant%$'\n'}"
rigFile "many section survival subject" "$rigManyBody" > "$rigTmp/many.md"
rigOp --upsert-inbox-inquiry magic-coordinator "$rigManyItem" --from-file "$rigTmp/many.md"
rigAssert "the inquiry of the whole list is filed and the call succeeds" "$rigRc:$( [ -f "$rigManyTarget" ] && printf yes || printf no )" "0:yes"
printf '## Correction\n\nThe reply block carries no front matter and no title.\n' > "$rigTmp/many-reply.md"
rigOp --upsert-inbox-inquiry magic-coordinator "$rigManyItem" --reply --from-file "$rigTmp/many-reply.md"
rigAssert "a reply file carrying only the block is taken, and the call succeeds" "$rigRc" 0
rigAssert "EVERY SECTION OF THE LIST SURVIVES: the headings before the block are the filed list, in order" "$( awk '/^## Added / { exit ; } /^## / { print ; }' "$rigManyTarget" )" "$rigManyWant"
rigAssert "EXACTLY ONE dated block is added" "$( rigCount "$rigManyTarget" '## Added ' )" 1
rigAssert "the reply's text is in it and the earliest text is untouched" "$( rigHolds "$rigManyTarget" 'The reply block carries no front matter and no title.' ):$( rigHolds "$rigManyTarget" 'Text of What is asked.' )" "yes:yes"
rigAssert "the block is no second front matter block, and the title stands once" "$( rigFences "$rigManyTarget" ):$( rigCount "$rigManyTarget" '# Inquiry: many section survival subject' )" "2:1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ INQUIRY REPLY APPEND CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'INQUIRY_REPLY_APPEND: OK (%d assertions, offline, temp store only)\n' "$rigPassCount"
