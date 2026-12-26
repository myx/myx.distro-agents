#!/usr/bin/env bash
## Behavioural check on the contract gate of the contacts store: every record the store writes is asked of its contract on save
## (AgentsToolsContactsRecordWriteFile, sh-lib/contacts/AgentsTools.ContactsRecord.decl.include, through AgentsToolsDocValidateGate), run rather than
## read, in a team rig built here. The kind comes from the function that prints the record: person, organisation, product, rig-client. Held:
##   1. A RECORD THE WRITER MAKES in the ordinary way is written, and says no fault
##   2. A FAULT THE WRITE INTRODUCES THAT REFUSES (a tier that is none of the five words) stops the write: rc 1, the record is not made, and the
##      error names the kind `contact-item.person`
##   3. A RECORD THAT EXISTS stays as it was when a bad rewrite is refused
##   4. A KEY THE CONTRACT DOES NOT NAME is refused and the record is not made; A FAULT THAT ONLY REPORTS (a contract rule the reader does not
##      know) is said as a warning, and the record is written
##   5. A WRITER THAT NAMES NO KIND (a function that is none of the four) writes as before
## No network. Only the rig's own tree is written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigPackage="${rigHere%/sh-lib}"
rigContacts="$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigContacts" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigContacts"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsContactsContractGateCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/temp" "$rigWs/.local/.agents" "$rigWs/.local/agents" "$rigHome" "$rigData"
rigAcct="$( id -un 2> /dev/null )" || rigAcct="unknown"
rigAcct="$( printf '%s' "$rigAcct" | LC_ALL=C tr -s ' \t\r\n' '_' )"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$rigAcct" > "$rigWs/.local/.agents/magic-team.agent.env"
mkdir -p "$rigWs/.local/agents/members/keeper-x"
printf -- '---\nname: keeper-x\ndescription: rig member\n---\n' > "$rigWs/.local/agents/members/keeper-x/SKILL.md"
printf 'rig\n' > "$rigWs/.local/agents/members/keeper-x/keeper-x.basic.md"
rigRc=0
rigEnv(){ ## words -- the call, as a clean child of the rig, its rc in rigRc, its output in out and err
	rigRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" || rigRc=$?
}
## One call of the record writer itself, with the fields of the record set by the words `name=value`: the person text function prints them.
rigWrite(){ ## text function, file, name=value...
	local writeFunction="$1" writeFile="$2"
	shift 2
	rigEnv bash -c '
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsRecord.decl.include" || exit 9
		AgentsToolsContactsRecord rig-op || exit 9
		RigOtherText(){ printf "%s\n" "---" "type: other" "---" "# other" ; }
		fn="$1" ; file="$2" ; shift 2
		for pair in "$@" ; do eval "${pair%%=*}=\${pair#*=}" ; done
		crLog="" ; crExtra=${crExtra:-}
		AgentsToolsContactsRecordWriteFile rig-op "$contactsPersons/$file" "$fn"' rig "$writeFunction" "$writeFile" "$@"
}
rigRecord="$rigData/contacts/persons"

echo "-- 1. the ordinary write --"
rigEnv bash "$rigContacts" --collect-contact --id ada --name Ada --email ada@example.org --reached-by keeper-x
rigAssert "a contact collected in the ordinary way is written, rc 0, and no contract fault is said" "$rigRc $( [ -f "$rigRecord/ada.md" ] && printf written ) $( LC_ALL=C grep -c -E 'contact-item\.person|contract-' "$rigTmp/err" || : )" "0 written 0"

echo "-- 2. a fault that refuses --"
rigWrite AgentsToolsContactsRecordPersonText zed.md crId=zed crName=Zed crTier=tier-bogus
rigAssert "a tier that is none of the five words stops the write: rc 1, no record" "$rigRc $( [ -f "$rigRecord/zed.md" ] && printf written || printf none )" "1 none"
rigAssert "the error names the contract kind" "$( LC_ALL=C grep -c 'contact-item.person' "$rigTmp/err" || : )" "1"
rigAssert "and no stray file is left in the folder" "$( ls -A "$rigRecord" | LC_ALL=C grep -c -v -E '^(ada|zed)\.md$' || : )" "0"

echo "-- 3. an existing record stays --"
rigBefore="$( cat "$rigRecord/ada.md" )"
rigWrite AgentsToolsContactsRecordPersonText ada.md crId=ada crName=Ada crTier=tier-bogus
rigAssert "a bad rewrite is refused and the record is as it was" "$rigRc $( [ "$( cat "$rigRecord/ada.md" )" = "$rigBefore" ] && printf same || printf changed )" "1 same"

echo "-- 4. an unknown key refuses, a fault that only reports --"
rigWrite AgentsToolsContactsRecordPersonText cid.md crId=cid crName=Cid $'crExtra=mystery-key: 1\n'
rigAssert "a key the contract does not name stops the write and is named: rc 1, no record" "$rigRc $( [ -f "$rigRecord/cid.md" ] && printf written || printf none ) $( grep -c 'ERROR.*nothing was written.*mystery-key' "$rigTmp/err" || : )" "1 none 1"
## The team's own contract wins over the package's: a copy with one rule the reader does not know.
mkdir -p "$rigWs/.local/agents/members/magic-team/contracts"
printf -- '---\nname: magic-team\ndescription: rig team\n---\n' > "$rigWs/.local/agents/members/magic-team/SKILL.md"
printf 'rig\n' > "$rigWs/.local/agents/members/magic-team/magic-team.basic.md"
{ cat "$rigPackage/skillset/magic-team/magic-team/contracts/contact-item.person.contract.format.md" ; printf -- '- A rule of the rig that no reader knows.\n' ; } > "$rigWs/.local/agents/members/magic-team/contracts/contact-item.person.contract.format.md"
rigWrite AgentsToolsContactsRecordPersonText bob.md crId=bob crName=Bob
rigAssert "a fault that only reports (a rule the reader does not know) is said as a warning, and the record is written" "$rigRc $( [ -f "$rigRecord/bob.md" ] && printf written ) $( grep -c 'WARNING.*contract-rule-unread' "$rigTmp/err" || : )" "0 written 1"

echo "-- 5. a writer that names no kind --"
rigWrite RigOtherText other.md crId=other
rigAssert "a function that is none of the four writes as before: rc 0, written, nothing said" "$rigRc $( [ -f "$rigRecord/other.md" ] && printf written ) $( LC_ALL=C grep -c -E 'contract|WARNING' "$rigTmp/err" || : )" "0 written 0"

printf '\nTOTAL: %d passed, %d failed\n' "$rigPasses" "$rigFails"
[ "$rigFails" = 0 ]
