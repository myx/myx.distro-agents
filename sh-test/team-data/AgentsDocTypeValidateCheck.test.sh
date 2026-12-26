#!/usr/bin/env bash
## Behavioural check on the type kinds of the one validator, `--intern-doc-validate <store>-item.<type> <file|--from-stdin>` (sh-lib/team-data/AgentsTools.DocValidate.decl.include and AgentsDocTypeCheck.awk): the rule set of a team-data type is its contract (magic-team/contracts/<kind>.contract.format.md), read by one reader. A row is `<file>:<line>: <rule>: <text>`; the rule of a reporting row starts `report-` and refuses nothing (exit 0), a refusing row exits non-zero; the disposition is the one table, per rule and call site.
## Held: every type with a contract is a kind and the reader understands every unmarked rule of every contract (a document with no key is answered as the contract's own `## Keys` section says); a document that meets its contract passes and each required key absent or empty refuses, naming the key; a value outside its key's form, a wrong literal and `type` against the file name refuse; what is only said (two keys that appear together, no frontmatter, the body of an audit table, a snapshot's file name) refuses nothing, and a key the contract does not name refuses, and a mixed document refuses; `blocks` is required on an approval and `references` of an audit or vault item never names a board item; the same rule is the same at the check and the write site;
## another contract at the skillset root of the run gives another verdict; the contracts say what the writers enforce (the owner of a board item is required, no shape shows an optional owner); a pure rule set (the same rows twice, and --from-stdin the same rows, the file name rule excepted). Offline: rig files only.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
[ -f "$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" ] || { echo "⛔ ERROR: the dispatcher is not at the origin this workspace resolves: $rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh -- refusing to report a result" >&2 ; exit 1 ; }
. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsDocTypeValidateCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigSkills="$rigTmp/skills" rigDocsDir="$rigTmp/docs"
mkdir -p "$rigWs/.local/agents" "$rigTmp/home" "$rigSkills/magic-team" "$rigDocsDir"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigRun(){ ## kind, file|--from-stdin (`rigSkillsRoot=<folder> rigRun ...` for another skillset root) -- returns its status, the rows in $rigTmp/said.out, the other stream in $rigTmp/said.err
	( cd "$rigWs" && env -i HOME="$rigTmp/home" USER=rigacct PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
		MDAT_SKILLSET_ROOT="${rigSkillsRoot:-$rigSkills}" bash "$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-doc-validate "$1" "$2" ) > "$rigTmp/said.out" 2> "$rigTmp/said.err" < "${rigStdin:-/dev/null}"
}
rigRules(){ ## the rules of the rows of the last run, in the order printed, space-separated
	LC_ALL=C sed -n -E 's/^.*:[0-9]+: ((report-)?contract-[a-z-]+): .*$/\1/p' "$rigTmp/said.out" | LC_ALL=C tr '\n' ' ' | sed 's/ $//'
}

## A task that meets its contract, and what each case takes out of it or puts in.
rigTask(){ ## file name, the lines to put after owner (may be none)
	local taskName="$1" ; shift
	printf '%s\n' '---' 'document-contract: board-item.task' 'type: task' 'from: keeper-rig' 'date: 2026-10-01 10:00 +0300' 'owner: keeper-rig' "$@" '---' '# Task: a matter' '' 'The work.' > "$rigDocsDir/$taskName"
}

echo "-- every type with a contract is a kind, and each kind answers a keyless document as its own contract says --"
rigKinds=0 rigKindFaults=0 rigUnread=0
rigKindFaultsSeen=""
## What a contract without keys says: a kind whose `## Keys` section names no key has no key to be missing, so a document with no key is that kind's own shape; every kind that names a key refuses it. The contract decides, never a number in this file.
for rigContract in "$rigOrigin/myx/myx.distro-agents/skillset/magic-team/magic-team/contracts"/*-item.*.contract.format.md ; do
	rigKind="${rigContract##*/}" ; rigKind="${rigKind%.contract.format.md}"
	rigKinds=$(( rigKinds + 1 ))
	## A page kind (confluence-item.*) is a page body checked by its sections table, never a document with a front matter: AgentsProductCardContractCheck holds it.
	case "$rigKind" in confluence-item.*) continue ;; esac
	printf '%s\n' '---' '---' > "$rigDocsDir/${rigKind#*.}-20261001T1000Z-a.md"
	rigWant=1
	[ "$( awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/team-data/AgentsRigKeyRowCount.awk" "$rigContract" )" -ne 0 ] || rigWant=0
	rigRun "$rigKind" "$rigDocsDir/${rigKind#*.}-20261001T1000Z-a.md" ; rigRc=$?
	[ "$rigRc" -eq "$rigWant" ] || { rigKindFaults=$(( rigKindFaults + 1 )) ; rigKindFaultsSeen="$rigKindFaultsSeen $rigKind(rc=$rigRc,want=$rigWant)" ; }
	rigUnread=$(( rigUnread + $( grep -c -F -- 'contract-rule-unread' "$rigTmp/said.out" || : ) ))
done
rigAssert "every contract is read as its own kind: none left out" "$rigKinds" "$( find "$rigOrigin/myx/myx.distro-agents/skillset/magic-team/magic-team/contracts" -maxdepth 1 -name '*-item.*.contract.format.md' | wc -l | LC_ALL=C tr -d ' ' )"
rigAssert "each kind answers a keyless document as its own Keys section says: no kind disagrees$rigKindFaultsSeen" "$rigKindFaults" 0
rigAssert "the reader understands every unmarked rule of every contract: no contract-rule-unread row" "$rigUnread" "0"
rigRun no-such-kind "$rigDocsDir/real.md" ; rigRc=$?
rigAssert "an unknown kind is refused, the kinds built named, the type kinds among them" "$rigRc:$( LC_ALL=C grep -o -E 'board-item[.]task|inbox-item[.]note|audit-item[.]transcript|vault-item[.]verbatim-record' "$rigTmp/said.err" | LC_ALL=C sort -u | LC_ALL=C tr '\n' ' ' )" "1:audit-item.transcript board-item.task inbox-item.note vault-item.verbatim-record "

echo "-- a document that meets its contract passes; a required key absent refuses --"
rigTask task-20261001T1000Z-ok.md
rigRun board-item.task "$rigDocsDir/task-20261001T1000Z-ok.md" ; rigRc=$?
rigAssert "a task that meets its contract: exit 0, no row" "$rigRc:$( rigRules )" "0:"
for rigKey in document-contract type from date owner ; do
	LC_ALL=C grep -v "^$rigKey: " "$rigDocsDir/task-20261001T1000Z-ok.md" > "$rigDocsDir/task-20261001T1000Z-no-$rigKey.md"
	rigRun board-item.task "$rigDocsDir/task-20261001T1000Z-no-$rigKey.md" ; rigRc=$?
	rigAssert "no $rigKey: refuses, the key named" "$rigRc:$( rigRules ):$( grep -c -F -- "the key $rigKey is required and absent" "$rigTmp/said.out" || : )" "1:contract-key:1"
done
sed 's/^owner: .*$/owner: /' "$rigDocsDir/task-20261001T1000Z-ok.md" > "$rigDocsDir/task-20261001T1000Z-empty.md"
rigRun board-item.task "$rigDocsDir/task-20261001T1000Z-empty.md" ; rigRc=$?
rigAssert "a required key with no value is as absent" "$rigRc:$( rigRules ):$( grep -c -F -- 'the key owner is required and empty' "$rigTmp/said.out" || : )" "1:contract-key:1"

echo "-- a value outside its form refuses --"
rigBad(){ ## file name, a frontmatter line replaced, its new line, the rows wanted (rules), the text the row holds
	LC_ALL=C sed "s/^$2: .*\$/$3/" "$rigDocsDir/task-20261001T1000Z-ok.md" > "$rigDocsDir/$1"
	rigRun board-item.task "$rigDocsDir/$1" ; rigRc=$?
	rigAssert "$6" "$rigRc:$( rigRules ):$( grep -c -F -- "$5" "$rigTmp/said.out" || : )" "1:$4:1"
}
rigBad task-20261001T1001Z-a.md date 'date: 2026-10-01' contract-form 'the key date is not a date-time' "a date with no time refuses"
rigBad task-20261001T1002Z-a.md from 'from: two words' contract-form 'the key from is not one member name' "a member that is not one name refuses"
rigBad task-20261001T1003Z-a.md document-contract 'document-contract: board-item.change' contract-form 'is not the literal board-item.task' "a document that names another contract refuses"
rigBad task-20261001T1004Z-a.md type 'type: change' 'contract-form contract-type' 'is not the literal task' "a type that is not the literal refuses, and the file name rule says it too"
rigTask task-20261001T1005Z-a.md 'references: [task-20261001T0900Z-x]'
rigRun board-item.task "$rigDocsDir/task-20261001T1005Z-a.md" ; rigRc=$?
rigAssert "item names in brackets refuse" "$rigRc:$( rigRules ):$( grep -c -F -- 'the key references is not bare item names' "$rigTmp/said.out" || : )" "1:contract-form:1"
rigTask task-20261001T1006Z-a.md 'references: task-20261001T0900Z-x, change-20261001T0901Z-y'
rigRun board-item.task "$rigDocsDir/task-20261001T1006Z-a.md" ; rigRc=$?
rigAssert "bare item names, comma-separated, pass" "$rigRc:$( rigRules )" "0:"
rigTask task-20261001T1007Z-a.md 'archive: yes'
rigRun board-item.task "$rigDocsDir/task-20261001T1007Z-a.md" ; rigRc=$?
rigAssert "a flag that is not the word true refuses" "$rigRc:$( rigRules ):$( grep -c -F -- 'the key archive is not the word true' "$rigTmp/said.out" || : )" "1:contract-form:1"
rigTask task-20261001T1008Z-a.md 'communication-channel-id: slack:C123:1700000000.000100' 'recheck-date: 2026-10-02 09:00 +0300' 'condition: the owner answers' 'review-by: none'
rigRun board-item.task "$rigDocsDir/task-20261001T1008Z-a.md" ; rigRc=$?
rigAssert "channel id, date-time, text and reviewer forms pass" "$rigRc:$( rigRules )" "0:"
rigTask task-20261001T1009Z-a.md 'communication-channel-id: chat:C123'
rigRun board-item.task "$rigDocsDir/task-20261001T1009Z-a.md" ; rigRc=$?
rigAssert "a channel id of no known channel refuses" "$rigRc:$( rigRules )" "1:contract-form"
rigTask task-20261001T1011Z-a.md 'access-control: participants:allow-write:%2Frig%2Fa:keeper-x:20261001T1000Z, participants:allow-read:%2Frig%2Fb:keeper-x:20261001T1000Z, participants:allow-tool:WebFetch:https%3A//rig.example/*:keeper-x:20261001T1000Z'
rigRun board-item.task "$rigDocsDir/task-20261001T1011Z-a.md" ; rigRc=$?
rigAssert "access-control rows of an item (allow-write, allow-read, allow-tool with its tool and target) pass" "$rigRc:$( rigRules )" "0:"
rigTask task-20261001T1012Z-a.md 'access-control: session:Write:%2Frig%2Fa:keeper-x:20261001T1000Z'
rigRun board-item.task "$rigDocsDir/task-20261001T1012Z-a.md" ; rigRc=$?
rigAssert "a set entry in the old shape, session:<tool>:<target>:<granted-by>:<stamp>, is no row and refuses" "$rigRc:$( rigRules ):$( grep -c -F -- 'has a row that is not participants:<verb>:<value>:<granted-by>:<stamp>' "$rigTmp/said.out" || : )" "1:contract-form:1"
rigTask task-20261001T1041Z-a.md 'access-control: participants:allow-write:rig-place:source/rig/**:keeper-x:20261001T1000Z'
rigRun board-item.task "$rigDocsDir/task-20261001T1041Z-a.md" ; rigRc=$?
rigAssert "a write row whose value is a place and a path, with a colon between, passes" "$rigRc:$( rigRules )" "0:"
rigTask task-20261001T1042Z-a.md 'access-control: participants:allow-tool:Bash:rig-place:src/**:keeper-x:20261001T1000Z'
rigRun board-item.task "$rigDocsDir/task-20261001T1042Z-a.md" ; rigRc=$?
rigAssert "a tool row whose target is a place and a path passes" "$rigRc:$( rigRules )" "0:"
rigTask task-20261001T1043Z-a.md 'access-control: participants:allow-write:keeper-x:20261001T1000Z'
rigRun board-item.task "$rigDocsDir/task-20261001T1043Z-a.md" ; rigRc=$?
rigAssert "control: a write row with no value, four fields, still refuses" "$rigRc:$( rigRules )" "1:contract-form"
rigTask task-20261001T1013Z-a.md 'access-control: participants:allow-tool:WebFetch:keeper-x:20261001T1000Z'
rigRun board-item.task "$rigDocsDir/task-20261001T1013Z-a.md" ; rigRc=$?
rigAssert "an allow-tool row with no target refuses" "$rigRc:$( rigRules )" "1:contract-form"
rigTask change-20261001T1010Z-a.md
rigRun board-item.task "$rigDocsDir/change-20261001T1010Z-a.md" ; rigRc=$?
rigAssert "type task in a file named change-: the type word of the file name refuses" "$rigRc:$( rigRules ):$( grep -c -F -- 'is not the type word of the file name change-20261001T1010Z-a.md: task (the file name says change)' "$rigTmp/said.out" || : )" "1:contract-type:1"
rigStdin="$rigDocsDir/change-20261001T1010Z-a.md" rigRun board-item.task --from-stdin ; rigRc=$?
rigAssert "read from stdin there is no file name to hold the type to: it passes" "$rigRc:$( rigRules )" "0:"

echo "-- the planning status value form --"
printf '%s\n' '---' 'document-contract: vault-item.planning' 'type: planning' 'from: keeper-rig' 'date: 2026-12-25 12:00 +0200' 'status: running' '---' '' '# Rig plan' > "$rigDocsDir/planning-20261225T1200Z-a.md"
rigRun vault-item.planning "$rigDocsDir/planning-20261225T1200Z-a.md" ; rigRc=$?
rigAssert "a planning document with a status of its enum passes" "$rigRc:$( rigRules )" "0:"
sed 's/^status: .*$/status: parked/' "$rigDocsDir/planning-20261225T1200Z-a.md" > "$rigDocsDir/planning-20261225T1201Z-b.md"
rigRun vault-item.planning "$rigDocsDir/planning-20261225T1201Z-b.md" ; rigRc=$?
rigAssert "a planning status outside the enum refuses the key" "$rigRc:$( rigRules )" "1:contract-form"

echo "-- said and refusing nothing; a mixed document refuses --"
rigTask task-20261001T1011Z-a.md 'advance-reassess-note-20261001T1011Z: looked again'
rigRun board-item.task "$rigDocsDir/task-20261001T1011Z-a.md" ; rigRc=$?
rigAssert "a key the contract does not name is refused, exit 1" "$rigRc:$( rigRules )" "1:contract-unknown-key"
rigTask task-20261001T1012Z-a.md 'approved-by: magic-coordinator (rig-session, 2026-10-01T10:00:00Z)'
rigRun board-item.task "$rigDocsDir/task-20261001T1012Z-a.md" ; rigRc=$?
rigAssert "approved-by without approved-at is said, exit 0" "$rigRc:$( rigRules )" "0:report-contract-pair"
rigTask task-20261001T1013Z-a.md 'recheck-date: 2026-10-02 09:00 +0300'
rigRun board-item.task "$rigDocsDir/task-20261001T1013Z-a.md" ; rigRc=$?
rigAssert "recheck-date without condition is said, exit 0" "$rigRc:$( rigRules )" "0:report-contract-pair"
printf '%s\n' 'a task with no frontmatter at all' > "$rigDocsDir/task-20261001T1014Z-a.md"
rigRun board-item.task "$rigDocsDir/task-20261001T1014Z-a.md" ; rigRc=$?
rigAssert "a document with no frontmatter block is said, exit 0" "$rigRc:$( rigRules )" "0:report-contract-frontmatter"
printf '%s\n' '---' 'document-contract: board-item.task' 'type: task' 'from: keeper-rig' 'date: 2026-10-01' 'owner: keeper-rig' 'advance-reassess-note: x' '---' '# Task: a matter' > "$rigDocsDir/task-20261001T1015Z-a.md"
rigRun board-item.task "$rigDocsDir/task-20261001T1015Z-a.md" ; rigRc=$?
rigAssert "a refusing fault and an unknown key in one document: both rows, exit 1" "$rigRc:$( rigRules )" "1:contract-form contract-unknown-key"
printf '%s\n' '---' 'document-contract: audit-item.declaration' 'type: declaration' 'topic: output-style text-group declarations' '---' '' '# Declarations: text sent as not message group' '' $'date-time\tkind\tmember\tgroup\tdestination\ttext' $'2026-10-01T10:00:00Z\tdeclaration\tkeeper-rig\tstatus\tslack\tone' $'2026-10-01T10:01:00Z\tdeclaration\tkeeper-rig\tmessage\tslack\ttwo' $'2026-10-01T10:02:00Z\tdeclaration\tkeeper-rig' > "$rigDocsDir/declaration-20261001T0000Z-output-style.md"
rigRun audit-item.declaration "$rigDocsDir/declaration-20261001T0000Z-output-style.md" ; rigRc=$?
rigAssert "an audit table: a short row and a row of the group message are said, exit 0" "$rigRc:$( rigRules ):$( grep -c -F -- 'the row has 3 tab-separated columns, and the contract says 6' "$rigTmp/said.out" || : ):$( grep -c -F -- 'a declaration is never of the group message' "$rigTmp/said.out" || : )" "0:report-contract-body report-contract-body:1:1"
printf '%s\n' '---' 'document-contract: audit-item.snapshot' 'type: snapshot' 'system: jira' 'resource-type: issue' 'resource-id: ABC-2' 'write-op: x' 'captured-by: keeper-rig' 'captured-at: 20261001T100000Z' '---' '' 'as read' > "$rigDocsDir/snapshot-20261001T100000Z-jira-issue-ABC-1.md"
rigRun audit-item.snapshot "$rigDocsDir/snapshot-20261001T100000Z-jira-issue-ABC-1.md" ; rigRc=$?
rigAssert "a snapshot whose file name does not carry what its frontmatter gives is said, exit 0" "$rigRc:$( rigRules )" "0:report-contract-filename"

echo "-- the dependency of an approval, blocked-by; references of an audit item --"
printf '%s\n' '---' 'document-contract: board-item.approval' 'type: approval' 'from: keeper-rig' 'date: 2026-10-01 10:20 +0300' 'owner: keeper-rig' '---' '# Approval: gate' > "$rigDocsDir/approval-20261001T1020Z-a.md"
rigRun board-item.approval "$rigDocsDir/approval-20261001T1020Z-a.md" ; rigRc=$?
rigAssert "an approval with no dependency key passes: blocked-by is the one dependency field and is optional" "$rigRc:$( rigRules )" "0:"
printf '%s\n' '---' 'document-contract: board-item.approval' 'type: approval' 'from: keeper-rig' 'date: 2026-10-01 10:21 +0300' 'owner: keeper-rig' 'blocked-by: task-20261001T1000Z-ok' '---' '# Approval: gate' > "$rigDocsDir/approval-20261001T1021Z-a.md"
rigRun board-item.approval "$rigDocsDir/approval-20261001T1021Z-a.md" ; rigRc=$?
rigAssert "with blocked-by it passes" "$rigRc:$( rigRules )" "0:"
printf '%s\n' '---' 'document-contract: board-item.approval' 'type: approval' 'from: keeper-rig' 'date: 2026-10-01 10:23 +0300' 'owner: keeper-rig' 'blocks: task-20261001T1000Z-ok' '---' '# Approval: gate' > "$rigDocsDir/approval-20261001T1023Z-a.md"
rigRun board-item.approval "$rigDocsDir/approval-20261001T1023Z-a.md" ; rigRc=$?
rigAssert "the old key blocks is no longer named: it is said as unknown and refuses" "$rigRc:$( rigRules )" "1:contract-unknown-key"
printf '%s\n' '---' 'document-contract: audit-item.transcript' 'type: transcript' 'references: task-20261001T1000Z-ok, audit-item-x' '---' '' 'keeper-rig (2026-10-01T10:22:00Z):' '' '> hello' > "$rigDocsDir/transcript-20261001T1022Z-a.md"
rigRun audit-item.transcript "$rigDocsDir/transcript-20261001T1022Z-a.md" ; rigRc=$?
rigAssert "an audit item that names a board item refuses" "$rigRc:$( rigRules ):$( grep -c -F -- 'names a board item: task-20261001T1000Z-ok' "$rigTmp/said.out" || : )" "1:contract-references:1"
printf '%s\n' '---' 'document-contract: audit-item.transcript' 'type: transcript' 'references: investigation-20261001T1000Z-ok' '---' '' 'keeper-rig (2026-10-01T10:24:00Z):' '' '> hello' > "$rigDocsDir/transcript-20261001T1024Z-a.md"
rigRun audit-item.transcript "$rigDocsDir/transcript-20261001T1024Z-a.md" ; rigRc=$?
rigAssert "an audit item that names an investigation refuses too" "$rigRc:$( rigRules ):$( grep -c -F -- 'names a board item: investigation-20261001T1000Z-ok' "$rigTmp/said.out" || : )" "1:contract-references:1"
printf '%s\n' '---' 'document-contract: inbox-item.note' 'type: note' 'from: keeper-rig' 'date: 2026-10-01 10:23 +0300' 'owner: keeper-rig' '---' '# Note: a matter' > "$rigDocsDir/note-20261001T1023Z-a.md"
rigRun inbox-item.note "$rigDocsDir/note-20261001T1023Z-a.md" ; rigRc=$?
rigAssert "an inbox note that meets its contract passes" "$rigRc:$( rigRules )" "0:"
printf '%s\n' '---' 'document-contract: inbox-item.note' 'type: note' 'from: keeper-rig' 'date: 2026-10-01 10:23 +0300' 'owner: keeper-rig' 'source-slack-last-swept-ts: 1798269593.000000' '---' '# Note: a matter' > "$rigDocsDir/note-20261001T1023Z-a.md"
rigRun inbox-item.note "$rigDocsDir/note-20261001T1023Z-a.md" ; rigRc=$?
rigAssert "a key of a named family (source-*-last-swept-ts) is named by the contract" "$rigRc:$( rigRules )" "0:"
printf '%s\n' '---' 'document-contract: inbox-item.note' 'type: note' 'from: keeper-rig' 'date: 2026-10-01 10:23 +0300' 'owner: keeper-rig' 'source--last-swept-ts: 1' 'source-slack-last-swept: 1' '---' '# Note: a matter' > "$rigDocsDir/note-20261001T1023Z-a.md"
rigRun inbox-item.note "$rigDocsDir/note-20261001T1023Z-a.md" ; rigRc=$?
rigAssert "control: a key that is not of the family (nothing between, or another tail) is still refused, both of them" "$rigRc:$( rigRules ):$( grep -c 'contract-unknown-key' "$rigTmp/said.out" )" "1:contract-unknown-key contract-unknown-key:2"

echo "-- a key that stands twice in the frontmatter is refused, naming the key and both lines --"
rigTask task-20261001T1090Z-dup.md 'owner: keeper-other'
rigRun board-item.task "$rigDocsDir/task-20261001T1090Z-dup.md" ; rigRc=$?
rigAssert "the repeated key is refused at the check, once, exit 1" "$rigRc:$( rigRules )" "1:contract-duplicate-key"
rigAssert "the row names the key and both of its lines" "$( grep -c -F -- 'the key owner stands twice in the frontmatter: lines 6 and 7' "$rigTmp/said.out" || : )" "1"
rigTask task-20261001T1091Z-dup.md
rigRun board-item.task "$rigDocsDir/task-20261001T1091Z-dup.md" ; rigRc=$?
rigAssert "control: the same document without the repeat passes" "$rigRc:$( rigRules )" "0:"
printf '%s\n' '---' 'document-contract: board-item.task' 'type: task' 'from: keeper-rig' 'date: 2026-10-01 10:00 +0300' 'owner: keeper-rig' '---' '# Task: a matter' '' 'owner: written in the body' 'owner: twice, in the body' > "$rigDocsDir/task-20261001T1092Z-dup.md"
rigRun board-item.task "$rigDocsDir/task-20261001T1092Z-dup.md" ; rigRc=$?
rigAssert "control: a key repeated in the body is no frontmatter key, so it is not refused" "$rigRc:$( rigRules )" "0:"

echo "-- the one table of dispositions, per rule and site --"
rigTable="$( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" bash -c '
	. "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.DocValidate.decl.include
	for ruleName in contract-key contract-form contract-type contract-references contract-unknown-key contract-pair contract-frontmatter contract-body contract-filename contract-rule-unread contract-name contract-store contract-duplicate-key ; do
		printf "%s=%s/%s " "$ruleName" "$( AgentsToolsDocValidateDisposition "$ruleName" check )" "$( AgentsToolsDocValidateDisposition "$ruleName" write )"
	done' )"
rigAssert "the contract refuses, at both sites; what is only said is said at both" "$rigTable" "contract-key=refuse/refuse contract-form=refuse/refuse contract-type=refuse/refuse contract-references=refuse/refuse contract-unknown-key=refuse/refuse contract-pair=report/report contract-frontmatter=report/report contract-body=report/report contract-filename=report/report contract-rule-unread=report/report contract-name=report/report contract-store=report/report contract-duplicate-key=refuse/refuse "

echo "-- the contract is the rule set --"
mkdir -p "$rigSkills/magic-team/contracts"
sed 's/^| `owner` | required |/| `owner` | optional |/' "$rigOrigin/myx/myx.distro-agents/skillset/magic-team/magic-team/contracts/board-item.task.contract.format.md" > "$rigSkills/magic-team/contracts/board-item.task.contract.format.md"
rigRun board-item.task "$rigDocsDir/task-20261001T1000Z-no-owner.md" ; rigRc=$?
rigAssert "a task with no owner passes where the contract of the skillset root makes owner optional" "$rigRc:$( rigRules )" "0:"
rigSkillsRoot="$rigTmp/none" rigRun board-item.task "$rigDocsDir/task-20261001T1000Z-no-owner.md" ; rigRc=$?
rigAssert "and refuses where it does not" "$rigRc:$( rigRules )" "1:contract-key"

echo "-- the contracts say what the writers enforce --"
rigOwners=0 rigShapes=0
for rigContract in "$rigOrigin/myx/myx.distro-agents/skillset/magic-team/magic-team/contracts"/board-item.*.contract.format.md ; do
	! grep -q -E '^\| `owner` \| required \| (either|tooling) \| `owner-name` \|' "$rigContract" || rigOwners=$(( rigOwners + 1 ))
done
for rigShape in "$rigOrigin/myx/myx.distro-agents"/sh-lib/*/board-item.*.document.format.md ; do
	grep -q -E '^owner: <[^>]*optional' "$rigShape" || rigShapes=$(( rigShapes + 1 ))
done
rigAssert "the owner is required in all 10 board contracts, and no board shape (10 exist) shows it optional" "$rigOwners:$rigShapes" "10:10"
rigAssert "a contract is no longer 'not built yet'" "$( grep -l 'not built yet' "$rigOrigin/myx/myx.distro-agents/skillset/magic-team/magic-team/contracts"/*-item.*.contract.format.md | wc -l | LC_ALL=C tr -d ' ' )" "0"

rigTask task-20261001T1096Z-epic.md 'epic: epic-blueprint-20261102T0000Z-rig'
rigRun board-item.task "$rigDocsDir/task-20261001T1096Z-epic.md" ; rigRc=$?
rigAssert "a task naming its epic: the key is named, and the document passes" "$rigRc:$( rigRules )" "0:"
rigTask task-20261001T1097Z-epic.md 'epic-owner: magic-coordinator'
rigRun board-item.task "$rigDocsDir/task-20261001T1097Z-epic.md" ; rigRc=$?
rigAssert "control: a key no contract names is refused" "$rigRc:$( rigRules )" "1:contract-unknown-key"

echo "-- a pure rule set --"
rigRun board-item.task "$rigDocsDir/task-20261001T1015Z-a.md" ; rigRc=$?
cp "$rigTmp/said.out" "$rigTmp/first.out"
rigRun board-item.task "$rigDocsDir/task-20261001T1015Z-a.md" ; rigRc=$?
rigAssert "the same document gives the same rows" "$( cmp -s "$rigTmp/said.out" "$rigTmp/first.out" && echo same || echo differ )" "same"
rigStdin="$rigDocsDir/task-20261001T1015Z-a.md" rigRun board-item.task --from-stdin ; rigRc=$?
rigAssert "--from-stdin gives the same rules, shown as <stdin>" "$( rigRules ):$( grep -c '^<stdin>:' "$rigTmp/said.out" )" "contract-form contract-unknown-key:2"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ DOC TYPE VALIDATE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'DOC_TYPE_VALIDATE: OK (%d assertions, offline)\n' "$rigPassCount"
