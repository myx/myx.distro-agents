#!/usr/bin/env bash
## Behavioural check on the printed addressee of a post made as a reply in a channel thread.
##   A. An ordinary reply of magic-coordinator under a contact's message addresses the contact and runs the contact check.
##   B. A handback under the same message keeps the address its route gave it, magic-coordinator, never the thread's author.
## Offline: a fake curl of this check's own answers conversations.replies and records the posted body. Nothing leaves the machine.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigTest="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test"
rigFn="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSlackThreadAddresseeCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$rigTmp" 2>/dev/null ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigTmpHome="$rigTmp/home" ; rigScenario="$rigTmp/scenario"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigTmp/bin" "$rigTmpHome" "$rigTmp/skills/magic-team" "$rigScenario" "$rigTmp/data" "$rigWs/.local/agents/members/magic-team" "$rigWs/.local/agents/members/magic-coordinator" "$rigTmp/skills/magic-coordinator" "$rigTmpHome/.agents/magic-team" || { echo "cannot make rig" >&2 ; exit 1 ; }
printf '%s\n' 'magic-team ⚛️ Conclave conclave' 'magic-coordinator 🐭 Magic Vane dispatchr' > "$rigWs/.local/agents/team-members-names.registry"
printf '%s\t%s\n' magic-team "$rigWs/.local/agents/members/magic-team" magic-coordinator "$rigWs/.local/agents/members/magic-coordinator" > "$rigTmpHome/.agents/magic-team/members.registry"
cat > "$rigTmp/bin/curl" <<'STUB'
#!/bin/sh
for a in "$@" ; do case "$a" in https://slack.com/api/*) m="${a#https://slack.com/api/}" ;; esac ; done
printf '%s\n' "$m" >> "$RIG_SCENARIO/calls.log"
case "$m" in
	auth.test) printf '{"ok":true,"url":"https://rig.invalid/","user_id":"URIGBOT01"}\n' ;;
	conversations.replies|conversations.history) printf '{"ok":true,"messages":[{"ts":"1700000000.000911","user":"%s","text":"a rig question about two models"}],"has_more":false}\n' "${RIG_ACTOR:-URIGTLKA01}" ;;
	chat.postMessage)
		p=""
		for a in "$@" ; do [ "$p" != "--data-binary" ] || cat "${a#@}" > "$RIG_SCENARIO/post.body" ; p="$a" ; done
		printf '{"ok":true,"channel":"CRIGTLKB01","ts":"1.000001","message":{"ts":"1.000001","user":"URIGBOT01"}}\n'
	;;
	*) printf '{"ok":true}\n' ;;
esac
STUB
chmod +x "$rigTmp/bin/curl"
[ "$( PATH="$rigTmp/bin:$PATH" command -v curl )" = "$rigTmp/bin/curl" ] || { echo "fake curl not first on PATH" >&2 ; exit 1 ; }
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIGTLKB01\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf -- '---\nname: magic-team\ndescription: rig team\n---\n' > "$rigTmp/skills/magic-team/SKILL.md"
printf -- '---\nname: magic-coordinator\ndescription: rig member\n---\n' > "$rigTmp/skills/magic-coordinator/SKILL.md"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-contacts.include.sh" || exit 1
rigContactSeed "$rigTmp/data" magic-coordinator rig-person URIGTLKA01 - || exit 1
rigPass=0 ; rigFail=0
rigAssert(){ if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 )) ; else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi ; }
rigHeaderSide(){ ## sep, before|after -- the first line of the posted text, the side of sep asked for; the dot dropped; empty where sep is absent
	LC_ALL=C awk -v path=text -v mode=raw -v dialect=slack -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" "$rigScenario/post.body" 2> /dev/null \
		| LC_ALL=C awk -v headSep="$1" -v headSide="$2" '
			{ headLine = substr( $0, 2, length( $0 ) - 2 ) ; sub( /\\n.*/, "", headLine ) ; headAt = index( headLine, headSep )
			  if ( ! headAt ) { headOut = "" ; headDone = 1 ; next ; }
			  if ( headSide == "before" ) { headOut = substr( headLine, 1, headAt - 1 ) ; headDone = 1 ; next ; }
			  headRest = substr( headLine, headAt + length( headSep ) ) ; sub( /\.$/, "", headRest ) ; headOut = headRest ; headDone = 1 ; next ; }
			END { if ( headDone ) { print headOut ; } }'
}
rigNames(){ ## word, [sep] -- whether the addressee text after sep (default the arrow) names it
	rigHeaderSide "${2:-→ }" after | grep -q -F -- "$1" && printf named || printf absent
}
rigNamedCount(){ ## word, side, [sep] -- how many lines of that header side (default the arrow) name it
	rigHeaderSide "${3:-→ }" "$2" | grep -c -F -- "$1" || :
}
rigPost(){ ## name, body, actor account, [extra env: handback]
	: > "$rigScenario/calls.log" ; rm -f "$rigScenario/post.body"
	printf '%s' "$2" | ( cd "$rigWs" && env -i SLACK_BOT_TOKEN=rig-bot-token-TEAM MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmpHome" PATH="$rigTmp/bin:/usr/bin:/bin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_DATA_ROOT="$rigTmp/data" RIG_SCENARIO="$rigScenario" RIG_ACTOR="$3" ${4:+"$4"} \
		bash "$rigFn" --slack-send-message --team-member magic-coordinator "CRIGTLKB01:1700000000.000911" --identity-bot --address-to magic-coordinator --from-stdin ) > "$rigTmp/$1.out" 2>&1
}
rigCount(){ grep -c '^chat.postMessage$' "$rigScenario/calls.log" 2> /dev/null || : ; }
echo "-- A. an ordinary reply of magic-coordinator under a contact's message addresses the contact, and the contact check runs --"
rigPost plain "Round 3 done, the review is next." URIGTLKA01
rigAssert "posted once, addressed to the contact, never to the coordinator" "$( rigCount ):$( rigNames URIGTLKA01 ):$( rigNames magic-coordinator )" "1:named:absent"
rigAssert "control: the text before the arrow names magic-coordinator once, so the split reads the sender side too" "$( rigNamedCount magic-coordinator before )" "1"
rigAssert "control, broken split: a separator the line does not hold reads empty on both sides, so neither assertion can pass on it" "$( rigNamedCount magic-coordinator before "=> " ):$( rigNames magic-coordinator "=> " ):$( rigNamedCount magic-coordinator after "=> " )" "0:absent:0"
rigPost stranger "Round 4 done, the sweep is next." USTRANGER01
rigAssert "the same reply under an account no record holds is refused by the contact check" "$( rigCount ):$( grep -c 'not a known contact' "$rigTmp/stranger.out" )" "0:1"
echo "-- B. a handback under the same message keeps the address its route gave it --"
rigPost handback "# rig handback body" URIGTLKA01 MDAT_SEND_HANDBACK=true
rigAssert "the handback landed once, addressed to magic-coordinator, never to the contact" "$( rigCount ):$( rigNames magic-coordinator ):$( rigNames URIGTLKA01 )" "1:named:absent"
rigPost handback-stranger "# rig handback body" USTRANGER01 MDAT_SEND_HANDBACK=true
rigAssert "a handback under an account no record holds still lands, addressed to magic-coordinator" "$( rigCount ):$( rigNames magic-coordinator ):$( rigNames USTRANGER01 )" "1:named:absent"
if [ "$rigFail" -ne 0 ] ; then echo "⛔ SLACK THREAD ADDRESSEE CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1 ; fi
printf 'SLACK_THREAD_ADDRESSEE: OK (%d assertions, offline, rig tree only)\n' "$rigPass"
