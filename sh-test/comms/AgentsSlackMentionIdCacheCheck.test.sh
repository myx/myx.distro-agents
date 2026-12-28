#!/usr/bin/env bash
## Behavioural check on the Slack mention-id cache ($MMDAPP/.local/agents/cache/slack-identities.cache, AgentsTools.SlackIdentities.decl.include), run rather than
## read, against a scenario workspace built here. A row is member=id and, once completed, member=id=handle=real name=
## display name=workspace domain, the account columns coming from one read-only users.info call. Holds: a fresh
## resolution writes the full row after exactly auth.test and users.info, with "=" and a backslash stripped from a value;
## an old member=id row is read unchanged and completed by exactly one users.info call, once; a member=- row gets no
## call; a users.info that answers ok:false leaves a complete row of "-" and is not asked again; the human-owner row is
## completed under the persona member's token; a client-* member's row is its account in the other organisation, read
## and completed on the client side only (MDAT_COMMS_SIDE=client), and on our own side it has no id and makes no call;
## the old reader, `awk -F= '$1 == memberName { idValue = $2 ; }'`, gives the id on
## every row shape and the file stays mode 600; the find-by-name function reads the cache and nothing else. A fake `curl`
## first on PATH answers auth.test and a stubbed users.info. Offline by construction; no real Slack call.
## The id reader (AgentsToolsSlackIdentitiesSlackIdentityId) answers the human-owner from SLACK_CHANNEL_HUMAN_OWNER where the cache gives no id, and only then reads the
## settings; so with an empty cache the reader of reactions (AgentsToolsSlackReactionSignals, sh-lib/slack/AgentsTools.SlackSenderMark.decl.include) still knows the owner.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSlackMentionIdCacheCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigData="$rigTmp/data" ; rigHome="$rigTmp/home"
mkdir -p "$rigTmp/bin" "$rigHome"
cp "$rigTest/check-fixtures/slack-mention-id-cache-check.curl.stub.sh" "$rigTmp/bin/curl" \
	|| rigRefuse "the fake curl fixture is missing from the package: $rigTest/check-fixtures/slack-mention-id-cache-check.curl.stub.sh"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check would issue real requests"

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}

rigCache="$rigWs/.local/agents/cache/slack-identities.cache"
rigIdle="4294967295 0"
rigDomain="rig.example"
rigWorld(){ ## -- a fresh workspace: tokens for three members, the human-owner id, the team domain, an empty cache
	rm -rf "$rigWs" "$rigData"
	mkdir -p "$rigWs/.local/.agents" "$rigTmp/skills"
	printf 'SLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_WORKSPACE_DOMAIN=%s\n' "$rigDomain" > "$rigWs/.local/.agents/magic-team.agent.env"
	printf 'SLACK_USER_TOKEN=rig-user-token-COORD\n' > "$rigWs/.local/.agents/magic-coordinator.agent.env"
	printf 'SLACK_USER_TOKEN=rig-user-token-MVANE\n' > "$rigWs/.local/.agents/keeper-myx.agent.env"
	printf 'CLIENT_SLACK_USER_TOKEN=rig-user-token-OTHER\n' > "$rigWs/.local/.agents/client-x.agent.env"
	printf '{"ok":true,"user":{"name":"mvane","real_name":"Magic \\"Vane\\" a=b","profile":{"display_name":"Magic V"}}}\n' > "$rigTmp/users-info.json"
	rm -f "$rigTmp/users-info-fail"
	: > "$rigTmp/calls"
}
rigCacheWrite(){ ## rows... -- the cache holding the idle lock generation and these rows
	mkdir -p "${rigCache%/*}" || exit 1
	{ printf '%s\n' "$rigIdle" ; printf '%s\n' "$@" ; } > "$rigCache"
	chmod 600 "$rigCache"
}
## rigSide adds to a call's environment: the side of the call, where a row is a client-* member's.
rigSide=()
rigCall(){ ## function and arguments... -- one cache function in a fresh shell over the real tooling; its stdout in $rigTmp/fn.out
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" RIG_SCENARIO="$rigTmp" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_DATA_ROOT="$rigData" RIG_TOOL="$rigTool" ${rigSide[@]+"${rigSide[@]}"} \
		bash -c '
			. "$RIG_TOOL"
			MDSC_CMD=rig
			rigArgs=( "$@" )
			. "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.SlackIdentities.decl.include
			. "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.SlackIdentitiesCommsSlackMentionUserId.decl.include
			"${rigArgs[@]}"
		' rig "$@" ) > "$rigTmp/fn.out" 2> "$rigTmp/fn.err" < /dev/null
}
rigCalls(){ ## -- the Slack calls made since the world was built, one per line, method and token
	LC_ALL=C tr '\n' '|' < "$rigTmp/calls"
}
rigRows(){ ## -- the cache rows after the header, joined
	tail -n +2 "$rigCache" | LC_ALL=C tr '\n' '|'
}
rigMode(){ ## path
	LC_ALL=C ls -l "$1" | LC_ALL=C awk '{ print substr($1, 1, 10) ; }'
}
rigOldReader(){ ## member -- the id-only reader of the cache
	awk -F= -v memberName="$1" '$1 == memberName { idValue = $2 ; } END { print idValue ; }' "$rigCache"
}

rigWorld
rigCall AgentsToolsSlackIdentitiesCommsSlackMentionUserId keeper-myx
[ "$( cat "$rigTmp/fn.out" )" = "URIGMVANE" ] || rigRefuse "the cache function did not answer through this rig: $( LC_ALL=C grep -v '^SystemContext\|^AgentsContext' "$rigTmp/fn.err" | head -2 | LC_ALL=C tr '\n' ' ' )"

echo "-- 1. a fresh resolution writes the full row --"
rigWorld
rigCall AgentsToolsSlackIdentitiesCommsSlackMentionUserId keeper-myx
rigAssert "the id is answered"                                           "$( cat "$rigTmp/fn.out" )" URIGMVANE
rigAssert "exactly auth.test, then users.info, both under the member's token" "$( rigCalls )" "auth.test rig-user-token-MVANE|users.info rig-user-token-MVANE|"
rigAssert "the row has the id, handle, real name, display name and domain; = and a backslash are stripped" "$( rigRows )" "keeper-myx=URIGMVANE=mvane=Magic \"Vane\" ab=Magic V=$rigDomain|"
rigAssert "the cache stays mode 600"                                     "$( rigMode "$rigCache" )" "-rw-------"
rigCall AgentsToolsSlackIdentitiesCommsSlackMentionUserId keeper-myx
rigAssert "control: a second read answers from the cache, no further call" "$( cat "$rigTmp/fn.out" ) $( rigCalls )" "URIGMVANE auth.test rig-user-token-MVANE|users.info rig-user-token-MVANE|"

echo "-- 2. an old member=id row is read unchanged and completed once --"
rigWorld
rigCacheWrite "keeper-myx=URIGKEEPER" "client-x=URIGOTHERX" "nobody=-"
rigCall AgentsToolsSlackIdentitiesCommsSlackMentionUserId keeper-myx
rigAssert "the id comes out unchanged"                                   "$( cat "$rigTmp/fn.out" )" URIGKEEPER
rigAssert "the row is completed by exactly one users.info call, under that member's token and no auth.test" "$( rigCalls )" "users.info rig-user-token-MVANE|"
rigAssert "the completed row keeps its id and gains the columns"         "$( LC_ALL=C grep '^keeper-myx=' "$rigCache" )" "keeper-myx=URIGKEEPER=mvane=Magic \"Vane\" ab=Magic V=$rigDomain"
rigAssert "the other rows are untouched"                                 "$( LC_ALL=C grep -v '^keeper-myx=' "$rigCache" | tail -n +2 | LC_ALL=C tr '\n' '|' )" "client-x=URIGOTHERX|nobody=-|"
: > "$rigTmp/calls"
rigCall AgentsToolsSlackIdentitiesCommsSlackMentionUserId nobody
rigAssert "a member=- row gets no call and no id"                        "id=[$( cat "$rigTmp/fn.out" )] calls=[$( rigCalls )]" "id=[] calls=[]"
rigCall AgentsToolsSlackIdentitiesCommsSlackMentionUserId keeper-myx
rigAssert "a second read of the completed row makes no call"             "$( cat "$rigTmp/fn.out" ) $( rigCalls )" "URIGKEEPER "
rigCall AgentsToolsSlackIdentitiesCommsSlackMentionUserId client-x
rigAssert "a client's row is the other organisation's account: on our own side it has no id, makes no call, and its row is left as it was" "id=[$( cat "$rigTmp/fn.out" )] calls=[$( rigCalls )] $( LC_ALL=C grep '^client-x=' "$rigCache" )" "id=[] calls=[] client-x=URIGOTHERX"
rigSide=( MDAT_COMMS_SIDE=client )
rigCall AgentsToolsSlackIdentitiesCommsSlackMentionUserId client-x
rigSide=()
rigAssert "on the client side that old row is completed by one call of its own" "$( cat "$rigTmp/fn.out" ) $( rigCalls )" "URIGOTHERX users.info rig-user-token-OTHER|"

echo "-- 3. the old reader, byte for byte, and the mode --"
rigAssert "the old reader gives the id on a completed row"               "$( rigOldReader keeper-myx )" URIGKEEPER
rigAssert "and on a row that was never completed, an old row beside it"   "$( rigWorld ; rigCacheWrite "a=UA" "b=UB=h=n=d=x" "c=-" ; rigOldReader a )" UA
rigAssert "and on a new row"                                             "$( rigOldReader b )" UB
rigAssert "and on a - row"                                               "$( rigOldReader c )" "-"
rigWorld ; rigCacheWrite "keeper-myx=URIGKEEPER" ; chmod 644 "$rigCache"
rigCall AgentsToolsSlackIdentitiesCommsSlackMentionUserId keeper-myx
rigAssert "the cache file ends mode 600 after a backfill, whatever it was"  "$( rigMode "$rigCache" )" "-rw-------"

echo "-- 4. a users.info that answers ok:false --"
rigWorld ; : > "$rigTmp/users-info-fail" ; rigCacheWrite "keeper-myx=URIGKEEPER"
rigCall AgentsToolsSlackIdentitiesCommsSlackMentionUserId keeper-myx
rigAssert "the id still comes out"                                       "$( cat "$rigTmp/fn.out" )" URIGKEEPER
rigAssert "the row ends with a complete set of -"                        "$( LC_ALL=C grep '^keeper-myx=' "$rigCache" )" "keeper-myx=URIGKEEPER=-=-=-=$rigDomain"
rigCall AgentsToolsSlackIdentitiesCommsSlackMentionUserId keeper-myx
rigAssert "it is not asked again: one users.info call in all"            "$( grep -c '^users.info' "$rigTmp/calls" || : )" 1
rigWorld ; rigCacheWrite "keeper-myx=URIGKEEPER"
rigCall AgentsToolsSlackIdentitiesCommsSlackMentionUserId keeper-myx
rigAssert "sibling: the same old row with users.info answering is completed with the real columns" "$( LC_ALL=C grep '^keeper-myx=' "$rigCache" )" "keeper-myx=URIGKEEPER=mvane=Magic \"Vane\" ab=Magic V=$rigDomain"

echo "-- 5. the human-owner row --"
rigWorld
rigCall AgentsToolsSlackIdentitiesCommsSlackMentionUserId human-owner
rigAssert "the owner's id is answered, from the configured target"       "$( cat "$rigTmp/fn.out" )" URIGOWNER
rigAssert "the users.info call is made under the persona member's token, never as the owner" "$( rigCalls )" "users.info rig-user-token-COORD|"
rigAssert "the row carries the columns"                                  "$( LC_ALL=C grep '^human-owner=' "$rigCache" )" "human-owner=URIGOWNER=mvane=Magic \"Vane\" ab=Magic V=$rigDomain"
rigWorld ; rigCacheWrite "human-owner=URIGOWNER"
rigCall AgentsToolsSlackIdentitiesCommsSlackMentionUserId human-owner
rigAssert "an old human-owner row is completed under the persona member's token too" "$( cat "$rigTmp/fn.out" ) $( rigCalls )" "URIGOWNER users.info rig-user-token-COORD|"

echo "-- 6. finding a person by name --"
rigWorld
rigCacheWrite "a=UA=mvane=Magic Vane=Magic V=d" "b=UB=-=-=-=d" "c=UC" "d=-" "e=UE=other=Other One=O=d" "f=UF=shortrow"
rigAssert "the handle, any case: member TAB id"                          "$( rigCall AgentsToolsSlackIdentitiesCommsSlackMentionFindByName MVANE ; LC_ALL=C tr '\t' '>' < "$rigTmp/fn.out" )" "a>UA"
rigAssert "the display name, any case"                                   "$( rigCall AgentsToolsSlackIdentitiesCommsSlackMentionFindByName 'magic v' ; LC_ALL=C tr '\t' '>' < "$rigTmp/fn.out" )" "a>UA"
rigAssert "the real name, any case"                                      "$( rigCall AgentsToolsSlackIdentitiesCommsSlackMentionFindByName 'MAGIC VANE' ; LC_ALL=C tr '\t' '>' < "$rigTmp/fn.out" )" "a>UA"
rigAssert "a name nobody has finds nothing"                              "$( rigCall AgentsToolsSlackIdentitiesCommsSlackMentionFindByName nobody-here ; cat "$rigTmp/fn.out" )" ""
rigAssert "a row without columns never matches, nor does a - row, by the member's own name" "$( rigCall AgentsToolsSlackIdentitiesCommsSlackMentionFindByName c ; cat "$rigTmp/fn.out" ) $( rigCall AgentsToolsSlackIdentitiesCommsSlackMentionFindByName d ; cat "$rigTmp/fn.out" )" " "
rigAssert "a row with too few columns never matches, even where a column holds the name"   "$( rigCall AgentsToolsSlackIdentitiesCommsSlackMentionFindByName shortrow ; cat "$rigTmp/fn.out" )" ""
rigAssert "a partial name does not match"                                "$( rigCall AgentsToolsSlackIdentitiesCommsSlackMentionFindByName magic ; cat "$rigTmp/fn.out" )" ""
rigAssert "it reads the cache and nothing else: no Slack call was made"  "$( rigCalls )" ""
rigAssert "the include holds the function in a few lines on the cache alone: lines between its heading and its closing brace" "$( awk -v fnName=AgentsToolsSlackIdentitiesCommsSlackMentionFindByName -f "$rigTest/check-fixtures/AgentsFunctionLift.awk" "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.SlackIdentitiesCommsSlackMentionUserId.decl.include | wc -l | tr -d ' ' )" 5

echo "-- 7. an empty cache: the owner's reaction is still the owner's --"
rigReaction(){ ## reacting account -- the learn line its :+1: on the team's own post leaves, in a fresh workspace
	rigWorld
	mkdir -p "$rigWs/.local/agents" || exit 1
	: > "$rigTmp/learned"
	printf '2026-01-01\tmagic-coordinator\t-\t-\t-\t-\tts=1700000000.000100\trig-session\n' > "$rigWs/.local/agents/comms-slack-send.$( date -u +%Y-%m ).log"
	rigSide=( RIG_REACTOR="$1" )
	rigCall eval '
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/slack/AgentsTools.SlackSenderMark.decl.include"
		AgentsToolsScheduleFlags(){ : ; } ; AgentsToolsScheduleFlagsCurrentFlags(){ echo "learning: no" ; }
		AgentsToolsSessionStore(){ : ; } ; AgentsToolsSessionStoreSessionKnown(){ : ; }
		AgentsToolsPendingPaths(){ : ; } ; AgentsToolsPendingPathsKeys(){ : ; }
		AgentsToolsContactsQuery(){ : ; } ; AgentsToolsContactsQuerySlackIndex(){ : ; }
		AgentsSessionLearnAdd(){ printf "%s\n" "$2" >> "$RIG_SCENARIO/learned" ; }
		AgentsToolsSlackReactionSignals "{\"ok\":true,\"messages\":[{\"bot_id\":\"BRIG\",\"ts\":\"1700000000.000100\",\"text\":\"done\",\"reactions\":[{\"name\":\"+1\",\"users\":[\"$RIG_REACTOR\"]}]}]}"
	'
	rigSide=()
	cat "$rigTmp/learned"
}
rigAssert "the owner's reaction marks the session, as the owner's"    "$( rigReaction URIGOWNER )" "positive reaction :+1: by URIGOWNER (human-owner) on ts 1700000000.000100"
rigAssert "control: a stranger's reaction marks nothing"              "$( rigReaction URIGSTRANGER )" ""

echo "-- 8. the id reader: the owner with no cached id is answered from the settings --"
rigWorld
rigCall AgentsToolsSlackIdentitiesSlackIdentityId human-owner
rigAssert "an empty cache: the settings' user id, and no Slack call"    "$( cat "$rigTmp/fn.out" ) calls=[$( rigCalls )]" "URIGOWNER calls=[]"
rigWorld ; rigCacheWrite "keeper-myx=URIGKEEPER"
rigCall AgentsToolsSlackIdentitiesSlackIdentityId human-owner
rigAssert "a cache of other rows: the same"                             "$( cat "$rigTmp/fn.out" )" URIGOWNER
rigWorld ; rigCacheWrite "human-owner=-"
rigCall AgentsToolsSlackIdentitiesSlackIdentityId human-owner
rigAssert "a human-owner=- row: the same"                               "$( cat "$rigTmp/fn.out" )" URIGOWNER
rigWorld ; rigCacheWrite "human-owner=URIGCACHED" ; rm -f "$rigTmp/settings-read"
rigCall eval 'AgentsToolsConfigOption(){ : > "$RIG_SCENARIO/settings-read" ; } ; AgentsToolsSlackIdentitiesSlackIdentityId human-owner'
rigAssert "a cached row answers, and the settings are not read"         "$( cat "$rigTmp/fn.out" ) $( [ -e "$rigTmp/settings-read" ] && echo read || echo unread )" "URIGCACHED unread"
rigWorld ; printf 'SLACK_CHANNEL_HUMAN_OWNER=DRIGOWNER\n' > "$rigWs/.local/.agents/magic-team.agent.env"
rigCall AgentsToolsSlackIdentitiesSlackIdentityId human-owner
rigAssert "control: a conversation id in the settings is no account"    "$( cat "$rigTmp/fn.out" )" ""
rigWorld
rigCall AgentsToolsSlackIdentitiesSlackIdentityId keeper-myx
rigAssert "control: a member with no row is not answered from them"     "$( cat "$rigTmp/fn.out" )" ""

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ SLACK MENTION ID CACHE CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'SLACK_MENTION_ID_CACHE: OK (%d assertions, offline)\n' "$rigPasses"
