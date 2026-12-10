#!/usr/bin/env bash
## Behavioural check on the collection operation: `--intern-op-collect-sources` brings the sources a member's input scan read directly (its mailbox and its Trello) into the member's inbox, through the tooling, which holds the credentials hidden, and never changes a source's read state. Held, against a fake imaplib and a fake curl, in a rig tree of this check's own: the TTL table is one (mail 180 s, Trello 120 s, tags and chat 15 s, a scan 300 s, and Wait reads it); a mailbox is collected as one inbox note for each unseen message by one IMAP session that opens the mailbox read-only and fetches with BODY.PEEK (no STORE, COPY or EXPUNGE is ever sent);
## the pointer and the TTL (a source inside its TTL is not asked again, a forced pass finds nothing twice, a message read elsewhere keeps its note, one the member has processed is not collected again, a pass collects 64 at most); a failure is said, leaves the source due and prints no secret; Trello is collected the same way with reads only; who and what (a member with nothing configured, a client-* member on our own side, the members a scan reads, a bad call); what is stale is named; a pass is one commit; the mail TTL in worktime is three minutes with no stretch. Offline: every tree is this rig's own.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
for rigFixture in collect-sources.imaplib.stub.py collect-sources.curl.stub.sh rig-temp.include.sh ; do
	[ -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/$rigFixture" ] || rigRefuse "the fixture $rigFixture is missing from the package"
done
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsCollectSourcesCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/ws/.local/.agents" "$rigTmp/ws/.local/temp" "$rigTmp/data/inboxes" "$rigTmp/data/board" "$rigTmp/bin" "$rigTmp/py" "$rigTmp/fix" \
	"$rigTmp/skills/rig-member" "$rigTmp/skills/rig-plain" "$rigTmp/skills/client-rig"
for rigName in rig-member rig-plain client-rig ; do printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigTmp/skills/$rigName/$rigName.basic.md" ; done
## The routine whose scan is the sweep: its executor is the member whose sources the sweep reads.
printf -- '---\ntype: routine\nexecutors: rig-member\ninput-scan-def: sweep\n---\n# rig-member.sweep.routine\n' > "$rigTmp/skills/rig-member/rig-member.sweep.routine.md"
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/collect-sources.imaplib.stub.py" "$rigTmp/py/imaplib.py"
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/collect-sources.curl.stub.sh" "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl"
rigSecret="rig-app-password-SECRET-0001"
rigTrelloKey="rig-trello-key-SECRET-0002" rigTrelloToken="rig-trello-token-SECRET-0003"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nMDAT_SCHEDULE_TIMEZONE=UTC\nMDAT_SCHEDULE_WEEKEND=sat,sun\nMDAT_SCHEDULE_WORKTIME=09:00 18:00 workdays\n' > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
printf 'EMAIL_IMAP_HOST=imap.rig.invalid\nEMAIL_USER=rig@rig.invalid\nEMAIL_APP_PASSWORD=%s\nTRELLO_KEY=%s\nTRELLO_TOKEN=%s\n' "$rigSecret" "$rigTrelloKey" "$rigTrelloToken" > "$rigTmp/ws/.local/.agents/rig-member.agent.env"
printf 'EMAIL_IMAP_HOST=imap.rig.invalid\nEMAIL_USER=client@rig.invalid\nEMAIL_APP_PASSWORD=%s\n' "$rigSecret" > "$rigTmp/ws/.local/.agents/client-rig.agent.env"
## A clock of the rig's own: `date +%s` reads the fixed instant in now.epoch (a Sunday out of worktime by default), every other call goes to the real date; MDAT_SCHEDULE_TIMEZONE=UTC makes the offset 0, so worktime is decided by now.epoch alone (AgentsToolsSourceTtlOf).
rigRealTool date "$rigTmp/bin/date.real" 2> /dev/null || rigRefuse "no real date on PATH"
cat > "$rigTmp/bin/date" <<'RIGDATE'
#!/bin/sh
## +%s reads the fixed instant in now.epoch; every other call goes to the real date (TZ is the caller's).
real="${0%/*}/date.real"
case "$*" in
	+%s) cat "${0%/*}/../now.epoch" ; exit 0 ;;
esac
exec "$real" "$@"
RIGDATE
chmod +x "$rigTmp/bin/date"
printf '1792897200\n' > "$rigTmp/now.epoch"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigField(){ ## file, field -- the first value of a frontmatter key
	LC_ALL=C awk -v wantKey="$2: " 'NR == 1 { next ; } $0 == "---" { exit ; } index( $0, wantKey ) == 1 { print substr( $0, length( wantKey ) + 1 ) ; exit ; }' "$1" 2> /dev/null
}
rigMailbox(){ ## "<uid> <unseen|seen>"... -- the fake mailbox as it is now
	: > "$rigTmp/fix/mailbox"
	local mailboxRow
	for mailboxRow in "$@" ; do printf '%s\n' "$mailboxRow" >> "$rigTmp/fix/mailbox" ; done
}
rigRun(){ ## options of the operation -- output in $rigTmp/out and $rigTmp/err, the operation's status returned
	local runRc=0
	: > "$rigTmp/fix/imap.log" ; : > "$rigTmp/fix/curl.log"
	env -i MDAT_TEAM_DATA_COMMIT_THREAD=off MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin" MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigTmp/data" MDAT_SKILLSET_ROOT="$rigTmp/skills" \
		MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" PYTHONPATH="$rigTmp/py" PYTHONDONTWRITEBYTECODE=1 \
		FIX_DIR="$rigTmp/fix" RIG_TMP="$rigTmp" MDAT_COLLECT_LOCK_TRIES=1 \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$( command -v curl )" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-collect-sources "$@"
		' rig "$@" > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null || runRc=$?
	[ "$runRc" != 99 ] || rigRefuse "the call was not contained in the rig tree"
	return "$runRc"
}
rigKey(){ ## state name (<kind>.<member>), key -- the value of a key of a source's state
	LC_ALL=C awk -v wantKey="$2" '$1 == wantKey { sub( /^[^ ]+ ?/, "" ) ; print ; exit ; }' "$rigTmp/ws/.local/agents/collect/$1.state" 2> /dev/null
}

echo "-- the one TTL table --"
rigAssert "mail 180, trello 120, tagged 15, scan 300, chat 15" "$( bash -c '. "$1"/sh-lib/*/AgentsTools.SourceTtl.include && for s in mail:rig-member trello:rig-member tagged:x scan:work-duty chat:s ; do printf "%s=%s " "${s%%:*}" "$( AgentsToolsSourceTtlOf "$s" )" ; done' rig "$MDLT_ORIGIN/myx/myx.distro-agents" )" "mail=180 trello=120 tagged=15 scan=300 chat=15 "
rigAssert "Wait's table is that table" "$( LC_ALL=C grep -c -F "scan:*) printf '300" "$MDLT_ORIGIN/myx/myx.distro-agents"/sh-lib/*/AgentsTools.MemberWaitCore.include ):$( LC_ALL=C grep -c -F 'AgentsToolsSourceTtlOf "$1"' "$MDLT_ORIGIN/myx/myx.distro-agents"/sh-lib/*/AgentsTools.MemberWaitCore.include )" "0:1"

echo "-- a mailbox --"
rigMailbox "201 unseen" "202 unseen" "203 seen"
rigRun --member rig-member --kind mail ; rigRc=$?
rigAssert "the call succeeds and says what it collected" "$rigRc:$( LC_ALL=C grep -c -E -- '^collect: mail:rig-member: 2 new$' "$rigTmp/out" 2> /dev/null || : )" "0:1"
rigAssert "one note for each unseen message, none for the seen one" "$( find "$rigTmp/data/inboxes/rig-member/incoming" -maxdepth 1 -name 'note-*-email-u*.md' 2> /dev/null | LC_ALL=C sort | LC_ALL=C sed 's|.*/||' | LC_ALL=C tr '\n' ' ' )" "note-20261006T1021Z-email-u201.md note-20261006T1022Z-email-u202.md "
rigItem="$rigTmp/data/inboxes/rig-member/incoming/note-20261006T1021Z-email-u201.md"
rigAssert "the note is the member's own" "$( rigField "$rigItem" type ):$( rigField "$rigItem" owner ):$( rigField "$rigItem" from )" "note:rig-member:rig-member"
rigAssert "it names the message, for marking it read afterwards" "$( rigField "$rigItem" communication-channel-id )" "email:rig@rig.invalid:201"
rigAssert "its body is the block the scan renders" "$( LC_ALL=C grep -c -E -- '^## email-message 201$' "$rigItem" 2> /dev/null || : ):$( LC_ALL=C grep -c -E -- '^subject: collect rig mail 201$' "$rigItem" 2> /dev/null || : ):$( LC_ALL=C grep -c -E -- '^status: unseen$' "$rigItem" 2> /dev/null || : )" "1:1:1"
rigAssert "no body of the mail is stored" "$( LC_ALL=C grep -c -E -- 'Body of rig mail' "$rigItem" 2> /dev/null || : )" "0"
rigAssert "the write gate refused nothing and warned of nothing" "$( LC_ALL=C grep -c -E -- 'contract-|WARNING|nothing was written' "$rigTmp/err" 2> /dev/null || : )" "0"
rigAssert "one session: one connection, one login" "$( LC_ALL=C grep -c -E -- '^CONNECT ' "$rigTmp/fix/imap.log" 2> /dev/null || : ):$( LC_ALL=C grep -c -E -- '^LOGIN ' "$rigTmp/fix/imap.log" 2> /dev/null || : )" "1:1"
rigAssert "the mailbox opened read-only, searched UNSEEN" "$( LC_ALL=C grep -c -E -- '^EXAMINE INBOX$' "$rigTmp/fix/imap.log" 2> /dev/null || : ):$( LC_ALL=C grep -c -E -- '^UID SEARCH UNSEEN$' "$rigTmp/fix/imap.log" 2> /dev/null || : ):$( LC_ALL=C grep -c -E -- '^SELECT ' "$rigTmp/fix/imap.log" 2> /dev/null || : )" "1:1:0"
rigAssert "each message fetched without setting Seen" "$( LC_ALL=C grep -c -E -- '^UID FETCH [0-9]+ \(BODY\.PEEK\[\]\)$' "$rigTmp/fix/imap.log" 2> /dev/null || : )" "2"
rigAssert "no command that changes a read state was sent" "$( LC_ALL=C grep -c -E -- 'STORE|COPY|EXPUNGE|APPEND' "$rigTmp/fix/imap.log" 2> /dev/null || : )" "0"
rigAssert "the pointer and the check time are kept, with no secret" "$( rigKey mail.rig-member result ):$( rigKey mail.rig-member last-uid ):$( [ "$( rigKey mail.rig-member checked-at )" -gt 0 ] && echo stamped || echo none )" "ok:202:stamped"
rigAssert "the password is in no output, no state, no item" "$( LC_ALL=C grep -r -l -F "$rigSecret" "$rigTmp/out" "$rigTmp/err" "$rigTmp/ws/.local/agents/collect" "$rigTmp/data" 2> /dev/null | LC_ALL=C wc -l | LC_ALL=C tr -d '[:space:]' )" "0"

echo "-- the pointer, the TTL, the mail read elsewhere --"
rigRun --member rig-member --kind mail
rigAssert "inside its TTL the source is not asked again" "$( LC_ALL=C grep -c -E -- '^collect: mail:rig-member: fresh \(checked [0-9]+s ago, ttl 180s\)$' "$rigTmp/out" 2> /dev/null || : ):$( LC_ALL=C grep -c -E -- '^CONNECT ' "$rigTmp/fix/imap.log" 2> /dev/null || : )" "1:0"
rigRun --member rig-member --kind mail --force
rigAssert "a forced pass finds nothing new, fetches nothing, and writes nothing twice" "$( LC_ALL=C grep -c -E -- '^collect: mail:rig-member: 0 new$' "$rigTmp/out" 2> /dev/null || : ):$( LC_ALL=C grep -c -E -- '^UID FETCH ' "$rigTmp/fix/imap.log" 2> /dev/null || : ):$( find "$rigTmp/data/inboxes/rig-member/incoming" -maxdepth 1 -name 'note-*-email-u*.md' 2> /dev/null | LC_ALL=C sort | LC_ALL=C sed 's|.*/||' | LC_ALL=C wc -l | LC_ALL=C tr -d '[:space:]' )" "1:0:2"
rigMailbox "201 seen" "202 unseen" "203 seen" "204 unseen"
rigRun --member rig-member --kind mail --force
rigAssert "a new message is collected" "$( LC_ALL=C grep -c -E -- '^collect: mail:rig-member: 1 new$' "$rigTmp/out" 2> /dev/null || : )" "1"
rigAssert "the mail read elsewhere keeps its note: nothing a person does to the mailbox takes a mail from the member" "$( find "$rigTmp/data/inboxes/rig-member/incoming" -maxdepth 1 -name 'note-*-email-u*.md' 2> /dev/null | LC_ALL=C sort | LC_ALL=C sed 's|.*/||' | LC_ALL=C tr '\n' ' ' )" "note-20261006T1021Z-email-u201.md note-20261006T1022Z-email-u202.md note-20261006T1024Z-email-u204.md "
rigMailbox "202 unseen" "204 unseen"
## the member processes the note of the mail 202 (what its ordinary tool does: the note leaves incoming/ for processed/)
mkdir -p "$rigTmp/data/inboxes/rig-member/processed" && mv "$rigTmp/data/inboxes/rig-member/incoming/note-20261006T1022Z-email-u202.md" "$rigTmp/data/inboxes/rig-member/processed/"
rigRun --member rig-member --kind mail --force
rigAssert "a message the member has processed is not collected again" "$( find "$rigTmp/data/inboxes/rig-member/incoming" -maxdepth 1 -name 'note-*-email-u202.md' 2> /dev/null | LC_ALL=C sort | LC_ALL=C sed 's|.*/||' | LC_ALL=C wc -l | LC_ALL=C tr -d '[:space:]' ):$( LC_ALL=C grep -c -E -- '^UID FETCH 202 ' "$rigTmp/fix/imap.log" 2> /dev/null || : )" "0:0"
rigRun --member rig-member --kind mail --force --since 06-Oct-2026
rigAssert "a bounded pass searches since the date" "$( LC_ALL=C grep -c -E -- '^UID SEARCH UNSEEN SINCE 06-Oct-2026$' "$rigTmp/fix/imap.log" 2> /dev/null || : ):$( LC_ALL=C grep -c -E -- ' 0 new$' "$rigTmp/out" 2> /dev/null || : )" "1:1"
rigMailbox ; for rigUid in $(seq 301 370) ; do printf '%s unseen\n' "$rigUid" >> "$rigTmp/fix/mailbox" ; done
rigRun --member rig-member --kind mail --force
rigAssert "a pass collects 64 at most" "$( LC_ALL=C grep -c -E -- '^collect: mail:rig-member: 64 new$' "$rigTmp/out" 2> /dev/null || : ):$( find "$rigTmp/data/inboxes/rig-member/incoming" -maxdepth 1 -name 'note-*-email-u3*.md' 2> /dev/null | LC_ALL=C sort | LC_ALL=C sed 's|.*/||' | LC_ALL=C wc -l | LC_ALL=C tr -d '[:space:]' )" "1:64"
rigRun --member rig-member --kind mail --force
rigAssert "the pointer carries the rest to the next pass" "$( LC_ALL=C grep -c -E -- '^collect: mail:rig-member: 6 new$' "$rigTmp/out" 2> /dev/null || : ):$( find "$rigTmp/data/inboxes/rig-member/incoming" -maxdepth 1 -name 'note-*-email-u3*.md' 2> /dev/null | LC_ALL=C sort | LC_ALL=C sed 's|.*/||' | LC_ALL=C wc -l | LC_ALL=C tr -d '[:space:]' )" "1:70"

echo "-- a failure --"
rigMailbox "401 unseen"
: > "$rigTmp/fix/login-fails"
rm -f "$rigTmp/ws/.local/agents/collect/mail.rig-member.state"
rigRun --member rig-member --kind mail ; rigRc=$?
rigAssert "is said, with the status of a partial run" "$rigRc:$( LC_ALL=C grep -c -E -- '^collect: mail:rig-member: failed -- ' "$rigTmp/out" 2> /dev/null || : )" "3:1"
rigAssert "leaves the source due, and the failure kept" "$( rigKey mail.rig-member result ):$( rigKey mail.rig-member checked-at )" "failed:0"
rigAssert "no secret is said" "$( LC_ALL=C grep -r -l -F -e "$rigSecret" "$rigTmp/out" "$rigTmp/err" "$rigTmp/ws/.local/agents/collect" 2> /dev/null | LC_ALL=C wc -l | LC_ALL=C tr -d '[:space:]' )" "0"
rm -f "$rigTmp/fix/login-fails"
rigRun --member rig-member --kind mail ; rigRc=$?
rigAssert "the next call tries again at once and collects" "$rigRc:$( LC_ALL=C grep -c -E -- '^collect: mail:rig-member: 1 new$' "$rigTmp/out" 2> /dev/null || : )" "0:1"

echo "-- Trello --"
printf '%s' '[{"id":"n2","type":"commentCard","date":"2026-10-06T11:00:00.000Z","unread":true,"memberCreator":{"username":"alice"},"data":{"text":"second","card":{"name":"Card B"},"board":{"name":"Board X"}}},{"id":"n1","type":"addedToCard","date":"2026-10-06T09:05:00.000Z","unread":true,"memberCreator":{"username":"bob"},"data":{"card":{"name":"Card A"},"board":{"name":"Board X"}}}]' > "$rigTmp/fix/trello.json"
rigRun --member rig-member --kind trello ; rigRc=$?
rigAssert "each unread notification is a note" "$rigRc:$( LC_ALL=C grep -c -E -- '^collect: trello:rig-member: 2 new$' "$rigTmp/out" 2> /dev/null || : ):$( find "$rigTmp/data/inboxes/rig-member/incoming" -maxdepth 1 -name 'note-*-trello-*.md' 2> /dev/null | LC_ALL=C sort | LC_ALL=C sed 's|.*/||' | LC_ALL=C tr '\n' ' ' )" "0:1:note-20261006T0905Z-trello-n1.md note-20261006T1100Z-trello-n2.md "
rigItem="$rigTmp/data/inboxes/rig-member/incoming/note-20261006T1100Z-trello-n2.md"
rigAssert "its body is the block the scan renders" "$( LC_ALL=C grep -c -E -- '^## trello-notification n2$' "$rigItem" 2> /dev/null || : ):$( LC_ALL=C grep -c -E -- '^card: Card B$' "$rigItem" 2> /dev/null || : )" "1:1"
rigAssert "the write gate refused nothing and warned of nothing" "$( LC_ALL=C grep -c -E -- 'contract-|WARNING|nothing was written' "$rigTmp/err" 2> /dev/null || : )" "0"
rigAssert "only the one read was made, a GET" "$( LC_ALL=C grep -c -E -- '^GET https://api.trello.com/1/members/me/notifications\?read_filter=unread$' "$rigTmp/fix/curl.log" 2> /dev/null || : ):$( LC_ALL=C wc -l < "$rigTmp/fix/curl.log" | LC_ALL=C tr -d '[:space:]' )" "1:1"
rigAssert "the credentials are in no output, no state, no item" "$( LC_ALL=C grep -r -l -F -e "$rigTrelloKey" -e "$rigTrelloToken" "$rigTmp/out" "$rigTmp/err" "$rigTmp/ws/.local/agents/collect" "$rigTmp/data" 2> /dev/null | LC_ALL=C wc -l | LC_ALL=C tr -d '[:space:]' )" "0"
printf '%s' '[{"id":"n3","type":"commentCard","date":"2026-10-06T12:00:00.000Z","unread":true,"memberCreator":{"username":"alice"},"data":{"text":"third","card":{"name":"Card C"},"board":{"name":"Board X"}}},{"id":"n2","type":"commentCard","date":"2026-10-06T11:00:00.000Z","unread":true,"memberCreator":{"username":"alice"},"data":{"text":"second","card":{"name":"Card B"},"board":{"name":"Board X"}}}]' > "$rigTmp/fix/trello.json"
rigRun --member rig-member --kind trello --force
rigAssert "one new; the one read elsewhere keeps its note" "$( LC_ALL=C grep -c -E -- '^collect: trello:rig-member: 1 new$' "$rigTmp/out" 2> /dev/null || : ):$( find "$rigTmp/data/inboxes/rig-member/incoming" -maxdepth 1 -name 'note-*-trello-*.md' 2> /dev/null | LC_ALL=C sort | LC_ALL=C sed 's|.*/||' | LC_ALL=C tr '\n' ' ' )" "1:note-20261006T0905Z-trello-n1.md note-20261006T1100Z-trello-n2.md note-20261006T1200Z-trello-n3.md "
: > "$rigTmp/fix/trello-fails"
rigRun --member rig-member --kind trello --force ; rigRc=$?
rigAssert "a refused read is a failure, said without the credentials" "$rigRc:$( LC_ALL=C grep -c -E -- '^collect: trello:rig-member: failed -- ' "$rigTmp/out" 2> /dev/null || : ):$( LC_ALL=C grep -l -F -e "$rigTrelloKey" -e "$rigTrelloToken" "$rigTmp/out" "$rigTmp/err" 2> /dev/null | LC_ALL=C wc -l | LC_ALL=C tr -d '[:space:]' )" "3:1:0"
rm -f "$rigTmp/fix/trello-fails"

echo "-- who and what --"
rigMailbox "501 unseen"
rigRun --member rig-plain ; rigRc=$?
rigAssert "a member with nothing configured: said, nothing read" "$rigRc:$( LC_ALL=C grep -c -E -- '^collect: mail:rig-plain: not configured$' "$rigTmp/out" 2> /dev/null || : ):$( LC_ALL=C grep -c -E -- '^collect: trello:rig-plain: not configured$' "$rigTmp/out" 2> /dev/null || : ):$( LC_ALL=C grep -c -E -- '^CONNECT ' "$rigTmp/fix/imap.log" 2> /dev/null || : )" "0:1:1:0"
rigRun --member client-rig --kind mail ; rigRc=$?
rigAssert "a client-* member on our own side is skipped, its mailbox is the other organisation's" "$rigRc:$( LC_ALL=C grep -c -E -- '^collect: mail:client-rig: skipped -- ' "$rigTmp/out" 2> /dev/null || : ):$( LC_ALL=C grep -c -E -- '^CONNECT ' "$rigTmp/fix/imap.log" 2> /dev/null || : )" "0:1:0"
rigRun --all --force ; rigRc=$?
rigAssert "all: the members a scan reads are collected -- the sweep's executor, and a client-* member on the client side -- and no other" "$rigRc:$( LC_ALL=C grep -c -E -- '^collect: mail:rig-member: ' "$rigTmp/out" 2> /dev/null || : ):$( LC_ALL=C grep -c -E -- '^collect: trello:rig-member: ' "$rigTmp/out" 2> /dev/null || : ):$( LC_ALL=C grep -c -E -- '^collect: mail:client-rig: ' "$rigTmp/out" 2> /dev/null || : ):$( LC_ALL=C grep -c -E -- '^collect: (mail|trello):rig-plain: ' "$rigTmp/out" 2> /dev/null || : ):$( LC_ALL=C grep -c -E -- '^collect: trello:client-rig: ' "$rigTmp/out" 2> /dev/null || : )" "0:1:1:1:0:0"
rigRun ; rigRc=$?
rigAssert "no member and no --all is a syntax error" "$rigRc:$( LC_ALL=C grep -c -E -- 'syntax is' "$rigTmp/err" 2> /dev/null || : )" "1:1"
rigRun --member rig-member --kind nothing ; rigRc=$?
rigAssert "an unknown kind is refused" "$rigRc:$( LC_ALL=C grep -c -E -- 'kind' "$rigTmp/err" 2> /dev/null || : )" "1:1"
rigRun --member no-such-member ; rigRc=$?
rigAssert "an unknown member is refused" "$rigRc:$( LC_ALL=C grep -c -E -- 'no such member' "$rigTmp/err" 2> /dev/null || : )" "1:1"
mkdir -p "$rigTmp/ws/.local/agents/locks"
## held by this check's own shell, a holder that is alive
ln -s "$$" "$rigTmp/ws/.local/agents/locks/collect.mail.rig-member"
rigRun --member rig-member --kind mail --force ; rigRc=$?
rigAssert "a source another collection holds is busy, not read twice" "$rigRc:$( LC_ALL=C grep -c -E -- '^collect: mail:rig-member: busy -- ' "$rigTmp/out" 2> /dev/null || : ):$( LC_ALL=C grep -c -E -- '^CONNECT ' "$rigTmp/fix/imap.log" 2> /dev/null || : )" "0:1:0"
rm -f "$rigTmp/ws/.local/agents/locks/collect.mail.rig-member"

rigAssert "the client-* member's mail is in its own inbox, collected as the client's" "$( find "$rigTmp/data/inboxes/client-rig/incoming" -maxdepth 1 -name 'note-*-email-u*.md' 2> /dev/null | LC_ALL=C sort | LC_ALL=C sed 's|.*/||' | LC_ALL=C wc -l | LC_ALL=C tr -d '[:space:]' ):$( rigField "$rigTmp/data/inboxes/client-rig/incoming/$( find "$rigTmp/data/inboxes/client-rig/incoming" -maxdepth 1 -name 'note-*-email-u*.md' 2> /dev/null | LC_ALL=C sort | LC_ALL=C sed 's|.*/||' | LC_ALL=C sed -n 1p )" owner )" "1:client-rig"
rigRun --all --force
rigRun --report-stale ; rigRc=$?
rigAssert "a source just checked is not stale" "$rigRc:$( LC_ALL=C grep -c -E -- '^stale: ' "$rigTmp/out" 2> /dev/null || : )" "0:0"
LC_ALL=C awk -v oldEpoch="$(( $( < "$rigTmp/now.epoch" ) - 7000 ))" '$1 == "checked-at" { print "checked-at " oldEpoch ; next ; } { print ; }' "$rigTmp/ws/.local/agents/collect/mail.rig-member.state" > "$rigTmp/ws/.local/agents/collect/mail.rig-member.state.new" && mv "$rigTmp/ws/.local/agents/collect/mail.rig-member.state.new" "$rigTmp/ws/.local/agents/collect/mail.rig-member.state"
rigRun --report-stale ; rigRc=$?
rigAssert "one checked twenty TTLs ago is" "$rigRc:$( LC_ALL=C grep -c -E -- '^stale: mail:rig-member \(' "$rigTmp/out" 2> /dev/null || : ):$( LC_ALL=C grep -c -E -- '^stale: trello:rig-member' "$rigTmp/out" 2> /dev/null || : ):$( LC_ALL=C grep -c -E -- '^CONNECT ' "$rigTmp/fix/imap.log" 2> /dev/null || : )" "0:1:0:0"
rm -f "$rigTmp/ws/.local/agents/collect/trello.rig-member.state"
rigRun --report-stale
rigAssert "one never checked is, and nothing is read to say so" "$( LC_ALL=C grep -c -E -- '^stale: trello:rig-member \(' "$rigTmp/out" 2> /dev/null || : ):$( LC_ALL=C grep -c -E -- '^GET ' "$rigTmp/fix/curl.log" 2> /dev/null || : )" "1:0"

echo "-- a pass is one commit --"
git init -q "$rigTmp/data" && git -C "$rigTmp/data" config user.name rig && git -C "$rigTmp/data" config user.email rig@rig.invalid
git -C "$rigTmp/data" add -A > /dev/null 2>&1 ; git -C "$rigTmp/data" commit -q -m base --allow-empty > /dev/null 2>&1
rigMailbox "701 unseen" "702 unseen" "703 unseen"
rigBefore="$( git -C "$rigTmp/data" rev-list --count HEAD 2> /dev/null )"
rigRun --member rig-member --kind mail --force ; rigRc=$?
rigAssert "a pass of three mails is one commit, holding the three notes, and nothing is left uncommitted" "$rigRc:$(( $( git -C "$rigTmp/data" rev-list --count HEAD 2> /dev/null ) - rigBefore )):$( git -C "$rigTmp/data" show --name-only --format= HEAD | LC_ALL=C grep -c -- '-email-u70[123]\.md' ):$( git -C "$rigTmp/data" status --porcelain | LC_ALL=C grep -c . || : )" "0:1:3:0"
rigAssert "which says what it is" "$( git -C "$rigTmp/data" log -1 --format=%s | LC_ALL=C grep -c -E '^\* source collection of rig-member: 3 new note\(s\)$' )" "1"
printf '%s' '[{"id":"n9","type":"commentCard","date":"2026-10-06T12:30:00.000Z","unread":true,"memberCreator":{"username":"alice"},"data":{"text":"ninth","card":{"name":"Card Z"},"board":{"name":"Board X"}}}]' > "$rigTmp/fix/trello.json"
rigMailbox "704 unseen" "705 unseen"
rigBefore="$( git -C "$rigTmp/data" rev-list --count HEAD 2> /dev/null )"
rigRun --member rig-member --force ; rigRc=$?
rigAssert "the mail and the Trello of one member in one call are one commit" "$rigRc:$(( $( git -C "$rigTmp/data" rev-list --count HEAD 2> /dev/null ) - rigBefore )):$( git -C "$rigTmp/data" show --name-only --format= HEAD | LC_ALL=C grep -c -E -- '-(email-u70[45]|trello-n9)\.md' )" "0:1:3"
rigMailbox "706 unseen" "707 unseen"
rigBefore="$( git -C "$rigTmp/data" rev-list --count HEAD 2> /dev/null )"
rigRun --all --force ; rigRc=$?
rigAssert "all the members of a pass are one commit too" "$rigRc:$(( $( git -C "$rigTmp/data" rev-list --count HEAD 2> /dev/null ) - rigBefore ))" "0:1"
rigRun --member rig-member --kind mail --force ; rigRc=$?
rigAssert "a pass that wrote nothing makes no commit" "$rigRc:$(( $( git -C "$rigTmp/data" rev-list --count HEAD 2> /dev/null ) - rigBefore - 1 ))" "0:0"

echo "-- the mail TTL in worktime: three minutes, no stretch --"
rigMailbox "801 unseen"
rm -f "$rigTmp/ws/.local/agents/collect/mail.rig-member.state"
printf '1793008800\n' > "$rigTmp/now.epoch"
rigRun --member rig-member --kind mail --force ; rigRc=$?
rigAssert "in worktime the mailbox is collected, its check time stamped" "$rigRc:$( LC_ALL=C grep -c -E -- '^collect: mail:rig-member: 1 new$' "$rigTmp/out" 2> /dev/null || : ):$( [ "$( rigKey mail.rig-member checked-at )" = "1793008800" ] && echo stamped || echo none )" "0:1:stamped"
printf '1793008920\n' > "$rigTmp/now.epoch"
rigRun --member rig-member --kind mail ; rigRc=$?
rigAssert "two minutes on, in worktime: fresh, its TTL three minutes, nothing fetched" "$rigRc:$( LC_ALL=C grep -c -E -- '^collect: mail:rig-member: fresh \(checked [0-9]+s ago, ttl 180s\)$' "$rigTmp/out" 2> /dev/null || : ):$( LC_ALL=C grep -c -E -- '^CONNECT ' "$rigTmp/fix/imap.log" 2> /dev/null || : )" "0:1:0"
printf '1793009040\n' > "$rigTmp/now.epoch"
rigRun --member rig-member --kind mail ; rigRc=$?
rigAssert "four minutes on, still in worktime: fetched again, worktime stretches nothing" "$rigRc:$( LC_ALL=C grep -c -E -- '^collect: mail:rig-member: 0 new$' "$rigTmp/out" 2> /dev/null || : ):$( LC_ALL=C grep -c -E -- '^CONNECT ' "$rigTmp/fix/imap.log" 2> /dev/null || : )" "0:1:1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ COLLECT SOURCES CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'COLLECT_SOURCES: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
