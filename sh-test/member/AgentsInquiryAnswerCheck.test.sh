#!/usr/bin/env bash
## --answer-inbox-inquiry, --mark-inbox-processed and the board's end states file one answer per inquiry. Offline, every call under env -i in the rig's tree.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigItems="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsItems.fn.sh"
rigTools="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigItems" ] || rigRefuse "the items tool file is not found: $rigItems"
[ -f "$rigTools" ] || rigRefuse "dispatcher not found: $rigTools"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsInquiryAnswerCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigData="$rigTmp/data"
rigSkills="$rigTmp/skills"
mkdir -p "$rigTmp/ws/.local" "$rigTmp/home" "$rigSkills/rig-member" "$rigSkills/rig-asker" "$rigSkills/magic-coordinator" "$rigData/inboxes/rig-member/incoming" "$rigData/inboxes/rig-member/processed" "$rigData/inboxes/rig-asker/incoming" "$rigData/inboxes/rig-asker/processed" || rigRefuse "could not create the scratch team data store"
printf 'rig\n' > "$rigSkills/rig-member/rig-member.basic.md"
printf 'rig\n' > "$rigSkills/rig-asker/rig-asker.basic.md"
printf 'rig\n' > "$rigSkills/magic-coordinator/magic-coordinator.basic.md"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || rigRefuse "the rig's owner fixtures are missing from the package"
rigOwnerWs="$rigTmp/ws" rigOwnerData="$rigData" rigOwnerHome="$rigTmp/home" rigOwnerSkills="$rigSkills"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigHolds(){ ## file, fixed text
	[ -f "$1" ] && grep -q -F -- "$2" "$1" && printf yes || printf no
}
rigField(){ ## file, field
	LC_ALL=C awk -v fieldName="$2" '$0 == "---" { dashCount++ ; if (dashCount >= 2) exit ; next ; } dashCount == 1 && index($0, fieldName ": ") == 1 { print substr($0, length(fieldName) + 3) ; exit ; }' "$1" 2> /dev/null
}
rigCount(){ ## member, grep pattern -- how many incoming items of that inbox match
	ls "$rigData/inboxes/$1/incoming" 2> /dev/null | LC_ALL=C grep -c -e "$2" || :
}
rigWhere(){ ## member, item name
	if [ -f "$rigData/inboxes/$1/incoming/$2" ] ; then printf incoming
	elif [ -f "$rigData/inboxes/$1/processed/$2" ] ; then printf processed
	else printf none
	fi
}
rigPut(){ ## folder (incoming|processed), member, name, from, title, body, extra header lines... -- by the inbox's owner
	local putFolder="$1" putMember="$2" putName="$3" putFrom="$4" putTitle="$5" putBody="$6" putType="${3%%-*}"
	shift 6
	{ printf -- '---\ntype: %s\nfrom: %s\ndate: 2026-11-30 10:00 +0000\nowner: %s\ndocument-contract: inbox-item.%s\n' "$putType" "$putFrom" "$putMember" "$putType"
	  while [ $# -gt 0 ] ; do printf '%s\n' "$1" ; shift ; done
	  printf -- '---\n# %s\n\n%s\n' "$putTitle" "$putBody" ; } |
		if [ "$putFolder" = incoming ] ; then rigOwnerInboxPut "$putMember" "$putName" ; else rigOwnerInboxPutHandled "$putMember" "$putName" '2026-11-30 11:00 +0000' ; fi ||
		rigRefuse "the fixture item is not written: $putName"
}
rigOp(){ ## script, result file, op and arguments...
	local opFn="$1" opOut="$2" ; shift 2
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="/usr/bin:/bin" MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_WAIT_REMIND=off ${RIG_AGENT:+MDAT_SPAWN_AGENT="$RIG_AGENT"} \
		RIG_TMP="$rigTmp" RIG_FN="$opFn" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$HOME" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$RIG_FN" "$@"
		' rig "$@" > "$opOut" 2>&1 && printf 0 > "$opOut.rc" || printf '%s' "$?" > "$opOut.rc"
}
rigAnswer(){ ## result file, arguments of the operation...
	local ansOut="$1" ; shift
	RIG_AGENT=rig-member rigOp "$rigItems" "$ansOut" --answer-inbox-inquiry --team-member rig-member "$@"
}

rigQ1=inquiry-20261130T1000Z-rig-port.md
rigA1=inquiry-20261130T1000Z-answer-rig-port.md

echo "-- 1. the answer --"
rigPut incoming rig-member "$rigQ1" rig-asker "Which port does the rig use" "Please say the port."
cp "$rigData/inboxes/rig-member/incoming/$rigQ1" "$rigTmp/q1.copy"
rigAnswer "$rigTmp/a1" "$rigQ1" --text "The rig uses port 8123."
rigAssert "the call ends rc 0, and the asker's inbox holds one answer under the name built from the original's" "$( cat "$rigTmp/a1.rc" ):$( rigCount rig-asker '^inquiry-' ):$( rigWhere rig-asker "$rigA1" )" "0:1:incoming"
rigAssert "the answer is headed with the original's title" "$( rigHolds "$rigData/inboxes/rig-asker/incoming/$rigA1" '# Answer: Which port does the rig use' )" yes
rigAssert "the answer holds the given text" "$( rigHolds "$rigData/inboxes/rig-asker/incoming/$rigA1" 'The rig uses port 8123.' )" yes
rigAssert "the answer is an inquiry from the answering member to the asker" "$( rigField "$rigData/inboxes/rig-asker/incoming/$rigA1" type ):$( rigField "$rigData/inboxes/rig-asker/incoming/$rigA1" from ):$( rigField "$rigData/inboxes/rig-asker/incoming/$rigA1" owner )" "inquiry:rig-member:rig-asker"
rigAssert "its header names the original it answers" "$( rigField "$rigData/inboxes/rig-asker/incoming/$rigA1" references )" "${rigQ1%.md}"
rigAssert "the answer carries no reply-requested key" "$( grep -c '^reply-requested:' "$rigData/inboxes/rig-asker/incoming/$rigA1" || : )" 0
rigAssert "the original left incoming/ and is in processed/, stamped" "$( rigWhere rig-member "$rigQ1" ):$( [ -n "$( rigField "$rigData/inboxes/rig-member/processed/$rigQ1" processed-at )" ] && echo stamped )" "processed:stamped"
rigAssert "the original's header names the answer item" "$( rigField "$rigData/inboxes/rig-member/processed/$rigQ1" references )" "${rigA1%.md}"
rigAssert "the call says where the answer is written, and that the original is processed" "$( rigHolds "$rigTmp/a1" "$rigA1" ):$( rigHolds "$rigTmp/a1" "$rigQ1 processed" )" "yes:yes"
rigAssert "no note is filed beside the answer for a plain original" "$( rigCount rig-asker '^note-' )" 0

echo "-- 2. twice --"
## The first call is undone as an interrupted call leaves it: the original is open again, the answer stands.
rm -f "$rigData/inboxes/rig-member/processed/$rigQ1" && cp "$rigTmp/q1.copy" "$rigData/inboxes/rig-member/incoming/$rigQ1"
printf 'The rig uses port 9456.\n' > "$rigTmp/text2"
rigAnswer "$rigTmp/a2" "$rigQ1" --from-file "$rigTmp/text2"
rigAssert "the second answer rewrites the one answer: rc 0, one item" "$( cat "$rigTmp/a2.rc" ):$( rigCount rig-asker '^inquiry-' )" "0:1"
rigAssert "the answer holds the second text and not the first" "$( rigHolds "$rigData/inboxes/rig-asker/incoming/$rigA1" 'The rig uses port 9456.' ):$( rigHolds "$rigData/inboxes/rig-asker/incoming/$rigA1" 'port 8123' )" "yes:no"
rigAssert "the original is processed again" "$( rigWhere rig-member "$rigQ1" )" processed

echo "-- 3. reply requested --"
rigQ3=inquiry-20261130T1100Z-rig-reply.md
rigA3=inquiry-20261130T1100Z-answer-rig-reply.md
rigPut incoming rig-member "$rigQ3" rig-asker "Which host does the rig use" "Please say the host." "reply-requested: yes"
rigAnswer "$rigTmp/a3" "$rigQ3" --text "The rig uses host rig-one."
rigAssert "the answer is written, the original is processed" "$( cat "$rigTmp/a3.rc" ):$( rigWhere rig-asker "$rigA3" ):$( rigWhere rig-member "$rigQ3" )" "0:incoming:processed"
rigAssert "the answer is the reply: no outcome note is filed beside it" "$( rigCount rig-asker '^note-' )" 0
rigAssert "the answer carries no reply-requested key either" "$( grep -c '^reply-requested:' "$rigData/inboxes/rig-asker/incoming/$rigA3" || : )" 0

echo "-- 4. one subject --"
rigQ4=inquiry-20261130T1200Z-rig-backup.md
rigA4=inquiry-20261130T1200Z-answer-rig-backup.md
rigPut incoming rig-asker "inquiry-20261130T1150Z-rig-open.md" rig-member "Answer: Which backup does the rig use" "Still open."
cp "$rigData/inboxes/rig-asker/incoming/inquiry-20261130T1150Z-rig-open.md" "$rigTmp/open.copy"
rigPut incoming rig-member "$rigQ4" rig-asker "Which backup does the rig use" "Please say the backup."
rigAnswer "$rigTmp/a4" "$rigQ4" --text "The rig uses the nightly backup."
rigAssert "the answer is written under its own name, nothing is appended elsewhere" "$( cat "$rigTmp/a4.rc" ):$( rigWhere rig-asker "$rigA4" ):$( rigHolds "$rigData/inboxes/rig-asker/incoming/$rigA4" 'The rig uses the nightly backup.' )" "0:incoming:yes"
rigAssert "the open inquiry of the same sender is untouched" "$( cmp -s "$rigTmp/open.copy" "$rigData/inboxes/rig-asker/incoming/inquiry-20261130T1150Z-rig-open.md" && echo same || echo changed )" same

echo "-- 5. refused --"
rigBefore="$( ls "$rigData/inboxes/rig-asker/incoming" | LC_ALL=C sort | LC_ALL=C tr '\n' ' ' )"
rigQ5=inquiry-20261130T1300Z-rig-refuse.md
rigPut incoming rig-member "$rigQ5" rig-asker "Which user does the rig use" "Please say the user."
rigN5=note-20261130T1301Z-rig-plain.md
rigPut incoming rig-member "$rigN5" rig-asker "A plain note" "Just a note."
rigQ6=inquiry-20261130T1302Z-rig-done.md
rigPut processed rig-member "$rigQ6" rig-asker "Which disk does the rig use" "Already handled." "processed-at: 2026-11-30 11:00 +0000"
rigNone(){ ## what stays: the asker's inbox as it was, and the named original where it was
	printf '%s:%s' "$( [ "$( ls "$rigData/inboxes/rig-asker/incoming" | LC_ALL=C sort | LC_ALL=C tr '\n' ' ' )" = "$rigBefore" ] && echo asker-same || echo asker-changed )" "$( rigWhere rig-member "$1" )"
}
rigAnswer "$rigTmp/r1" "$rigN5" --text "x"
rigAssert "a note is refused, nothing is written, the note stays" "$( [ "$( cat "$rigTmp/r1.rc" )" != 0 ] && echo refused ):$( rigHolds "$rigTmp/r1" 'answer-inbox-inquiry:' ):$( rigHolds "$rigTmp/r1" 'is no inquiry' ):$( rigNone "$rigN5" )" "refused:yes:yes:asker-same:incoming"
rigAnswer "$rigTmp/r2" "$rigQ6" --text "x"
rigAssert "a processed item is refused, nothing is written, it stays processed" "$( [ "$( cat "$rigTmp/r2.rc" )" != 0 ] && echo refused ):$( rigHolds "$rigTmp/r2" 'answer-inbox-inquiry:' ):$( rigHolds "$rigTmp/r2" 'processed already' ):$( rigNone "$rigQ6" )" "refused:yes:yes:asker-same:processed"
rigAnswer "$rigTmp/r3" "inquiry-20261130T1303Z-rig-nowhere.md" --text "x"
rigAssert "a name that is not there is refused, nothing is written" "$( [ "$( cat "$rigTmp/r3.rc" )" != 0 ] && echo refused ):$( rigHolds "$rigTmp/r3" 'answer-inbox-inquiry:' ):$( rigHolds "$rigTmp/r3" 'is not in rig-member' ):$( rigNone "inquiry-20261130T1303Z-rig-nowhere.md" )" "refused:yes:yes:asker-same:none"
rigAnswer "$rigTmp/r4" "$rigQ5"
rigAssert "a call with neither text nor file is refused, the original stays open" "$( [ "$( cat "$rigTmp/r4.rc" )" != 0 ] && echo refused ):$( rigHolds "$rigTmp/r4" 'answer-inbox-inquiry:' ):$( rigHolds "$rigTmp/r4" '--text <words> or --from-file <path>' ):$( rigNone "$rigQ5" )" "refused:yes:yes:asker-same:incoming"
rigAnswer "$rigTmp/r5" "$rigQ5" --text "x" --reply
rigAssert "a call with --reply is refused, the original stays open" "$( [ "$( cat "$rigTmp/r5.rc" )" != 0 ] && echo refused ):$( rigHolds "$rigTmp/r5" 'answer-inbox-inquiry:' ):$( rigHolds "$rigTmp/r5" 'never asks for a reply' ):$( rigNone "$rigQ5" )" "refused:yes:yes:asker-same:incoming"

echo "-- 6. the contract --"
rigAssert "the answer meets the inquiry contract: the validator finds no row" "$( rigOp "$rigTools" "$rigTmp/validate" --intern-doc-validate inbox-item.inquiry "$rigData/inboxes/rig-asker/incoming/$rigA1" ; grep -c ': contract-' "$rigTmp/validate" || : )" 0
printf -- '---\ntype: note\n---\nno owner, no from\n' > "$rigTmp/bad.md"
rigAssert "control: a known-bad item makes the validator find rows" "$( rigOp "$rigTools" "$rigTmp/validate" --intern-doc-validate inbox-item.inquiry "$rigTmp/bad.md" ; [ "$( grep -c ': contract-' "$rigTmp/validate" || : )" -gt 0 ] && echo rows )" rows

echo "-- 7. marking an inquiry --"
rigMark(){ ## result file, arguments after the operation name...
	local markOut="$1" ; shift
	RIG_AGENT=rig-member rigOp "$rigItems" "$markOut" --mark-inbox-processed --team-member rig-member "$@"
}
rigGate(){ ## result file, item name -- the call's rc and where the item is now
	printf '%s:%s' "$( cat "$1.rc" )" "$( rigWhere rig-member "$2" )"
}
rigBoardPut(){ ## state, name, header line (may be empty), body
	{ printf -- '---\ntype: task\n'
	  case "$3" in from:*) ;; *) printf 'from: magic-coordinator\n' ;; esac
	  printf 'date: 2026-11-30 10:00 +0000\nowner: rig-member\n'
	  [ -z "$3" ] || printf '%s\n' "$3"
	  printf -- '---\n# A task\n\n%s\n' "$4" ; } | rigOwnerBoardPut "$1" "$2" || rigRefuse "the board item is not written: $2"
}
rigG1=inquiry-20261130T1400Z-rig-gate.md
rigPut incoming rig-member "$rigG1" rig-asker "Which queue does the rig use" "Please say the queue."
rigMark "$rigTmp/g1" "$rigG1"
rigAssert "an inquiry with no answer, no board item and no reason is refused and stays in incoming/" "$( [ "$( cat "$rigTmp/g1.rc" )" != 0 ] && echo refused ):$( rigWhere rig-member "$rigG1" )" "refused:incoming"
rigAssert "the refusal says the three ways, and that an inquiry with no work in it is trashed" "$( rigHolds "$rigTmp/g1" '--answer-inbox-inquiry' ):$( rigHolds "$rigTmp/g1" 'board item' ):$( rigHolds "$rigTmp/g1" '--reason' ):$( rigHolds "$rigTmp/g1" '--trash-inbox-item' )" "yes:yes:yes:yes"

rigG2=inquiry-20261130T1401Z-rig-gate-answered.md
rigPut incoming rig-member "$rigG2" rig-asker "Which cache does the rig use" "Please say the cache." "references: inquiry-20261130T1401Z-answer-rig-gate-answered"
rigMark "$rigTmp/g2" "$rigG2"
rigAssert "an inquiry with the answer's header on it is marked" "$( rigGate "$rigTmp/g2" "$rigG2" )" "0:processed"
rigG2b=inquiry-20261130T1402Z-rig-gate-other.md
rigPut incoming rig-member "$rigG2b" rig-asker "Which pool does the rig use" "Please say the pool." "references: inquiry-20261130T1402Z-answer-rig-somewhere-else"
rigMark "$rigTmp/g2b" "$rigG2b"
rigAssert "a header that names another item is no answer: refused, stays in incoming/" "$( [ "$( cat "$rigTmp/g2b.rc" )" != 0 ] && echo refused ):$( rigWhere rig-member "$rigG2b" )" "refused:incoming"

rigG3a=inquiry-20261130T1410Z-rig-gate-refs.md
rigPut incoming rig-member "$rigG3a" rig-asker "Which log does the rig use" "Please say the log."
rigBoardPut backlog task-20261130T1410Z-rig-refs.md "references: vault-note-one, ${rigG3a%.md}" "Work for the log."
rigMark "$rigTmp/g3a" "$rigG3a"
rigAssert "a board item that names it in references, without .md, in the backlog: marked" "$( rigGate "$rigTmp/g3a" "$rigG3a" )" "0:processed"
rigG3b=inquiry-20261130T1411Z-rig-gate-follows.md
rigPut incoming rig-member "$rigG3b" rig-asker "Which key does the rig use" "Please say the key."
rigBoardPut pending task-20261130T1411Z-rig-follows.md "follows-up: $rigG3b" "Work for the key."
rigMark "$rigTmp/g3b" "$rigG3b"
rigAssert "a board item that names it in follows-up, with .md, in pending: marked" "$( rigGate "$rigTmp/g3b" "$rigG3b" )" "0:processed"
rigG3c=inquiry-20261130T1412Z-rig-gate-groomed.md
rigPut incoming rig-member "$rigG3c" rig-asker "Which lock does the rig use" "Please say the lock."
rigBoardPut archived task-20261130T1412Z-rig-groomed.md "groomed-from: ${rigG3c%.md}" "Work for the lock."
rigMark "$rigTmp/g3c" "$rigG3c"
rigAssert "a board item that names it in groomed-from, in archived: marked" "$( rigGate "$rigTmp/g3c" "$rigG3c" )" "0:processed"
rigG3d=inquiry-20261130T1413Z-rig-gate-from.md
rigPut incoming rig-member "$rigG3d" rig-asker "Which role does the rig use" "Please say the role."
rigBoardPut retained task-20261130T1413Z-rig-from.md "from: ${rigG3d%.md}" "Work for the role."
rigMark "$rigTmp/g3d" "$rigG3d"
rigAssert "a board item that names it in from, in retained: marked" "$( rigGate "$rigTmp/g3d" "$rigG3d" )" "0:processed"
rigG3e=inquiry-20261130T1414Z-rig-gate-body.md
rigPut incoming rig-member "$rigG3e" rig-asker "Which zone does the rig use" "Please say the zone."
rigBoardPut running task-20261130T1414Z-rig-body.md "" "The work of $rigG3e is placed here."
rigMark "$rigTmp/g3e" "$rigG3e"
rigAssert "a board item that names it in its body, with .md, in running: marked" "$( rigGate "$rigTmp/g3e" "$rigG3e" )" "0:processed"
rigG3f=inquiry-20261130T1415Z-rig-gate-text.md
rigPut incoming rig-member "$rigG3f" rig-asker "Which tier does the rig use" "Please say the tier."
rigBoardPut review task-20261130T1415Z-rig-text.md "" "The work of ${rigG3f%.md}, without the ending, is placed here."
rigMark "$rigTmp/g3f" "$rigG3f"
rigAssert "a board item that names it in its body, without .md, in review: marked" "$( rigGate "$rigTmp/g3f" "$rigG3f" )" "0:processed"
rigG3g=inquiry-20261130T1416Z-rig-gate-longer.md
rigPut incoming rig-member "$rigG3g" rig-asker "Which seat does the rig use" "Please say the seat."
rigBoardPut backlog task-20261130T1416Z-rig-longer.md "references: ${rigG3g%.md}-two" "The work of ${rigG3g%.md}-two is placed here."
rigMark "$rigTmp/g3g" "$rigG3g"
rigAssert "a board item that names a longer name is no placement: refused, stays in incoming/" "$( [ "$( cat "$rigTmp/g3g.rc" )" != 0 ] && echo refused ):$( rigWhere rig-member "$rigG3g" )" "refused:incoming"
rigG3h=inquiry-20261130T1417Z-rig-gate-blocks.md
rigPut incoming rig-member "$rigG3h" rig-asker "Which node does the rig use" "Please say the node."
rigBoardPut backlog task-20261130T1417Z-rig-blocks.md "blocks: ${rigG3h%.md}" "A task that has no word of it."
rigMark "$rigTmp/g3h" "$rigG3h"
rigAssert "a board item that names it only in another key is no placement: refused, stays in incoming/" "$( [ "$( cat "$rigTmp/g3h.rc" )" != 0 ] && echo refused ):$( rigWhere rig-member "$rigG3h" )" "refused:incoming"

rigG4=inquiry-20261130T1420Z-rig-gate-reason.md
rigReason="routed to rig-asker as task-20261130T1500Z-rig-route"
rigPut incoming rig-member "$rigG4" rig-asker "Which mount does the rig use" "Please say the mount."
rigMark "$rigTmp/g4" "$rigG4" --reason "$rigReason"
rigAssert "with --reason the inquiry is marked" "$( rigGate "$rigTmp/g4" "$rigG4" )" "0:processed"
rigAssert "the reason is kept on the processed inquiry, in its status header" "$( rigField "$rigData/inboxes/rig-member/processed/$rigG4" status )" "closed with a reason: $rigReason"
rigG4b=inquiry-20261130T1421Z-rig-gate-empty.md
rigPut incoming rig-member "$rigG4b" rig-asker "Which share does the rig use" "Please say the share."
rigMark "$rigTmp/g4b" "$rigG4b" --reason ""
rigAssert "an empty --reason is no reason: refused, stays in incoming/" "$( [ "$( cat "$rigTmp/g4b.rc" )" != 0 ] && echo refused ):$( rigWhere rig-member "$rigG4b" )" "refused:incoming"

rigG5=note-20261130T1430Z-rig-gate-note.md
rigPut incoming rig-member "$rigG5" rig-asker "A plain note" "Just a note."
rigMark "$rigTmp/g5" "$rigG5"
rigAssert "a note is marked as before" "$( rigGate "$rigTmp/g5" "$rigG5" )" "0:processed"
rigG5b=reflection-20261130T1431Z-rig-gate-reflection.md
rigPut incoming rig-member "$rigG5b" rig-member "A lesson" "What was learned."
rigMark "$rigTmp/g5b" "$rigG5b"
rigAssert "a reflection is marked as before" "$( rigGate "$rigTmp/g5b" "$rigG5b" )" "0:processed"
rigG5c=inquiry-20261130T1432Z-rig-gate-update.md
rigPut incoming rig-member "$rigG5c" rig-asker "Update a document" "Please change it." "update-kind: document" "update-target: docs/rig.md"
rigMark "$rigTmp/g5c" "$rigG5c"
rigAssert "an update request, which the librarian's queue closes, is marked as before" "$( rigGate "$rigTmp/g5c" "$rigG5c" )" "0:processed"

rigG6=inquiry-20261130T1440Z-rig-gate-trash.md
rigPut incoming rig-member "$rigG6" rig-asker "Which spam does the rig use" "Buy now."
RIG_AGENT=rig-member rigOp "$rigItems" "$rigTmp/g6" --trash-inbox-item --team-member rig-member "$rigG6"
rigAssert "an unanswered inquiry is trashed as before" "$( rigGate "$rigTmp/g6" "$rigG6" )" "0:none"

echo "-- 8. the close of a board item --"
mkdir -p "$rigTmp/bin" "$rigTmp/scenario" "$rigTmp/ws/.local/.agents" "$rigSkills/rig-asker2" "$rigData/inboxes/rig-asker2/incoming" "$rigData/inboxes/rig-asker2/processed"
printf 'rig\n' > "$rigSkills/rig-asker2/rig-asker2.basic.md"
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/harness-ask-check.curl.stub.sh" "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
: > "$rigTmp/scenario/curl.log"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
rigOwnerBoardReady
rigAccept(){ ## result file, item stem -- the accept of a board item in review, as magic-coordinator
	local accOut="$1"
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin" MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" \
		MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_TMP="$rigTmp" RIG_SCENARIO="$rigTmp/scenario" RIG_CURL_LOG="$rigTmp/scenario/curl.log" RIG_FN="$rigTools" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			[ "$( command -v curl )" = "$RIG_TMP/bin/curl" ] || exit 98
			cd "$MMDAPP" && exec bash "$RIG_FN" --accept-review --team-member magic-coordinator "$1" --summary "all done" --claim-checked "rig: the item was read"
		' rig "$2" > "$accOut" 2>&1 && printf 0 > "$accOut.rc" || printf '%s' "$?" > "$accOut.rc"
}
rigBoardLoc(){ ## item filename -- which board/<state>/ holds it
	local locDir
	for locDir in "$rigData"/board/*/ ; do
		[ -f "$locDir$1" ] && { basename "$locDir" ; return 0 ; }
	done
	printf 'not-found'
}
rigItemPut(){ ## state, item filename, frontmatter lines (may be empty), body
	{ printf -- '---\ntype: task\nowner: rig\n'
	  [ -z "$3" ] || printf '%s\n' "$3"
	  ## An accept needs the item's two reads on record, so every item here carries both.
	  printf -- 'review-since-epoch: 1000\n---\n\n%s\n\n## Decisions\n<!-- decisions-of: %s -->\n\n- 2026-01-01T00:00Z magic-coordinator review: conventions: magic-librarian:rig-conventions\n- 2026-01-01T00:00Z magic-coordinator review: code: magic-tester:rig-code\n' "$4" "${2%.md}" ; } | rigOwnerBoardPut "$1" "$2"
}
rigAnswerOf(){ ## inquiry item name -- the answer name built from it
	printf '%s' "${1:0:23}answer-${1:23}"
}

rigC1=inquiry-20261130T1500Z-rig-close-one.md
rigPut processed rig-member "$rigC1" rig-asker "Which tape does the rig use" "Please say the tape." "processed-at: 2026-11-30 11:00 +0000"
rigItemPut review task-rig-close-one.md "references: ${rigC1%.md}" "The tape work is on this item."
rigAccept "$rigTmp/c1" task-rig-close-one
rigCA1="$( rigAnswerOf "$rigC1" )"
rigAssert "an item that names one inquiry is accepted" "$( cat "$rigTmp/c1.rc" ):$( rigBoardLoc task-rig-close-one.md )" "0:processed"
rigAssert "the asker's inbox holds one answer, from the member that held the inquiry" "$( rigCount rig-asker 'answer-rig-close-one' ):$( rigField "$rigData/inboxes/rig-asker/incoming/$rigCA1" from ):$( rigField "$rigData/inboxes/rig-asker/incoming/$rigCA1" references )" "1:rig-member:${rigC1%.md}"
rigAssert "the answer names the item, the state it ended in and its resolution" "$( rigHolds "$rigData/inboxes/rig-asker/incoming/$rigCA1" 'Board item: task-rig-close-one' ):$( rigHolds "$rigData/inboxes/rig-asker/incoming/$rigCA1" 'State: processed' ):$( rigHolds "$rigData/inboxes/rig-asker/incoming/$rigCA1" 'Resolution: accepted: all done' )" "yes:yes:yes"
rigAssert "the answer is headed with the inquiry's title" "$( rigHolds "$rigData/inboxes/rig-asker/incoming/$rigCA1" '# Answer: Which tape does the rig use' )" yes
rigAssert "the processed inquiry records the answer in its references" "$( rigField "$rigData/inboxes/rig-member/processed/$rigC1" references )" "${rigCA1%.md}"

rigC2a=inquiry-20261130T1501Z-rig-close-two-a.md
rigC2b=inquiry-20261130T1502Z-rig-close-two-b.md
rigPut processed rig-member "$rigC2a" rig-asker "Which wire does the rig use" "Please say the wire." "processed-at: 2026-11-30 11:00 +0000"
rigPut processed rig-member "$rigC2b" rig-asker2 "Which plug does the rig use" "Please say the plug." "processed-at: 2026-11-30 11:00 +0000"
rigItemPut review task-rig-close-two.md "references: ${rigC2a%.md}" "The plug work, ${rigC2b}, is here too."
rigAccept "$rigTmp/c2" task-rig-close-two
rigAssert "an item that names two inquiries of two askers is accepted" "$( cat "$rigTmp/c2.rc" ):$( rigBoardLoc task-rig-close-two.md )" "0:processed"
rigAssert "each asker holds one answer, and no other" "$( rigCount rig-asker 'answer-rig-close-two-a' ):$( rigCount rig-asker2 'answer-rig-close-two-b' ):$( rigCount rig-asker 'answer-rig-close-two-b' ):$( rigCount rig-asker2 'answer-rig-close-two-a' )" "1:1:0:0"

rigC3=inquiry-20261130T1503Z-rig-close-hand.md
rigCA3="$( rigAnswerOf "$rigC3" )"
rigPut processed rig-member "$rigC3" rig-asker "Which tray does the rig use" "Please say the tray." "processed-at: 2026-11-30 11:00 +0000" "references: ${rigCA3%.md}"
rigPut incoming rig-asker "$rigCA3" rig-member "Answer: Which tray does the rig use" "By hand."
cp "$rigData/inboxes/rig-asker/incoming/$rigCA3" "$rigTmp/hand.copy"
rigItemPut review task-rig-close-hand.md "references: ${rigC3%.md}" "The tray work is on this item."
rigAccept "$rigTmp/c3" task-rig-close-hand
rigAssert "an inquiry already answered by hand gets no second answer" "$( cat "$rigTmp/c3.rc" ):$( rigBoardLoc task-rig-close-hand.md ):$( rigCount rig-asker 'answer-rig-close-hand' ):$( cmp -s "$rigTmp/hand.copy" "$rigData/inboxes/rig-asker/incoming/$rigCA3" && echo same || echo changed )" "0:processed:1:same"

rigItemPut review task-rig-close-none.md "" "A task that names no inquiry at all."
rigNoneBefore="$( cd "$rigData/inboxes" && find . -type f -exec cksum {} + | LC_ALL=C sort )"
rigAccept "$rigTmp/c4" task-rig-close-none
rigAssert "an item that names no inquiry is accepted and nothing is written in any inbox" "$( cat "$rigTmp/c4.rc" ):$( rigBoardLoc task-rig-close-none.md ):$( [ "$( cd "$rigData/inboxes" && find . -type f -exec cksum {} + | LC_ALL=C sort )" = "$rigNoneBefore" ] && echo same || echo changed )" "0:processed:same"

rigC5=inquiry-20261130T1504Z-rig-close-ghost.md
rigPut processed rig-member "$rigC5" rig-ghost "Which belt does the rig use" "Please say the belt." "processed-at: 2026-11-30 11:00 +0000"
rigItemPut review task-rig-close-ghost.md "references: ${rigC5%.md}" "The belt work is on this item."
rigAccept "$rigTmp/c5" task-rig-close-ghost
rigAssert "an answer that cannot be written does not stop the close" "$( cat "$rigTmp/c5.rc" ):$( rigBoardLoc task-rig-close-ghost.md )" "0:processed"
rigAssert "the close says the answer could not be written" "$( rigHolds "$rigTmp/c5" "could not be written for rig-ghost" )" yes
rigAssert "the inquiry stays as it was, with no answer recorded" "$( rigField "$rigData/inboxes/rig-member/processed/$rigC5" references )" ""

echo "-- 9. every end of a board item --"
rigBoardOp(){ ## result file, tool script, arguments... -- one board call as magic-coordinator's console, the fake curl first on PATH
	local moveOut="$1" moveFn="$2" ; shift 2
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin" MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" \
		MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_TMP="$rigTmp" RIG_SCENARIO="$rigTmp/scenario" RIG_CURL_LOG="$rigTmp/scenario/curl.log" RIG_FN="$moveFn" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			[ "$( command -v curl )" = "$RIG_TMP/bin/curl" ] || exit 98
			cd "$MMDAPP" && exec bash "$RIG_FN" "$@"
		' rig "$@" > "$moveOut" 2>&1 && printf 0 > "$moveOut.rc" || printf '%s' "$?" > "$moveOut.rc"
}
rigAnswerHolds(){ ## asker, inquiry item name, text -- whether the answer built from the inquiry holds the text
	rigHolds "$rigData/inboxes/$1/incoming/$( rigAnswerOf "$2" )" "$3"
}
rigEnded(){ ## result file, item stem, asker, inquiry name, state, resolution -- the rc and where the item is, then the answer's count, state and resolution
	printf '%s:%s:%s:%s:%s:%s' "$( cat "$1.rc" )" "$( rigBoardLoc "$2.md" )" "$( rigCount "$3" "$( rigAnswerOf "${4%.md}" )" )" "$( rigAnswerHolds "$3" "$4" "Board item: $2" )" "$( rigAnswerHolds "$3" "$4" "State: $5" )" "$( rigAnswerHolds "$3" "$4" "Resolution: $6" )"
}
rigC6=inquiry-20261130T1510Z-rig-mv-one.md
rigPut processed rig-member "$rigC6" rig-asker "Which hub does the rig use" "Please say the hub." "processed-at: 2026-11-30 11:00 +0000"
rigItemPut running task-rig-mv-one.md "references: ${rigC6%.md}" "The hub work is on this item."
rigBoardOp "$rigTmp/e1" "$rigTools" --move-to-processed --team-member magic-coordinator task-rig-mv-one.md --from-state:running "--header:upsert:outcome:shipped in the rig"
rigAssert "--move-to-processed: one answer, with the state and the resolution the item records" "$( rigEnded "$rigTmp/e1" task-rig-mv-one rig-asker "$rigC6" processed 'shipped in the rig' )" "0:processed:1:yes:yes:yes"

rigC7=inquiry-20261130T1511Z-rig-mv-bare.md
rigPut processed rig-member "$rigC7" rig-asker2 "Which rack does the rig use" "Please say the rack." "processed-at: 2026-11-30 11:00 +0000"
rigItemPut running task-rig-mv-bare.md "references: ${rigC7%.md}" "The rack work is on this item."
rigBoardOp "$rigTmp/e2" "$rigTools" --move-to-processed --team-member magic-coordinator task-rig-mv-bare.md --from-state:running
rigAssert "a move that records no resolution says so, and answers once" "$( rigEnded "$rigTmp/e2" task-rig-mv-bare rig-asker2 "$rigC7" processed 'not recorded on the item' )" "0:processed:1:yes:yes:yes"

rigC8=inquiry-20261130T1512Z-rig-gr-proc.md
rigPut processed rig-member "$rigC8" rig-asker "Which gate does the rig use" "Please say the gate." "processed-at: 2026-11-30 11:00 +0000"
rigItemPut running task-rig-gr-proc.md "references: ${rigC8%.md}" "The gate work is on this item."
rigBoardOp "$rigTmp/e3" "$rigItems" --grooming-to-processed --team-member magic-coordinator task-rig-gr-proc.md --from-state:running --owner-header-value rig
rigAssert "the grooming move into processed: one answer, with its state" "$( rigEnded "$rigTmp/e3" task-rig-gr-proc rig-asker "$rigC8" processed 'not recorded on the item' )" "0:processed:1:yes:yes:yes"

rigC9=inquiry-20261130T1513Z-rig-gr-arch.md
rigPut processed rig-member "$rigC9" rig-asker2 "Which door does the rig use" "Please say the door." "processed-at: 2026-11-30 11:00 +0000"
rigItemPut running task-rig-gr-arch.md "references: ${rigC9%.md}" "The door work is on this item."
rigBoardOp "$rigTmp/e4" "$rigItems" --grooming-to-archived --team-member magic-coordinator task-rig-gr-arch.md --from-state:running --owner-header-value rig
rigAssert "a move straight to archived: one answer, with its state" "$( rigEnded "$rigTmp/e4" task-rig-gr-arch rig-asker2 "$rigC9" archived 'not recorded on the item' )" "0:archived:1:yes:yes:yes"

rigC10=inquiry-20261130T1514Z-rig-gr-ret.md
rigPut processed rig-member "$rigC10" rig-asker "Which roof does the rig use" "Please say the roof." "processed-at: 2026-11-30 11:00 +0000"
rigItemPut running task-rig-gr-ret.md "references: ${rigC10%.md}" "The roof work is on this item."
rigBoardOp "$rigTmp/e5" "$rigItems" --grooming-to-retained --team-member magic-coordinator task-rig-gr-ret.md --from-state:running --owner-header-value rig
rigAssert "a move straight to retained: one answer, with its state" "$( rigEnded "$rigTmp/e5" task-rig-gr-ret rig-asker "$rigC10" retained 'not recorded on the item' )" "0:retained:1:yes:yes:yes"

rigC11=inquiry-20261130T1515Z-rig-acc-arch.md
rigPut processed rig-member "$rigC11" rig-asker2 "Which wall does the rig use" "Please say the wall." "processed-at: 2026-11-30 11:00 +0000"
rigItemPut review task-rig-acc-arch.md "references: ${rigC11%.md}" "The wall work is on this item."
rigAccept "$rigTmp/e6" task-rig-acc-arch
rigEndCopy="$rigTmp/accarch.copy"
cp "$rigData/inboxes/rig-asker2/incoming/$( rigAnswerOf "$rigC11" )" "$rigEndCopy"
rigBoardOp "$rigTmp/e7" "$rigItems" --grooming-to-archived --team-member magic-coordinator task-rig-acc-arch.md --from-state:processed --owner-header-value rig
rigAssert "an accept, then a move to archived: still one answer, and it is as the accept filed it" "$( cat "$rigTmp/e7.rc" ):$( rigBoardLoc task-rig-acc-arch.md ):$( rigCount rig-asker2 'answer-rig-acc-arch' ):$( cmp -s "$rigEndCopy" "$rigData/inboxes/rig-asker2/incoming/$( rigAnswerOf "$rigC11" )" && echo same || echo changed ):$( rigAnswerHolds rig-asker2 "$rigC11" 'Resolution: accepted: all done' )" "0:archived:1:same:yes"

rigC12=inquiry-20261130T1516Z-rig-bolt.md
rigPut processed rig-member "$rigC12" rig-asker "Which bolt does the rig use" "Please say the bolt." "processed-at: 2026-11-30 11:00 +0000"
rigItemPut processed task-rig-bolt.md "references: ${rigC12%.md}" "The bolt work is on this item."
rigBoardOp "$rigTmp/e8" "$rigTools" --move-to-backlog --team-member magic-coordinator task-rig-bolt.md --from-state:processed
rigAssert "a move back out of an end state writes nothing" "$( cat "$rigTmp/e8.rc" ):$( rigBoardLoc task-rig-bolt.md ):$( rigCount rig-asker 'answer-rig-bolt' )" "0:backlog:0"

echo "-- 10. an answer is marked freely --"
rigAskerMark(){ ## result file, item name -- the asker marks an item of its own inbox
	RIG_AGENT=rig-asker rigOp "$rigItems" "$1" --mark-inbox-processed --team-member rig-asker "$2"
}
rigAskerMark "$rigTmp/f1" "$rigA1"
rigAssert "the asker marks an answer processed with no reason and no board item" "$( cat "$rigTmp/f1.rc" ):$( rigWhere rig-asker "$rigA1" )" "0:processed"
rigAskerMark "$rigTmp/f2" "$rigCA1"
rigAssert "so it does an answer a board item's close filed" "$( cat "$rigTmp/f2.rc" ):$( rigWhere rig-asker "$rigCA1" )" "0:processed"
rigF3=inquiry-20261130T1600Z-answer-rig-plain.md
rigPut incoming rig-asker "$rigF3" rig-member "Which pad does the rig use" "Please say the pad."
rigAskerMark "$rigTmp/f3" "$rigF3"
rigAssert "a plain inquiry named like an answer, with no references, is still refused" "$( [ "$( cat "$rigTmp/f3.rc" )" != 0 ] && echo refused ):$( rigWhere rig-asker "$rigF3" )" "refused:incoming"
rigF4=inquiry-20261130T1601Z-answer-rig-fake.md
rigPut incoming rig-asker "$rigF4" rig-member "Which pin does the rig use" "Please say the pin." "references: inquiry-20261130T1099Z-rig-other"
rigAskerMark "$rigTmp/f4" "$rigF4"
rigAssert "a name that is not the answer to the inquiry its references names is still refused" "$( [ "$( cat "$rigTmp/f4.rc" )" != 0 ] && echo refused ):$( rigWhere rig-asker "$rigF4" )" "refused:incoming"

echo "-- 11. an ask from the Hub --"
## A person of the Hub asks as user-portal-<account> and has no inbox: the answer is filed, processed, in the inbox of the member who answers.
rigH1=inquiry-20261130T1700Z-hub-ada.md
rigHA1=inquiry-20261130T1700Z-answer-hub-ada.md
rigPut incoming rig-member "$rigH1" user-portal-ada "Which hub does the portal use" "Please say the hub."
cp "$rigData/inboxes/rig-member/incoming/$rigH1" "$rigTmp/h1.copy"
rigAnswer "$rigTmp/h1a" "$rigH1" --text "The portal uses hub rig-hub."
rigAssert "the call ends rc 0, and the answer is processed in the member's own inbox" "$( cat "$rigTmp/h1a.rc" ):$( rigWhere rig-member "$rigHA1" )" "0:processed"
rigAssert "the answer is from the member, owned by the Hub asker, and names the original" "$( rigField "$rigData/inboxes/rig-member/processed/$rigHA1" from ):$( rigField "$rigData/inboxes/rig-member/processed/$rigHA1" owner ):$( rigField "$rigData/inboxes/rig-member/processed/$rigHA1" references )" "rig-member:user-portal-ada:${rigH1%.md}"
rigAssert "the answer holds the given text and is stamped processed" "$( rigHolds "$rigData/inboxes/rig-member/processed/$rigHA1" 'The portal uses hub rig-hub.' ):$( [ -n "$( rigField "$rigData/inboxes/rig-member/processed/$rigHA1" processed-at )" ] && echo stamped )" "yes:stamped"
rigAssert "the original is processed, and its references names the answer" "$( rigWhere rig-member "$rigH1" ):$( rigField "$rigData/inboxes/rig-member/processed/$rigH1" references )" "processed:${rigHA1%.md}"
rigAssert "no inbox folder is made for the Hub asker" "$( [ -d "$rigData/inboxes/user-portal-ada" ] && echo made || echo none )" none

printf -- 'The portal uses hub rig-two.\n' > "$rigTmp/h2text"
rm -f "$rigData/inboxes/rig-member/processed/$rigH1" && cp "$rigTmp/h1.copy" "$rigData/inboxes/rig-member/incoming/$rigH1"
rigAnswer "$rigTmp/h2a" "$rigH1" --from-file "$rigTmp/h2text"
rigAssert "the second answer rewrites the one answer: rc 0, it holds the second text and not the first" "$( cat "$rigTmp/h2a.rc" ):$( rigHolds "$rigData/inboxes/rig-member/processed/$rigHA1" 'hub rig-two.' ):$( rigHolds "$rigData/inboxes/rig-member/processed/$rigHA1" 'hub rig-hub.' )" "0:yes:no"

rigH3=inquiry-20261130T1710Z-hub-board.md
rigH3A=inquiry-20261130T1710Z-answer-hub-board.md
rigPut processed rig-member "$rigH3" user-portal-ada "Which board does the portal use" "Please say the board." "processed-at: 2026-11-30 11:00 +0000"
rigItemPut review task-rig-hub-board.md "references: ${rigH3%.md}" "The board work is on this item."
rigAccept "$rigTmp/h3" task-rig-hub-board
rigAssert "an item that names a processed inquiry of the Hub asker is accepted" "$( cat "$rigTmp/h3.rc" ):$( rigBoardLoc task-rig-hub-board.md )" "0:processed"
rigAssert "the answer is processed in the inbox that holds the inquiry, and names the board item" "$( rigWhere rig-member "$rigH3A" ):$( rigHolds "$rigData/inboxes/rig-member/processed/$rigH3A" 'Board item: task-rig-hub-board' )" "processed:yes"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ INQUIRY ANSWER CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'INQUIRY_ANSWER: OK (%d assertions, offline, temp store only)\n' "$rigPassCount"
