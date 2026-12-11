#!/usr/bin/env bash
## Behavioural check on the mechanical steps the tooling does itself, against temp stores only: a created item's name (kept as given, a name off the Rule's shape still created with the Rule's warning, board and inbox alike) and its creation headers (type/from/date on a board create, type/from/date/owner on a new inbox item, never over a given value, never on an update); --mark-inbox-processed (own inbox only, marked in place); the state-note write refreshing a held lock; and the sweep's per-message author:/addressees: lines.
## Every call goes through one `env -i` whose child refuses to run outside this rig's mktemp tree; no Slack, no mail.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigFn="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigLib="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
for rigItemsAwk in "$rigLib"/*/AgentsSessionContextCommsItems.awk ; do break ; done

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -x "$rigFn" ] || rigRefuse "dispatcher not found: $rigFn"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsItemCreateShapeCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigData="$rigTmp/data"
rigSkills="$rigTmp/skills"
mkdir -p "$rigTmp/ws/.local" "$rigTmp/home" "$rigSkills/rig-member" "$rigSkills/rig-other" "$rigSkills/magic-coordinator" "$rigSkills/keeper-rig"
printf 'rig\n' > "$rigSkills/keeper-rig/keeper-rig.basic.md"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## The value of one frontmatter field, bounded to the first --- block.
rigField(){ ## file, field
	LC_ALL=C awk -v wantField="$2" '$0 == "---" { dashCount++ ; if (dashCount >= 2) exit ; next ; } dashCount == 1 && index($0, wantField ": ") == 1 { print substr($0, length(wantField) + 3) ; exit ; }' "$1"
}
rigFieldCount(){ ## file, field
	awk -v wantField="$2" '$0 == "---" { dashCount++ ; if (dashCount >= 2) exit ; next ; } dashCount == 1 && index($0, wantField ": ") == 1 { hitCount++ ; } END { print hitCount + 0 ; }' "$1"
}
## One team op, guarded, against the rig's own stores; rc into <result>.rc; RIG_AGENT, when set, becomes MDAT_SPAWN_AGENT, the spawned session's own member.
rigOp(){ ## result file, op and arguments...
	local opOut="$1" ; shift
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="${RIG_PATH:-/usr/bin:/bin}" MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" ${RIG_AGENT:+MDAT_SPAWN_AGENT="$RIG_AGENT"} \
		RIG_TMP="$rigTmp" RIG_FN="$rigFn" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$HOME" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$RIG_FN" "$@"
		' rig "$@" > "$opOut" 2>&1
	printf '%s' "$?" > "$opOut.rc"
}

echo "-- board create: names --"
rigB1=approval-20261006T0930Z-rig-matter.md
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigOwnerWs="$rigTmp/ws" rigOwnerData="$rigData" rigOwnerHome="$rigTmp/home" rigOwnerSkills="$rigSkills"
printf 'body one\n' | rigOp "$rigTmp/b1" --create-running --team-member rig-member "$rigB1" --upsert-from-stdin --header:upsert:blocks:task-20261006T0900Z-rig-gated
rigAssert "a well-formed name is created as given, rc 0"    "$( cat "$rigTmp/b1.rc" ):$( [ -f "$rigData/board/running/$rigB1" ] && echo yes || echo no ):$( grep -q -F -- 'naming Rule' "$rigTmp/b1" && printf yes || printf no )" "0:yes:no"
rigAssert "type from the prefix"                            "$( rigField "$rigData/board/running/$rigB1" type )" approval
rigAssert "from the creating member"                        "$( rigField "$rigData/board/running/$rigB1" from )" rig-member
rigAssert "date in the team date-time form"                 "$( rigField "$rigData/board/running/$rigB1" date | LC_ALL=C grep -cE '^[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2} [+-][0-9]{4}$' )" 1
rigAssert "started-at is still stamped"                     "$( rigFieldCount "$rigData/board/running/$rigB1" started-at )" 1
rigAssert "the body is kept below the new frontmatter"      "$( grep -q -F -- 'body one' "$rigData/board/running/$rigB1" && printf yes || printf no )" yes

printf -- '---\ntype: task\nfrom: someone-else\n---\nbody two\n' | rigOp "$rigTmp/b2" --create-running --team-member rig-member task-20261006T0930Z-full.md --upsert-from-stdin --header:upsert:date:2001-01-01\ 00:00\ +0000
rigAssert "created"                                         "$( cat "$rigTmp/b2.rc" ):$( [ -f "$rigData/board/running/task-20261006T0930Z-full.md" ] && echo created )" "0:created"
rigAssert "a given type is never overwritten"               "$( rigField "$rigData/board/running/task-20261006T0930Z-full.md" type )" task
rigAssert "a given from is never overwritten"               "$( rigField "$rigData/board/running/task-20261006T0930Z-full.md" from )" someone-else
rigAssert "a --header: date wins over the default"          "$( rigField "$rigData/board/running/task-20261006T0930Z-full.md" date )" "2001-01-01 00:00 +0000"
rigAssert "each field once"                                 "$( rigFieldCount "$rigData/board/running/task-20261006T0930Z-full.md" type )$( rigFieldCount "$rigData/board/running/task-20261006T0930Z-full.md" from )$( rigFieldCount "$rigData/board/running/task-20261006T0930Z-full.md" date )" 111

printf -- '---\n---\nbody three\n' | rigOp "$rigTmp/b3" --intern-op-board-upsert-move-edit pending task-2026-09-29-legacy.md --create --acting-member:rig-member --upsert-from-stdin --context rig
rigAssert "another shape is still created, rc 0"            "$( cat "$rigTmp/b3.rc" ):$( [ -f "$rigData/board/pending/task-2026-09-29-legacy.md" ] && echo created )" "0:created"
rigAssert "with the warning quoting the naming Rule"        "$( grep -q -F -- 'WARNING: --create: task-2026-09-29-legacy.md does not follow the naming Rule' "$rigTmp/b3" && printf yes || printf no )" yes
rigAssert "from and owner are the acting member"            "$( rigField "$rigData/board/pending/task-2026-09-29-legacy.md" from ):$( rigField "$rigData/board/pending/task-2026-09-29-legacy.md" owner )" "rig-member:rig-member"
## A person at a console with no spawned session is user-<account> (the account is the one `id -un` names): the create is made as that person.
printf -- '---\n---\nbody person\n' | rigOp "$rigTmp/b3p" --intern-op-board-upsert-move-edit pending task-20261006T0930Z-person.md --create --upsert-from-stdin --context rig
rigPersonItem="$rigData/board/pending/task-20261006T0930Z-person.md"
rigAssert "with no acting member and an account, the create is made as user-<account>" "$( cat "$rigTmp/b3p.rc" ):$( rigField "$rigPersonItem" from ):$( rigField "$rigPersonItem" owner )" "0:user-$( id -un ):user-$( id -un )"
## With not even an account (the rig's `id` fails and no USER, LOGNAME or SUDO_USER is set) there is no acting member, and the create is refused.
mkdir -p "$rigTmp/noid" ; printf '#!/bin/sh\nexit 1\n' > "$rigTmp/noid/id" ; chmod +x "$rigTmp/noid/id"
printf -- '---\n---\nbody none\n' | RIG_PATH="$rigTmp/noid:/usr/bin:/bin" rigOp "$rigTmp/b3n" --intern-op-board-upsert-move-edit pending task-20261006T0930Z-noactor.md --create --upsert-from-stdin --context rig
rigAssert "with no acting member and no account, a create is refused, nothing written" "$( cat "$rigTmp/b3n.rc" ):$( [ -f "$rigData/board/pending/task-20261006T0930Z-noactor.md" ] && echo written || echo absent ):$( grep -q -F -- 'the key owner is required and absent' "$rigTmp/b3n" && printf yes || printf no )" "1:absent:yes"

printf -- '---\nopen\n' | rigOp "$rigTmp/b4" --intern-op-board-upsert-move-edit pending task-20261006T0930Z-open.md --create --upsert-from-stdin --context rig
rigAssert "an unclosed frontmatter is written as before"    "$( cat "$rigTmp/b4.rc" ):$( LC_ALL=C tr '\n' '|' < "$rigData/board/pending/task-20261006T0930Z-open.md" 2> /dev/null )" "0:---|open|"

rigB5=task-20261006T0930Z-rig-groomed.md
printf 'grooming body\n' | rigOp "$rigTmp/b5" --grooming-create-backlog --team-member rig-member "$rigB5" --owner-header-value rig-other --upsert-from-stdin
rigAssert "a grooming create gets the headers too"                 "$( cat "$rigTmp/b5.rc" ):$( rigField "$rigData/board/backlog/$rigB5" type ):$( rigField "$rigData/board/backlog/$rigB5" from ):$( rigField "$rigData/board/backlog/$rigB5" owner )" "0:task:rig-member:rig-other"

## An inquiry goes to one exact place, the coordinator or a domain owner addressed directly; the rig's domain owner is keeper-rig, so the write and the mark below are aimed at it.
rigInquiryTo=keeper-rig
echo "-- inbox: names and headers --"
rigI1=inquiry-20261006T0930Z-rig-question.md
printf 'Please look.\n' | RIG_AGENT=rig-other rigOp "$rigTmp/i1" --upsert-inbox-inquiry "$rigInquiryTo" "$rigI1"
rigI1Path="$rigData/inboxes/$rigInquiryTo/incoming/$rigI1"
rigAssert "a new inquiry is written as named, rc 0"         "$( cat "$rigTmp/i1.rc" ):$( [ -f "$rigI1Path" ] && echo written ):$( grep -q -F -- 'naming Rule' "$rigTmp/i1" && printf yes || printf no )" "0:written:no"
rigAssert "type, from (the spawned member), owner"          "$( rigField "$rigI1Path" type ):$( rigField "$rigI1Path" from ):$( rigField "$rigI1Path" owner )" "inquiry:rig-other:$rigInquiryTo"
rigAssert "and a date"                                      "$( rigFieldCount "$rigI1Path" date )" 1
rigAssert "the content follows"                             "$( grep -q -F -- 'Please look.' "$rigI1Path" && printf yes || printf no )" yes

echo "-- inbox: an inquiry is from its caller, and never over another member's item --"
rigQ="$rigData/inboxes/$rigInquiryTo/incoming/inquiry-20261006T0932Z-rig-asked.md"
printf 'Spoofed.\n' | RIG_AGENT=rig-other rigOp "$rigTmp/q1" --upsert-inbox-inquiry "$rigInquiryTo" "${rigQ##*/}" --from-member magic-coordinator
rigAssert "a --from-member naming another member is refused, nothing written" "$( cat "$rigTmp/q1.rc" ):$( [ -f "$rigQ" ] && echo written || echo absent ):$( grep -q -F -- 'this session acts as rig-other' "$rigTmp/q1" && printf yes || printf no )" "1:absent:yes"
printf 'Asked.\n' | RIG_AGENT=rig-other rigOp "$rigTmp/q2" --upsert-inbox-inquiry "$rigInquiryTo" "${rigQ##*/}" --from-member rig-other
rigAssert "naming itself writes the new item, from it"     "$( cat "$rigTmp/q2.rc" ):$( rigField "$rigQ" from )" "0:rig-other"
printf -- '---\nfrom: magic-coordinator\n---\nOverwritten.\n' | RIG_AGENT=magic-coordinator rigOp "$rigTmp/q3" --upsert-inbox-inquiry "$rigInquiryTo" "${rigQ##*/}"
rigAssert "another member cannot overwrite it"             "$( cat "$rigTmp/q3.rc" ):$( grep -q -F -- 'Asked.' "$rigQ" && printf yes || printf no ):$( grep -q -F -- 'written by rig-other, so magic-coordinator cannot overwrite it' "$rigTmp/q3" && printf yes || printf no )" "1:yes:yes"
printf -- '---\ndocument-contract: inbox-item.inquiry\ntype: inquiry\nfrom: rig-other\ndate: 2026-10-06 09:32 +0000\nowner: %s\n---\nAsked again.\n' "$rigInquiryTo" | RIG_AGENT=rig-other rigOp "$rigTmp/q4" --upsert-inbox-inquiry "$rigInquiryTo" "${rigQ##*/}"
rigAssert "its author updates it"                           "$( cat "$rigTmp/q4.rc" ):$( grep -q -F -- 'Asked again.' "$rigQ" && printf yes || printf no )" "0:yes"

printf -- '---\nowner: magic-coordinator\n---\nnote text\n' | RIG_AGENT=rig-member rigOp "$rigTmp/i2" --upsert-inbox-note --team-member rig-member note-20261006T0930Z-given.md --from-member magic-coordinator
rigI2Path="$rigData/inboxes/rig-member/incoming/note-20261006T0930Z-given.md"
rigAssert "--from-member wins over the session's member"   "$( cat "$rigTmp/i2.rc" ):$( rigField "$rigI2Path" from )" "0:magic-coordinator"
rigAssert "a given owner is never overwritten"              "$( rigField "$rigI2Path" owner ):$( rigFieldCount "$rigI2Path" owner )" "magic-coordinator:1"

printf -- '---\ndocument-contract: inbox-item.note\ntype: note\nfrom: magic-coordinator\ndate: 2026-10-06 09:30 +0000\nowner: magic-coordinator\n---\nrewritten\n' | RIG_AGENT=rig-member rigOp "$rigTmp/i3" --upsert-inbox-note --team-member rig-member note-20261006T0930Z-given.md
rigAssert "an update is not stamped: it is the content given, each key once" "$( cat "$rigTmp/i3.rc" ):$( grep -q -F -- rewritten "$rigI2Path" && printf yes || printf no ):$( rigFieldCount "$rigI2Path" from ):$( rigFieldCount "$rigI2Path" date ):$( rigFieldCount "$rigI2Path" owner )" "0:yes:1:1:1"
printf -- '---\ntype: note\n---\ndropped\n' | RIG_AGENT=rig-member rigOp "$rigTmp/i3d" --upsert-inbox-note --team-member rig-member note-20261006T0930Z-given.md
rigAssert "an update that drops the item's required keys is refused, the item as it was" "$( cat "$rigTmp/i3d.rc" ):$( grep -q -F -- rewritten "$rigI2Path" && printf yes || printf no ):$( grep -q -F -- 'the key owner is required and absent' "$rigTmp/i3d" && printf yes || printf no )" "1:yes:yes"

printf 'legacy\n' | rigOp "$rigTmp/i4" --upsert-inbox-note --team-member rig-member 2026-07-22-note-legacy.md
rigAssert "an old-shape name is still written, warned"     "$( cat "$rigTmp/i4.rc" ):$( [ -f "$rigData/inboxes/rig-member/incoming/2026-07-22-note-legacy.md" ] && echo written ):$( grep -q -F -- 'does not follow the naming Rule' "$rigTmp/i4" && printf yes || printf no )" "0:written:yes"

printf 'misfiled\n' | rigOp "$rigTmp/i5" --intern-op-member-inbox-upsert rig-member warning-20261006T0930Z-rig-misfiled.md --context rig
rigAssert "a board type in an inbox, by the primitive, is written, warned"    "$( cat "$rigTmp/i5.rc" ):$( grep -q -F -- 'is not an inbox type' "$rigTmp/i5" && printf yes || printf no )" "0:yes"

echo "-- inbox: a note, a reflection and a trash are the inbox owner's own --"
printf 'not mine to write\n' | RIG_AGENT=rig-other rigOp "$rigTmp/a1" --upsert-inbox-note --team-member rig-member note-20261006T0931Z-other.md
rigAssert "another member's session writes no note here"   "$( cat "$rigTmp/a1.rc" ):$( [ -f "$rigData/inboxes/rig-member/incoming/note-20261006T0931Z-other.md" ] && echo written || echo absent ):$( grep -q -F -- 'this session acts as rig-other' "$rigTmp/a1" && printf yes || printf no )" "1:absent:yes"
printf 'a lesson\n' | RIG_AGENT=rig-other rigOp "$rigTmp/a2" --upsert-inbox-reflection --team-member rig-member reflection-20261006T0931Z-other.md
rigAssert "nor a reflection"                                "$( cat "$rigTmp/a2.rc" ):$( [ -f "$rigData/inboxes/rig-member/incoming/reflection-20261006T0931Z-other.md" ] && echo written || echo absent )" "1:absent"
printf 'a lesson\n' | RIG_AGENT=rig-member rigOp "$rigTmp/a3" --upsert-inbox-reflection --team-member rig-member reflection-20261006T0931Z-own.md
rigAssert "its own session writes its own reflection"      "$( cat "$rigTmp/a3.rc" ):$( [ -f "$rigData/inboxes/rig-member/incoming/reflection-20261006T0931Z-own.md" ] && echo written || echo absent )" "0:written"
RIG_AGENT=rig-other rigOp "$rigTmp/a4" --trash-inbox-item --team-member rig-member warning-20261006T0930Z-rig-misfiled.md
rigAssert "another member's session trashes nothing here"  "$( cat "$rigTmp/a4.rc" ):$( [ -f "$rigData/inboxes/rig-member/incoming/warning-20261006T0930Z-rig-misfiled.md" ] && echo kept || echo gone )" "1:kept"
RIG_AGENT=rig-member rigOp "$rigTmp/a5" --trash-inbox-item --team-member rig-member warning-20261006T0930Z-rig-misfiled.md
rigAssert "its own session trashes its own item"           "$( cat "$rigTmp/a5.rc" ):$( [ -f "$rigData/inboxes/rig-member/incoming/warning-20261006T0930Z-rig-misfiled.md" ] && echo kept || echo gone )" "0:gone"

echo "-- --mark-inbox-processed --"
rigOp "$rigTmp/p1" --mark-inbox-processed --team-member "$rigInquiryTo" "$rigI1" --reason "rig reason"
rigAssert "the member's own item is marked and moves to processed/" "$( cat "$rigTmp/p1.rc" ):$( [ -f "$rigI1Path" ] && echo still || echo gone ):$( [ -f "$rigData/inboxes/$rigInquiryTo/processed/$rigI1" ] && echo moved || echo absent )" "0:gone:moved"
rigAssert "with processed-at stamped"                       "$( rigFieldCount "$rigData/inboxes/$rigInquiryTo/processed/$rigI1" processed-at )" 1
RIG_AGENT=rig-other rigOp "$rigTmp/p2" --mark-inbox-processed --team-member rig-member note-20261006T0930Z-given.md
rigAssert "another member's session is refused"             "$( cat "$rigTmp/p2.rc" ):$( [ -f "$rigI2Path" ] && echo kept ):$( rigFieldCount "$rigI2Path" processed-at )" "1:kept:0"
RIG_AGENT=rig-member rigOp "$rigTmp/p3" --mark-inbox-processed --team-member rig-member note-20261006T0930Z-given.md
rigAssert "its own session is not"                          "$( cat "$rigTmp/p3.rc" ):$( rigFieldCount "$rigData/inboxes/rig-member/processed/${rigI2Path##*/}" processed-at )" "0:1"
rigOp "$rigTmp/p4" --librarian-inbox-to-processed --team-member rig-member 2026-07-22-note-legacy.md
rigAssert "the librarian op still works"                    "$( cat "$rigTmp/p4.rc" ):$( rigFieldCount "$rigData/inboxes/rig-member/processed/2026-07-22-note-legacy.md" processed-at )" "0:1"

echo "-- a state-note operation is any caller's, and a session naming another member is refused --"
RIG_AGENT=rig-other rigOp "$rigTmp/m1" --state-note-read --team-member magic-coordinator
rigAssert "another member's session is refused"            "$( cat "$rigTmp/m1.rc" ):$( grep -q -F -- "this session acts as rig-other, so it cannot act as magic-coordinator" "$rigTmp/m1" && printf yes || printf no )" "1:yes"
RIG_AGENT=magic-coordinator rigOp "$rigTmp/m2" --state-note-read --team-member magic-coordinator
rigAssert "the coordinator's own session is not"           "$( grep -q -F -- "is magic-coordinator's only" "$rigTmp/m2" && printf yes || printf no )" no
rigOp "$rigTmp/m3" --state-note-read --team-member magic-coordinator
rigAssert "nor the console, naming the coordinator"         "$( grep -q -F -- "is magic-coordinator's only" "$rigTmp/m3" && printf yes || printf no )" no
rigOp "$rigTmp/m4" --state-note-read --team-member rig-member
rigAssert "nor the console, naming any member: the note read is the coordinator's own" "$( cat "$rigTmp/m4.rc" ):$( grep -c -e "no other owner" -e "is magic-coordinator's only" "$rigTmp/m4" || : )" "0:0"
RIG_AGENT=rig-other rigOp "$rigTmp/m5" --send-contact-digest --team-member rig-member --resolved rig digest
rigAssert "--send-contact-digest is refused to another member's session too: it cannot send as the member it names" "$( cat "$rigTmp/m5.rc" ):$( grep -q -F -- "this session acts as rig-other, so it cannot act as rig-member" "$rigTmp/m5" && printf yes || printf no )" "1:yes"

echo "-- state note: a write refreshes a held lock --"
rigLock="$rigData/inboxes/magic-coordinator/incoming/note-20260809T155000Z-heartbeat-state-and-lock.md"
mkdir -p "${rigLock%/*}"
printf -- '---\ntype: note\nstate: heartbeat-running\nrecheck-date: 2001-01-01 00:00 +0000\nsession-id: rig-session\n---\n\nold state\n' > "$rigLock"
printf -- '---\nlast-iteration-date: 2026-10-06\n---\n\nnew state\n' | rigOp "$rigTmp/h1" --intern-op-state-note-upsert magic-coordinator
rigAssert "the state write succeeds"                        "$( cat "$rigTmp/h1.rc" ):$( grep -q -F -- 'new state' "$rigLock" && printf yes || printf no )" "0:yes"
rigAssert "recheck-date is moved forward, once"             "$( rigFieldCount "$rigLock" recheck-date ):$( [ "$( rigField "$rigLock" recheck-date )" \> "$( date -u +%Y-%m-%d )" ] && echo future || rigField "$rigLock" recheck-date )" "1:future"
rigAssert "the caller's own fields are written"             "$( rigField "$rigLock" last-iteration-date )" 2026-10-06
printf -- '---\ntype: note\nstate: heartbeat-finished\nrecheck-date: 2001-01-01 00:00 +0000\nsession-id: rig-session\n---\n\nold state\n' > "$rigLock"
printf -- 'closed state\n' | rigOp "$rigTmp/h2" --intern-op-state-note-upsert magic-coordinator
rigAssert "a finished note's recheck-date is untouched"    "$( cat "$rigTmp/h2.rc" ):$( rigField "$rigLock" recheck-date )" "0:2001-01-01 00:00 +0000"

echo "-- sweep item blocks: author and addressees --"
printf '%s\n' '{"ok":true,"messages":[{"ts":"1.000001","user":"U1","text":":m: *_magic-coordinator_* @Magic → :k: *_rig-member_* <@U9>; <@U7>.\nbody. more"},{"ts":"1.000002","bot_id":"B1","text":"*_magic-team_* @Team → @here.\nbody"},{"ts":"1.000003","user":"U2","text":"hey <@U5> look"},{"ts":"1.000004","user":"U3","text":"<!channel> all"},{"ts":"1.000005","user":"U3","text":"plain"}]}' \
	| COMMS_USER_HANDLES=$'U5\talice' LC_ALL=C awk -v sourceKind=slack -v watchedName=magic-team -v channelId=CRIG -f "$rigItemsAwk" > "$rigTmp/s1"
rigAssert "header, platform and @here forms"                "$( LC_ALL=C grep -E '^(author|addressees): ' "$rigTmp/s1" | LC_ALL=C tr '\n' '|' )" "author: magic-coordinator|addressees: rig-member, U7|author: magic-team|addressees: @here (unaddressed)|author: U2|addressees: U5 (alice)|author: U3|addressees: @here (unaddressed)|author: U3|addressees: (none stated)|"
printf '%s\n' '{"ok":true,"messages":[{"ts":"1.000009","bot_id":"B1","text":"*_magic-team_* @Team → this conversation.\nbody"}],"has_more":false}' \
	| LC_ALL=C awk -v sourceKind=slack -v watchedName=magic-team -v channelId=CRIG -f "$rigItemsAwk" > "$rigTmp/s2"
rigAssert "a post headed 'this conversation' names nobody, as the send writes it" "$( LC_ALL=C grep -E '^addressees: ' "$rigTmp/s2" )" "addressees: @here (unaddressed)"
rigAssert "placed right after user:"                        "$( awk '/^user: / { userLine = NR ; } /^author: / { print ( NR == userLine + 1 ) ? "ok" : "bad" ; exit ; }' "$rigTmp/s1" )" ok

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ ITEM CREATE SHAPE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'ITEM_CREATE_SHAPE: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
