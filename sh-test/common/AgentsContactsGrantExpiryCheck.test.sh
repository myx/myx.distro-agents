#!/usr/bin/env bash
## Behavioural check on the expiry of a contact's standing grant (C2 of the authority growth plan), run rather than read, in a team rig built here: a workspace, a team
## data root, a fake curl, two members and a contact made by the contacts operations. A standing grant is an entry of the `allows:` of the contact's record; given with
## `--seconds <n>` the entry carries a sixth field, the UTC stamp where it ends. Held:
##   1. GIVEN WITH --seconds: `--allow-contact ... --kind contact --seconds <n>` writes the end stamp <n> seconds ahead; one given without it carries none (the control)
##   2. HELD WHILE LIVE, NOT AFTER: the holds walk and `--contact-access` hold a live grant, and an ended one is not held and not listed as held; a grant with no end stays held
##   3. A DAMAGED END IS NOT HELD: a hand-edited entry whose end is no stamp counts for nothing, and the same entry with a stamp in the future is held (control)
##   4. THE LIST SAYS WHERE IT ENDS: `--list-permissions --contact` has the end stamp in its last column for an expiring grant, `none` for the others, an ended grant included
##   5. EXTEND: `--extend-contact-grant <id> --tool <t> --target <x> --seconds <n>` moves the end of the entry to <n> seconds from now, an ended one back to held; the other
##      entries stay, and the dated log of the record says it
##   6. EXTEND REFUSALS: a contact not recorded, a tool and target no entry holds, a grant with no end, a missing or bad option, an option it does not know: rc 1, the record as it was
##   6b. WHO MAY EXTEND: the console and magic-coordinator; any other member is refused, rc 1, the record as it was
##   7. --allow-contact REFUSALS: a bad --seconds, and --seconds for a session grant, are refused and grant nothing
##   8. THE HELP: the syntax line of each of the two operations names the option
## No network. Only the rig's own tree is written.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
LC_COLLATE=C ; export LC_COLLATE
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigContacts="$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh"
rigChain="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigGrants="$rigPackage/sh-scripts/DistroAgentsGrants.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigContacts" ] && [ -f "$rigChain" ] && [ -f "$rigGrants" ] || rigRefuse "the tools are not at the origin this workspace resolves: $rigPackage/sh-scripts"
[ -f "$rigPackage/sh-test/check-fixtures/change-approval.curl.stub.sh" ] || rigRefuse "the fake curl fixture is missing from the package"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsContactsGrantExpiryCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/temp" "$rigWs/.local/.agents" "$rigHome" "$rigData" "$rigTmp/bin"
cp "$rigPackage/sh-test/check-fixtures/change-approval.curl.stub.sh" "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl"
: > "$rigTmp/curl.log"
printf 'SLACK_BOT_TOKEN=rig-bot-TEAM\nSLACK_CHANNEL_HUMAN_OWNER=UHUMAN001\n' > "$rigWs/.local/.agents/magic-team.agent.env"
for rigMember in client-nrt keeper-x magic-coordinator ; do
	printf 'SLACK_USER_TOKEN=rig-user-%s\nSLACK_BOT_TOKEN=rig-bot-%s\n' "$rigMember" "$rigMember" > "$rigWs/.local/.agents/$rigMember.agent.env"
	mkdir -p "$rigWs/.local/agents/members/$rigMember"
	printf -- '---\nmaintainers: rig\n---\nrig\n' > "$rigWs/.local/agents/members/$rigMember/$rigMember.basic.md"
	printf '# armed\n' > "$rigWs/.local/agents/members/$rigMember/$rigMember.armed.md"
	printf -- '---\nname: %s\n---\n# %s\n' "$rigMember" "$rigMember" > "$rigWs/.local/agents/members/$rigMember/SKILL.md"
done
rigAs="" rigSid="" rigRc=0 rigRcs=""
rigOp(){ ## result prefix, the script, its words... -- rc in rigRc
	local opOut="$1" opScript="$2" ; shift 2
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigTmp/bin:$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" RIG_CURL_LOG="$rigTmp/curl.log" \
		${rigAs:+MDAT_SPAWN_AGENT="$rigAs"} ${rigSid:+MDAT_SPAWN_SESSION_ID="$rigSid"} bash "$opScript" "$@" ) > "$opOut.out" 2> "$opOut.err" < /dev/null
	rigRc=$?
}
rigTool(){ ## result prefix, the contacts tool's words... -- rc in rigRc
	local toolOut="$1" ; shift
	rigOp "$toolOut" "$rigContacts" "$@"
}
rigNo(){ ## result prefix, the contacts tool's words... -- the call's rc is added to rigRcs
	local noOut="$1" ; shift
	rigOp "$noOut" "$rigContacts" "$@"
	rigRcs="$rigRcs$rigRc"
}
rigHas(){ ## fixed text, file -- how many lines of the file hold it
	grep -c -F -- "$1" "$2" || :
}
rigKey(){ ## file, key
	LC_ALL=C awk -v wantText="$2: " 'NR == 1 { if ( $0 != "---" ) exit ; next ; } $0 == "---" { exit ; } index( $0, wantText ) == 1 { print substr( $0, length( wantText ) + 1 ) ; exit ; }' "$1" 2> /dev/null
}
rigEntry(){ ## target -- the allows: entry of the contact for SendMessage and that target
	rigKey "$rigPerson/alice-two.md" allows | LC_ALL=C tr ',' '\n' | grep -F -- "contact:SendMessage:$1:" || :
}
rigStampAt(){ ## epoch seconds -- the UTC stamp of it
	date -u -r "$1" +%Y%m%dT%H%M%SZ 2> /dev/null || date -u -d "@$1" +%Y%m%dT%H%M%SZ
}
rigHeld(){ ## target -- the holds walk's answer for the contact and SendMessage on that target
	rigOp "$rigTmp/held" "$rigChain" --intern-op-permission-holds contact:alice-two SendMessage "$1"
	LC_ALL=C grep -E '^(HOLDS|NOT-HOLDS)' "$rigTmp/held.out" | sed -n 1p
}
rigGive(){ ## target, the words after --kind contact... -- the refusal asked as client-nrt in session sess-e, then given; rc in rigRc
	local giveTarget="$1" giveRefusal
	shift
	rigAs=client-nrt rigSid=sess-e
	rigTool "$rigTmp/esc" --escalate-contact alice-two --tool SendMessage --target "$giveTarget" --asked "Alice Two wants a note in $giveTarget."
	giveRefusal="$( sed -n 's/^REFUSAL-ID: //p' "$rigTmp/esc.out" )"
	[ -n "$giveRefusal" ] || rigRefuse "no refusal was recorded for $giveTarget: $( cat "$rigTmp/esc.err" )"
	rigTool "$rigTmp/give" --allow-contact alice-two --session-id sess-e --refusal-id "$giveRefusal" --kind contact "$@"
	rigAs="" rigSid=""
}
rigPerson="$rigData/contacts/persons"
rigBegin=$( date +%s )

rigAs=client-nrt
rigTool "$rigTmp/c1" --collect-contact --id alice-two --name "Alice Two" --email alice-two@nrt.example
rigAs=""
[ -f "$rigPerson/alice-two.md" ] || rigRefuse "the contact of the rig could not be recorded: $( cat "$rigTmp/c1.err" )"

echo "-- 1. given with --seconds --"
rigNow=$( date +%s )
rigGive rig-room --seconds 3600
rigAssert "--allow-contact --seconds: granted, rc 0" "$rigRc $( LC_ALL=C sed 's/refusal-[0-9a-f-]*/<ref>/' "$rigTmp/give.out" )" "0 GRANT: contact <ref>"
rigEnds="$( rigEntry rig-room | LC_ALL=C awk -F: '{ print $6 ; }' )"
rigAssert "the entry carries an end stamp, six fields, ending between 3590 and 3700 seconds ahead" "$( rigEntry rig-room | LC_ALL=C awk -F: '{ print NF ; }' ) $( [[ "$rigEnds" > "$( rigStampAt $(( rigNow + 3590 )) )" && "$rigEnds" < "$( rigStampAt $(( rigNow + 3700 )) )" ]] && printf in-range || printf 'out:%s' "$rigEnds" )" "6 in-range"
rigGive rig-lobby
rigAssert "control: a grant given without --seconds carries no end, five fields" "$rigRc $( rigEntry rig-lobby | LC_ALL=C awk -F: '{ print NF ; }' )" "0 5"
rigGive rig-brief --seconds 1
rigAssert "a grant for one second is written, rc 0" "$rigRc" "0"

echo "-- 2. held while live, not after --"
rigAssert "a live grant is held by the holds walk" "$( rigHeld rig-room )" "HOLDS contact alice-two"
rigTool "$rigTmp/a1" --contact-access alice-two --tool SendMessage --target rig-room
rigAssert "and --contact-access says GRANT" "$rigRc $( cat "$rigTmp/a1.out" )" "0 GRANT: contact alice-two"
sleep 3
rigAssert "a grant that ended is not held" "$( rigHeld rig-brief )" "NOT-HOLDS"
rigTool "$rigTmp/a2" --contact-access alice-two --tool SendMessage --target rig-brief
rigAssert "--contact-access says NO-GRANT for it" "$rigRc $( cat "$rigTmp/a2.out" )" "1 NO-GRANT: contact:alice-two SendMessage rig-brief"
rigAssert "control: a grant with no end is still held" "$( rigHeld rig-lobby )" "HOLDS contact alice-two"
rigTool "$rigTmp/a3" --contact-access alice-two
rigAssert "what the contact holds standing lists the live ones and not the ended one" "$rigRc $( LC_ALL=C cut -f1,2,3 "$rigTmp/a3.out" | LC_ALL=C tr '\t' '|' | LC_ALL=C tr '\n' ' ' )" "0 ALLOW|SendMessage|rig-room ALLOW|SendMessage|rig-lobby "

echo "-- 3. a damaged end is not held --"
LC_ALL=C awk '$0 ~ /^allows: / { print $0 ",contact:SendMessage:rig-junk:client-nrt:20261223T000000Z:soon,contact:SendMessage:rig-future:client-nrt:20261223T000000Z:20991231T000000Z" ; next ; } { print ; }' "$rigPerson/alice-two.md" > "$rigTmp/alice.forged" && cp "$rigTmp/alice.forged" "$rigPerson/alice-two.md"
rigAssert "an end that is no stamp is not held" "$( rigHeld rig-junk )" "NOT-HOLDS"
rigAssert "control: the same entry with a stamp in the future is held" "$( rigHeld rig-future )" "HOLDS contact alice-two"

echo "-- 4. the list --"
rigOp "$rigTmp/l1" "$rigGrants" --list-permissions --contact alice-two
rigAssert "the last column is the end stamp for an expiring grant, an ended one included, and none for the others" "$rigRc $( LC_ALL=C grep -v '^SystemContext:' "$rigTmp/l1.out" | LC_ALL=C awk -F'\t' '$3 == "rig-room" || $3 == "rig-lobby" || $3 == "rig-brief" || $3 == "rig-future" { printf "%s=%s ", $3, ( $6 ~ /^[0-9]+T[0-9]+Z$/ ? "stamp" : $6 ) ; }' )" "0 rig-room=stamp rig-lobby=none rig-brief=stamp rig-future=stamp "

echo "-- 5. extend --"
rigBefore="$( rigEntry rig-lobby )"
rigNow=$( date +%s )
rigTool "$rigTmp/x1" --extend-contact-grant alice-two --tool SendMessage --target rig-brief --seconds 7200
rigAssert "extend an ended grant: rc 0, said so" "$rigRc $( LC_ALL=C grep -c '^EXTENDED: contact:alice-two SendMessage rig-brief' "$rigTmp/x1.out" )" "0 1"
rigEnds="$( rigEntry rig-brief | LC_ALL=C awk -F: '{ print $6 ; }' )"
rigAssert "its end is now 7190 to 7300 seconds ahead" "$( [[ "$rigEnds" > "$( rigStampAt $(( rigNow + 7190 )) )" && "$rigEnds" < "$( rigStampAt $(( rigNow + 7300 )) )" ]] && printf in-range || printf 'out:%s' "$rigEnds" )" "in-range"
rigAssert "the grant is held again" "$( rigHeld rig-brief )" "HOLDS contact alice-two"
rigAssert "the entry with no end is as it was" "$( rigEntry rig-lobby )" "$rigBefore"
rigAssert "the dated log of the record says it" "$( LC_ALL=C grep -c -E -- '-- .* -- extended: SendMessage rig-brief until [0-9]{8}T[0-9]{6}Z \(standing\)$' "$rigPerson/alice-two.md" || : )" "1"
rigTool "$rigTmp/x2" --extend-contact-grant alice-two --tool SendMessage --target rig-room --seconds 20000
rigEnds="$( rigEntry rig-room | LC_ALL=C awk -F: '{ print $6 ; }' )"
rigAssert "extend a live grant: the end moves to 20000 seconds from now, past the 3600 it had" "$rigRc $( [[ "$rigEnds" > "$( rigStampAt $(( rigNow + 19990 )) )" ]] && printf later || printf 'not:%s' "$rigEnds" )" "0 later"

echo "-- 6. extend refusals --"
rigBefore="$( cat "$rigPerson/alice-two.md" )"
rigNo "$rigTmp/y1" --extend-contact-grant nobody-at-all --tool SendMessage --target rig-room --seconds 60
rigNo "$rigTmp/y2" --extend-contact-grant alice-two --tool SendMessage --target rig-none --seconds 60
rigNo "$rigTmp/y3" --extend-contact-grant alice-two --tool SendMessage --target rig-lobby --seconds 60
rigNo "$rigTmp/y4" --extend-contact-grant alice-two --tool SendMessage --target rig-room
rigNo "$rigTmp/y5" --extend-contact-grant alice-two --tool SendMessage --seconds 60
rigNo "$rigTmp/y6" --extend-contact-grant alice-two --target rig-room --seconds 60
rigNo "$rigTmp/y7" --extend-contact-grant alice-two --tool SendMessage --target rig-room --seconds 0
rigNo "$rigTmp/y8" --extend-contact-grant alice-two --tool SendMessage --target rig-room --seconds soon
rigNo "$rigTmp/y9" --extend-contact-grant alice-two --tool SendMessage --target rig-room --seconds 12345678901
rigNo "$rigTmp/y10" --extend-contact-grant alice-two --tool SendMessage --target rig-room --seconds 60 --soon
rigNo "$rigTmp/y11" --extend-contact-grant
rigAssert "a contact not recorded: said so" "$( grep -c 'no contact nobody-at-all is recorded' "$rigTmp/y1.err" )" "1"
rigAssert "a tool and target no entry holds: said so" "$( grep -c 'holds no standing grant for SendMessage rig-none' "$rigTmp/y2.err" )" "1"
rigAssert "a grant with no end has nothing to extend: said so" "$( grep -c 'has no end' "$rigTmp/y3.err" )" "1"
rigAssert "--seconds missing, --target missing, --tool missing: each says what is needed" "$( grep -c -- '--tool, --target and --seconds are needed' "$rigTmp/y4.err" ) $( grep -c -- '--tool, --target and --seconds are needed' "$rigTmp/y5.err" ) $( grep -c -- '--tool, --target and --seconds are needed' "$rigTmp/y6.err" )" "1 1 1"
rigAssert "--seconds of 0, of a word, of more than nine digits: each refused" "$( grep -c -- '--seconds is a whole number' "$rigTmp/y7.err" ) $( grep -c -- '--seconds is a whole number' "$rigTmp/y8.err" ) $( grep -c -- '--seconds is a whole number' "$rigTmp/y9.err" )" "1 1 1"
rigAssert "an option it does not know, and no id: refused" "$( grep -c 'unknown option: --soon' "$rigTmp/y10.err" ) $( grep -c 'syntax is' "$rigTmp/y11.err" )" "1 1"
rigAssert "every one of the eleven ended rc 1, and the record is as it was" "$rigRcs $( [ "$( cat "$rigPerson/alice-two.md" )" = "$rigBefore" ] && printf same || printf changed )" "11111111111 same"

echo "-- 6b. who may extend --"
rigBefore="$( cat "$rigPerson/alice-two.md" )"
rigAs=keeper-x
rigTool "$rigTmp/z1" --extend-contact-grant alice-two --tool SendMessage --target rig-room --seconds 60
rigAs=""
rigAssert "a member that is not magic-coordinator may not extend: rc 1, said so, the record as it was" "$rigRc $( grep -c "the console's and magic-coordinator's to extend" "$rigTmp/z1.err" ) $( [ "$( cat "$rigPerson/alice-two.md" )" = "$rigBefore" ] && printf same || printf changed )" "1 1 same"
rigAs=magic-coordinator
rigTool "$rigTmp/z2" --extend-contact-grant alice-two --tool SendMessage --target rig-room --seconds 60
rigAs=""
rigAssert "magic-coordinator may extend: rc 0, said so" "$rigRc $( rigHas 'EXTENDED: contact:alice-two SendMessage rig-room' "$rigTmp/z2.out" )" "0 1"

echo "-- 7. --allow-contact refusals --"
rigBefore="$( rigKey "$rigPerson/alice-two.md" allows )"
rigRcs=""
rigGive rig-bad1 --seconds 0 ; rigRcs="$rigRcs$rigRc" ; rigBadOne="$( grep -c -- '--seconds is a whole number' "$rigTmp/give.err" )"
rigGive rig-bad2 --seconds soon ; rigRcs="$rigRcs$rigRc" ; rigBadTwo="$( grep -c -- '--seconds is a whole number' "$rigTmp/give.err" )"
rigGive rig-bad3 --seconds 12345678901 ; rigRcs="$rigRcs$rigRc" ; rigBadThree="$( grep -c -- '--seconds is a whole number' "$rigTmp/give.err" )"
rigGive rig-bad4 --seconds ; rigRcs="$rigRcs$rigRc" ; rigBadFour="$( grep -c -- 'takes a value' "$rigTmp/give.err" )"
rigAs=client-nrt rigSid=sess-e
rigTool "$rigTmp/esc2" --escalate-contact alice-two --tool SendMessage --target rig-sess --asked "Alice Two wants a note in rig-sess."
rigRefSess="$( sed -n 's/^REFUSAL-ID: //p' "$rigTmp/esc2.out" )"
rigTool "$rigTmp/s1" --allow-contact alice-two --session-id sess-e --refusal-id "$rigRefSess" --kind session --seconds 60
rigRcs="$rigRcs$rigRc"
rigAs="" rigSid=""
rigAssert "--seconds of 0, a word, ten digits, no value: each refused, rc 1, with its own words" "$rigBadOne $rigBadTwo $rigBadThree $rigBadFour" "1 1 1 1"
rigAssert "--seconds with --kind session: refused, rc 1 (five refusals in all)" "$( grep -c -- '--seconds is for --kind contact' "$rigTmp/s1.err" ) $rigRcs" "1 11111"
rigAssert "nothing was granted: no entry for any of those targets, and the allows: of the record is as it was" "$( rigKey "$rigPerson/alice-two.md" allows | LC_ALL=C tr ',' '\n' | grep -c -E 'rig-bad|rig-sess' || : ) $( [ "$( rigKey "$rigPerson/alice-two.md" allows )" = "$rigBefore" ] && printf same || printf changed )" "0 same"

echo "-- 8. the help --"
rigTool "$rigTmp/h1" --help-syntax --extend-contact-grant
rigTool "$rigTmp/h2" --help-syntax --allow-contact
rigAssert "each syntax line names its option" "$( rigHas '--extend-contact-grant [--team-member <team-member>] <id> --tool <tool> --target <target> --seconds <n>' "$rigTmp/h1.err" ) $( rigHas '--allow-contact [--team-member <team-member>] <id> --session-id <id> --refusal-id <id> --kind session|contact [--seconds <n>]' "$rigTmp/h2.err" )" "1 1"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ CONTACTS GRANT EXPIRY CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'CONTACTS_GRANT_EXPIRY: OK (%d assertions, offline, rig tree only, %d seconds)\n' "$rigPasses" "$(( $( date +%s ) - rigBegin ))"
