#!/usr/bin/env bash
## Behavioural check on what a member presents in Slack and on the agents registries that hold it, run rather than read,
## against a scenario workspace and a fixture skillset built here. Held: --make-agents-indices writes, in
## $MMDAPP/.local/agents, exactly two registries for the members that have a path in THIS workspace: team-members
## (member workspace link-kind path) and team-members-names (member mark first family alias). A member's names are
## DEFAULTED from its own basic.md bullets (the marks function for mark and alias, the Name bullet split at its first
## space, a final period dropped, plain words only) and replaced by its scope keys FIRST_NAME, FAMILY_NAME, ALIAS at
## build time; a value that is missing, `not decided yet` or not storable is `-` and warned about, unless the member's
## SKILL.md says reference-only. EVERY client-* member has the row of the persona member (one constant), its own
## files, bullets and scope are not read, and an unreadable persona gives dashes, one warning per field and a refused
## external send. A send reads team-members-names and nothing else: an edit to a bullet, a scope or a SKILL.md is not
## followed until the next build, and unreadable files change nothing. A client's EXTERNAL presentation is its send on
## the side of the other organisation (--client-comms-slack-send-message, under its own user token or its own bot
## token): that row, with no client identifier in the payload and no metadata. Its --member- send reaches our own team,
## under its member name as its alias, never the persona's, with the mark of its row (AgentsClientSidesCheck holds
## which side an operation reaches). A sender with no row, or no alias, shows its member name; an addressee whose
## directory is missing refuses, one whose directory exists but has no row is @<member>; a member with no mark of its
## own is shown with the default icon of its prefix group, and its mention id never depends on a row. Also held: the Name shapes, a
## localised name byte for byte, the in-body mention rules, no identity swap to the shared bot for an external send,
## the two call places of the build and its help pair. A fake `curl` first on PATH logs each method with its token and
## the posted bodies; every token is a literal. Offline by construction. What the stubs cannot show: how real Slack
## renders any of it, and the real skillset's own bullets and installer index.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigPackage="${rigHere%/sh-lib}"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
## The subjects are found by name over every folder of sh-lib, never by a fixed folder, so a move of a file breaks nothing here.
rigInclude="$( ls "$rigHere"/*/AgentsTools.MemberCommsSlack.include 2> /dev/null | sed -n 1p )" || :
rigRegInclude="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/team-data/AgentsTools.Registries.include"
rigPersona="magic-coordinator"
rigOpName="--make-agents-indices"
rigBuilderName="1201-agents-indices.sh"
## what that builder, and the integrations run, call: the one operation, with no name, which makes every index
rigBuilderCall="--make-harness-indices"
rigNamesName="team-members-names"
rigMembersName="team-members"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
[ -f "$rigInclude" ] || rigRefuse "the Slack include is not at: $rigInclude"
[ -f "$rigRegInclude" ] || rigRefuse "the registries include is not at: $rigRegInclude"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSlackClientPersonaCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+rwX -- "$rigTmp" 2> /dev/null || : ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigSkills="$rigTmp/skills" ; rigHome="$rigTmp/home"
rigWsName="${rigWs##*/}"
rigAgentsDir="$rigWs/.local/agents"
rigDataRoot="$rigTmp/team-data"
## The Slack include read below is the router and the include of each operation, as one text.
[ -n "$rigInclude" ] && [ -n "$( ls "$rigHere"/*/AgentsTools.InternOpCommsSlack*.include 2> /dev/null )" ] || rigRefuse "the Slack includes are in no folder of sh-lib"
cat "$rigInclude" "$rigHere"/*/AgentsTools.InternOpCommsSlack*.include > "$rigTmp/slack-family.include" || rigRefuse "the Slack includes could not be read together"
rigInclude="$rigTmp/slack-family.include"
rigNamesFile="$rigAgentsDir/$rigNamesName.registry"
rigMembersFile="$rigAgentsDir/$rigMembersName.registry"
rigLinkedFile="$rigWs/.local/agents/members.registry"
mkdir -p "$rigTmp/bin" "$rigHome"
cp "$rigTest/check-fixtures/slack-client-persona-check.curl.stub.sh" "$rigTmp/bin/curl" \
	|| rigRefuse "the fake curl fixture is missing from the package: $rigTest/check-fixtures/slack-client-persona-check.curl.stub.sh"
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

## The fixture skillset. The names live in a member's basic.md bullets; its SKILL.md carries the status and decoy
## frontmatter names that no output may show.
rigBasic(){ ## member, lines... -- that member's .basic.md
	local basicMember="$1" ; shift
	mkdir -p "$rigSkills/$basicMember"
	{ printf -- '---\nmaintainers: rig\n---\n' ; printf '%s\n' "$@" ; } > "$rigSkills/$basicMember/$basicMember.basic.md"
}
rigBullets(){ ## member, Name text as written (empty: no line), alias (empty: no line), mark (empty: no line)
	local bulletMember="$1" bulletLines=( "# $1" )
	[ -z "$2" ] || bulletLines+=( "- **Name**: $2" )
	[ -z "$3" ] || bulletLines+=( "- **Alias**: \`$3\`." )
	[ -z "$4" ] || bulletLines+=( "- **Unicode character**: $4" )
	rigBasic "$bulletMember" "${bulletLines[@]}"
}
rigSkill(){ ## member, status -- that member's SKILL.md: the status, and decoy names that no output may show
	mkdir -p "$rigSkills/$1"
	{
		printf -- '---\nname: %s\n' "$1"
		[ -z "$2" ] || printf 'status: %s\n' "$2"
		printf -- 'first-name: DecoyFirst\nfamily-name: DecoyFamily\nalias: decoyalias\ndescription: rig\n---\n\n# %s\n' "$1"
	} > "$rigSkills/$1/SKILL.md"
}
rigLinkAdd(){ ## member, workspace, path -- one row of the installer's member registry: member, workspace root, link kind, path, member directory
	mkdir -p "${rigLinkedFile%/*}"
	printf '%s\t%s\tsource-symlink\t%s\t%s\n' "$1" "$rigTmp/$2" "${3:-myx/pkg/skillset/$1}" "$rigTmp/$2/source/${3:-myx/pkg/skillset/$1}" >> "$rigLinkedFile"
}
rigLinkDrop(){ ## member -- every row of that member out of the member registry
	: "${rigLinkedFile:?rigLinkedFile is not set -- nothing was written}"
	LC_ALL=C grep -v "^$1	" "$rigLinkedFile" > "$rigLinkedFile.next" || : ; mv "$rigLinkedFile.next" "$rigLinkedFile"
}
rigBuild(){ ## options... -- the registries build in the rig workspace; rc in rigBuildRc, stdout in $rigTmp/build.out, stderr in $rigTmp/build.err
	rigBuildRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" \
		bash "$rigTool" "$rigOpName" "$@" ) > "$rigTmp/build.out" 2> "$rigTmp/build.err" < /dev/null || rigBuildRc=$?
}
rigWorld(){ ## -- a fresh workspace and skillset with the default tokens, members, linked-members index and registries built
	## THE DEFAULT WORLD IS BUILT ONCE: its workspace, skillset, team data and home are kept after the first build, and every later fresh
	## world is that copy put back in the same place, with its times, so the registries it holds stay current. One build, not one a world.
	## Its links stay links (-l): a member's link points into the rig's own workspace, and a copy of the folder it names is no link.
	if [ -d "$rigTmp/world.kept/ws" ] ; then
		local keptPart
		for keptPart in ws skills team-data home ; do
			rm -rf "$rigTmp/$keptPart" ; mkdir -p "$rigTmp/$keptPart"
			rsync -rtpl --delete "$rigTmp/world.kept/$keptPart/" "$rigTmp/$keptPart/" || rigRefuse "the kept default world could not be put back: $keptPart"
		done
		: > "$rigTmp/post-answers"
		rigBuildRc=0
		return 0
	fi
	rm -rf "$rigWs" "$rigSkills"
	mkdir -p "$rigWs/.local/.agents" "$rigSkills"
	rigBullets "$rigPersona" 'Magic Vane.' dispatchr 🐭 ; rigSkill "$rigPersona" active
	rigBullets client-nrt 'Client Decoy.' clientdecoy 🦊 ; rigSkill client-nrt active
	rigBullets client-sou '' '' 🦊 ; rigSkill client-sou active
	rigBasic magic-team '# the team, no mark of its own'
	rigBullets keeper-myx 'Forge Keeper.' forge 🔧 ; rigSkill keeper-myx active
	mkdir -p "${rigLinkedFile%/*}" ; : > "$rigLinkedFile"
	rigLinkAdd "$rigPersona" "$rigWsName" ; rigLinkAdd client-nrt "$rigWsName" ; rigLinkAdd client-sou "$rigWsName" ; rigLinkAdd keeper-myx "$rigWsName"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
	printf 'SLACK_USER_TOKEN=rig-user-token-COORD\n' > "$rigWs/.local/.agents/$rigPersona.agent.env"
	printf 'CLIENT_SLACK_USER_TOKEN=rig-user-token-NRT\n' > "$rigWs/.local/.agents/client-nrt.agent.env"
	printf 'CLIENT_SLACK_USER_TOKEN=rig-user-token-SOU\nCLIENT_SLACK_BOT_TOKEN=rig-bot-token-SOU\n' > "$rigWs/.local/.agents/client-sou.agent.env"
	printf 'SLACK_USER_TOKEN=rig-user-token-KEEPER\n' > "$rigWs/.local/.agents/keeper-myx.agent.env"
	: > "$rigTmp/post-answers"
	## Each client's own contacts: an external send passes the outbound contact gate
	## (AgentsToolsContactAssertKnown) only for a recipient that is a coordinate of a contact
	## it holds, and these are the rig's own channel, owner and DM. Under the data root every
	## send here is given, outside .local/agents so the registry folder holds only what the
	## build wrote.
	local contactsMember
	. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-contacts.include.sh" || exit 1
	rm -rf "$rigDataRoot"
	for contactsMember in client-nrt client-sou ; do
		rigContactSeed "$rigDataRoot" "$contactsMember" rig-team CRIG00001 -
		rigContactSeed "$rigDataRoot" "$contactsMember" rig-owner URIGOWNER -
		rigContactSeed "$rigDataRoot" "$contactsMember" rig-owner-dm DRIG00001 -
		rigContactSeed "$rigDataRoot" "$contactsMember" rig-keeper URIGKEEPER -
		rigContactSeed "$rigDataRoot" "$contactsMember" rig-client-nrt URIGNRT -
		rigContactSeed "$rigDataRoot" "$contactsMember" rig-account URIGACCT -
	done
	rigBuild
	[ "$rigBuildRc" = 0 ] || return 0
	local keptPart
	for keptPart in ws skills team-data home ; do
		mkdir -p "$rigTmp/world.kept/$keptPart" "$rigTmp/$keptPart"
		rsync -rtpl --delete "$rigTmp/$keptPart/" "$rigTmp/world.kept/$keptPart/" || rigRefuse "the default world could not be kept: $keptPart"
	done
}
rigWorldPlain(){ ## -- the default world and one more member with no Slack token of its own
	rigWorld
	rigBullets keeper-plain 'Plain Keeper.' plainalias 🔨 ; rigSkill keeper-plain active
	rigLinkAdd keeper-plain "$rigWsName"
	rigBuild
}
rigScopeRaw(){ ## member, KEY=value lines... -- appended to that member's scope file, no rebuild
	local scopeMember="$1" ; shift
	printf '%s\n' "$@" >> "$rigWs/.local/.agents/$scopeMember.agent.env"
}
rigScope(){ ## member, KEY=value lines... -- the same, then the registries are rebuilt
	rigScopeRaw "$@"
	rigBuild
}
rigIndexRow(){ ## member -- that member's row of team-members-names, fields joined by |
	LC_ALL=C awk -v OFS='|' -v who="$1" '$1 == who { $1 = $1 ; print ; }' "$rigNamesFile" 2> /dev/null
}
rigDashes(){ ## member -- how many of its first, family and alias fields are -
	LC_ALL=C awk -v who="$1" '$1 == who { for ( i = 3 ; i <= 5 ; i++ ) { if ( $i == "-" ) { n++ ; } ; } ; } END { print n + 0 ; }' "$rigNamesFile" 2> /dev/null
}
rigIndexSet(){ ## member, field number (2 mark, 3 first, 4 family, 5 alias), value -- one field of team-members-names edited by hand
	LC_ALL=C awk -v who="$1" -v col="$2" -v val="$3" '$1 == who { $col = val ; } { print ; }' "$rigNamesFile" > "$rigNamesFile.hand" && mv "$rigNamesFile.hand" "$rigNamesFile"
}
## Each send runs as the member it sends for (MDAT_SPAWN_AGENT): the member is the caller, never a word of the send.
rigSend(){ ## member, target, send options... -- one send; rc in rigRc, stderr in $rigTmp/err, calls and bodies of this send alone
	: > "$rigTmp/calls" ; rm -f "$rigTmp/bodies" ; touch "$rigTmp/bodies"
	rigRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" RIG_SCENARIO="$rigTmp" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" MDAT_DATA_ROOT="$rigDataRoot" MDAT_SPAWN_AGENT="$1" \
		bash "$rigTool" --slack-send-message "$2" "${@:3}" RIG-BODY ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null || rigRc=$?
}
rigSendBody(){ ## member, target, body, send options... -- the same with a body of its own
	: > "$rigTmp/calls" ; rm -f "$rigTmp/bodies" ; touch "$rigTmp/bodies"
	rigRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" RIG_SCENARIO="$rigTmp" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" MDAT_DATA_ROOT="$rigDataRoot" MDAT_SPAWN_AGENT="$1" \
		bash "$rigTool" --slack-send-message "$2" "${@:4}" "$3" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null || rigRc=$?
}
## A client's external send: by its client stub, into a conversation or to a person of the other organisation, named
## by id. The rig has one Slack, so the id is the rig's own channel or owner.
rigSendOut(){ ## member, conversation or person id, send options... -- one external send; rc in rigRc, stderr in $rigTmp/err, calls and bodies of this send alone
	: > "$rigTmp/calls" ; rm -f "$rigTmp/bodies" ; touch "$rigTmp/bodies"
	rigRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" RIG_SCENARIO="$rigTmp" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" MDAT_DATA_ROOT="$rigDataRoot" MDAT_SPAWN_AGENT="$1" \
		bash "$rigTool" --client-comms-slack-send-message "$2" "${@:3}" RIG-BODY ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null || rigRc=$?
}
rigSendOutBody(){ ## member, conversation or person id, body, send options... -- the same with a body of its own
	: > "$rigTmp/calls" ; rm -f "$rigTmp/bodies" ; touch "$rigTmp/bodies"
	rigRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" RIG_SCENARIO="$rigTmp" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" MDAT_DATA_ROOT="$rigDataRoot" MDAT_SPAWN_AGENT="$1" \
		bash "$rigTool" --client-comms-slack-send-message "$2" "${@:4}" "$3" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null || rigRc=$?
}
rigN(){ ## file, fixed text -- how many lines hold it
	LC_ALL=C grep -c -F -- "$2" "$1" 2> /dev/null || :
}
rigBodyHas(){ ## fixed text -- how many posted bodies hold it
	rigN "$rigTmp/bodies" "$1"
}
rigText(){ ## -- the text field of the first posted body, escapes as sent
	LC_ALL=C sed -n '1s/^{"channel":"[^"]*","text":"//; 1s/","blocks":.*//; 1s/"}$//; 1p' "$rigTmp/bodies"
}
rigPosts(){ ## -- how many chat.postMessage calls this send made
	LC_ALL=C grep -c '^chat.postMessage ' "$rigTmp/calls" || :
}
rigPostToken(){ ## -- the token of the first chat.postMessage
	LC_ALL=C awk '$1 == "chat.postMessage" { print $2 ; exit ; }' "$rigTmp/calls"
}
rigNoCalls(){ ## -- how many Slack calls the last send made
	LC_ALL=C awk 'END { print NR ; }' "$rigTmp/calls"
}
rigNoBodies(){ ## -- how many bodies the last send posted
	LC_ALL=C awk 'END { print NR ; }' "$rigTmp/bodies"
}
rigLines(){ ## file -- how many lines it has
	LC_ALL=C awk 'END { print NR + 0 ; }' "$1" 2> /dev/null
}
rigWarnsOf(){ ## fixed text -- how many build warning lines hold it
	LC_ALL=C grep '^⚠️ WARNING: ' "$rigTmp/build.err" 2> /dev/null | LC_ALL=C grep -c -F -- "$1" || :
}

rigWorld
[ "$rigBuildRc" = 0 ] && [ -f "$rigNamesFile" ] || rigRefuse "the baseline build made no $rigNamesName registry at $rigNamesFile, so no row below would be measured: $( LC_ALL=C grep -m1 ERROR "$rigTmp/build.err" )"
rigSend keeper-myx magic-team
[ "$rigRc" = 0 ] && [ "$( rigPosts )" = 1 ] || rigRefuse "the baseline send reached no post, so no row below would be measured: $( LC_ALL=C grep -m1 ERROR "$rigTmp/err" )"

echo "-- 1. a client's own user token: the external presentation is the persona's row --"
rigSendOut client-nrt CRIG00001
rigAssert "the send is posted under the client's own user token"          "$rigRc $( rigPostToken )" "0 rig-user-token-NRT"
rigAssert "the text is the header from the persona's row: mark, name and alias" "$( rigText )" '🐭 *_Magic Vane_* @dispatchr → this conversation.\nRIG-BODY'
rigAssert "the blocks carry the mark, the name in bold italic, and the alias" "$( rigBodyHas '{"type":"text","text":"🐭 "},{"type":"text","text":"Magic Vane","style":{"bold":true,"italic":true}},{"type":"text","text":" @dispatchr "}' )" 1
rigAssert "no client identifier anywhere in the posted payload"            "$( rigBodyHas 'client-nrt' )" 0
rigAssert "and no metadata key at all"                                     "$( rigBodyHas '"metadata"' )" 0
rigAssert "and nothing of the client's own bullets or the decoy frontmatter" "$( rigBodyHas 'Decoy' ) $( rigBodyHas 'decoy' ) $( rigBodyHas 'clientdecoy' ) $( rigBodyHas '🦊' )" "0 0 0 0"
rigSendOut client-nrt URIGOWNER
rigAssert "to the human-owner, with its own token: the same header, no relay" "$( rigText ) $( rigN "$rigTmp/err" 'has no SLACK_USER_TOKEN of its own' )" '🐭 *_Magic Vane_* @dispatchr → <@URIGOWNER>.\nRIG-BODY 0'
rigSend keeper-myx magic-team
rigAssert "control: a non-client member's header is its own row alias and mark, with its member name" "$( rigText )" '🔧 *_keeper-myx_* @forge (console) → this conversation.\nRIG-BODY'
rigAssert "control: no decoy frontmatter value there either"               "$( rigBodyHas 'Decoy' ) $( rigBodyHas 'decoy' )" "0 0"

echo "-- 2. a client's own bot token with --identity-bot: external too --"
rigSendOut client-sou CRIG00001 --identity-bot
rigAssert "posted under the client's own bot token"                        "$rigRc $( rigPostToken )" "0 rig-bot-token-SOU"
rigAssert "the text is the header from the persona's row, though the client has no bullets of its own" "$( rigText )" '🐭 *_Magic Vane_* @dispatchr → this conversation.\nRIG-BODY'
rigAssert "no client identifier and no metadata in the payload"            "$( rigBodyHas 'client-sou' ) $( rigBodyHas '"metadata"' )" "0 0"

echo "-- 3. --identity-bot with only the shared team bot token: internal --"
rigSend client-nrt magic-team --identity-bot
rigAssert "posted under the shared bot token"                              "$rigRc $( rigPostToken )" "0 rig-bot-token-TEAM"
rigAssert "the header keeps the member name, as its alias too, with the mark of its row" "$( rigText )" '🐭 *_client-nrt_* (console) → this conversation.\nRIG-BODY'
rigAssert "the row's names are absent, and the default metadata is present" "$( rigBodyHas 'Magic Vane' ) $( rigBodyHas '"metadata"' )" "0 1"
rigAssert "control: the same payload check does find the client identifier here" "$( rigBodyHas 'client-nrt' )" 1

echo "-- 4. a client without a user token sending to the human-owner: the shared team bot, internal --"
rm -f "$rigWs/.local/.agents/client-sou.agent.env"
rigSend client-sou human-owner
rigAssert "posted under the shared bot token, never relayed under another member's" "$rigRc $( rigPostToken )" "0 rig-bot-token-TEAM"
rigAssert "the header names the client, not its row names nor its row alias: internal, so its origin follows, and unaddressed" "$( rigText ) $( rigBodyHas 'Magic Vane' )" '🐭 *_client-sou_* (console) → this conversation.\nRIG-BODY 0'
rigAssert "and nothing is said of another member's account"                "$( rigN "$rigTmp/err" "magic-coordinator's user account" )" 0
rigWorld

echo "-- 5. other members: the header is its row alias and mark, or its member name --"
rigSend keeper-myx magic-team
rigAssert "a member with its own token and row"                            "$( rigText )" '🔧 *_keeper-myx_* @forge (console) → this conversation.\nRIG-BODY'
rigSend keeper-myx magic-team --identity-bot
rigAssert "the same member as the shared bot"                              "$( rigText )" '🔧 *_keeper-myx_* @forge (console) → this conversation.\nRIG-BODY'
rigSend magic-team magic-team --identity-bot
rigAssert "the team member with a directory and no row: its own name as alias, with the default icon of its prefix group" "$( rigText )" '🤖 *_magic-team_* (console) → this conversation.\nRIG-BODY'

echo "-- 6. a persona that cannot be read: client rows are dashes, one warning per field, an external send refused --"
rigRefusal(){ ## label, how many fields the persona is missing
	rigAssert "$1: the persona warns once per missing field, naming the persona, the field and the bullets" "$( rigWarnsOf "persona member $rigPersona: required field" ) $( LC_ALL=C grep -c -E "persona member $rigPersona: required field .* is missing or not valid in its basic.md [(]a Name bullet of plain words, or its scope key[)]\$" "$rigTmp/build.err" || : )" "$2 $2"
	rigAssert "$1: every client row is dashes, though the clients have two clients' own files" "$( rigIndexRow client-nrt ) $( rigIndexRow client-sou )" 'client-nrt|-|-|-|- client-sou|-|-|-|-'
	rigSendOut client-nrt CRIG00001
	rigAssert "$1: the external send exits 1 naming the persona row, all three fields, ending nothing was sent" "$rigRc $( LC_ALL=C grep -c -F -- "⛔ ERROR: DistroAgentsTools --slack-send-message: the external presentation needs the persona row in the team-members-names registry (--make-agents-indices): missing first-name, family-name, alias; nothing was sent" "$rigTmp/err" || : )" "1 1"
	rigAssert "$1: the curl stub was never called"                         "$( rigNoCalls )" 0
	rigAssert "$1: no body was posted, so nothing fell back to another name" "$( rigNoBodies )" 0
	rigSend client-nrt magic-team --identity-bot
	rigAssert "$1: sibling, the same client as the shared bot (internal) still sends, as its member name" "$rigRc $( rigPosts ) $( rigBodyHas '*_client-nrt_*' )" '0 1 1'
	rigSend keeper-myx magic-team
	rigAssert "$1: control, a non-client member is untouched"              "$rigRc $( rigText )" '0 🔧 *_keeper-myx_* @forge (console) → this conversation.\nRIG-BODY'
}
rigWorld ; rm -f "$rigSkills/$rigPersona/$rigPersona.basic.md" ; rigBuild
rigRefusal "persona basic.md missing" 3
rigWorld ; rigBullets "$rigPersona" '' dispatchr 🐭 ; rigBuild
rigRefusal "persona has no Name line" 2
rigWorld ; rigBullets "$rigPersona" 'Magic.' dispatchr 🐭 ; rigBuild
rigRefusal "persona Name is one word" 1
rigWorld ; rigBullets "$rigPersona" 'Magic Vane.' '' 🐭 ; rigBuild
rigRefusal "persona has no Alias line" 1
rigWorld ; rigBullets "$rigPersona" 'Magic Vane.' 'bad!' 🐭 ; rigBuild
rigRefusal "persona Alias is no handle" 1
rigWorld ; rigBullets "$rigPersona" 'Magic Vane.' 'a"b' 🐭 ; rigBuild
rigRefusal "persona Alias holds a double quote" 1
rigWorld ; rigBullets "$rigPersona" 'Magic Vane, the dispatcher of the team.' dispatchr 🐭 ; rigBuild
rigRefusal "persona Name is a prose line" 2
rigWorld ; rigBullets "$rigPersona" 'Magic "Vane".' dispatchr 🐭 ; rigBuild
rigRefusal "persona Name holds double quotes" 2
rigWorld ; rigBullets "$rigPersona" 'Ma_gic Vane.' dispatchr 🐭 ; rigBuild
rigRefusal "persona Name holds an underscore" 2
rigWorld ; rigBullets "$rigPersona" "Magic Va$( printf '\302\205' )ne." dispatchr 🐭 ; rigBuild
rigRefusal "persona family name holds a C1 control (U+0085)" 1
rigWorld ; rigScope "$rigPersona" 'FIRST_NAME=a"b'
rigRefusal "persona scope FIRST_NAME holds a double quote" 1
rigWorld ; rigScope "$rigPersona" 'ALIAS=a b'
rigRefusal "persona scope ALIAS holds a space" 1
rigWorld ; rigScope "$rigPersona" 'FAMILY_NAME=not decided yet'
rigRefusal "persona scope FAMILY_NAME is not decided yet" 1
rigWorld ; rigSkill "$rigPersona" reference-only ; rigBullets "$rigPersona" '' '' 🐭 ; rigBuild
rigRefusal "persona that is reference-only is not exempt" 3
rigAssert "and its own ordinary row, being reference-only, does not warn as a member" "$( rigWarnsOf "indices: member $rigPersona: required field" )" 0
rigWorld ; rigBullets "$rigPersona" '' dispatchr 🐭 ; rigBuild
rigAssert "the persona's own ordinary row warns as a member too, once per field, besides the persona warning" "$( rigWarnsOf "indices: member $rigPersona: required field" ) $( rigIndexRow "$rigPersona" )" "2 $rigPersona|🐭|-|-|dispatchr"
rigAssert "and two clients make the persona warnings no more: two, not four"   "$( rigWarnsOf "persona member $rigPersona: required field" )" 2
rigWorld ; rigLinkDrop client-nrt ; rigBuild
rigSendOut client-nrt CRIG00001
rigAssert "a client with no path in this workspace has no row: an external send refuses, nothing sent" "$rigRc $( rigNoCalls ) $( rigN "$rigTmp/err" 'missing first-name, family-name, alias; nothing was sent' )" "1 0 1"
rigWorld ; rm -f "$rigNamesFile"
rigSendOut client-nrt CRIG00001
rigAssert "no registry file at all: refused, nothing sent"                 "$rigRc $( rigNoCalls ) $( rigN "$rigTmp/err" 'missing first-name, family-name, alias; nothing was sent' )" "1 0 1"
rigWorld ; rigLinkDrop "$rigPersona" ; rm -f "$rigSkills/$rigPersona/SKILL.md" ; rigBuild
rigSendOut client-nrt CRIG00001
rigAssert "control: a persona with no path and no SKILL.md in this workspace still serves its bullets to the clients" "$rigRc $( rigText ) $( rigIndexRow "$rigPersona" )" '0 🐭 *_Magic Vane_* @dispatchr → this conversation.\nRIG-BODY '
rigWorld

echo "-- 7. a localised or multi-word persona name passes byte for byte --"
for rigName in "Zauberer Müller" "Магия Вейн" "Magic D'Vane" "Magic © Vane" "Ünal Ø" "Mary Ann van der Berg" "Jean-Luc Picard" ; do
	rigWorld ; rigBullets "$rigPersona" "$rigName." dispatchr 🐭 ; rigBuild
	rigSendOut client-nrt CRIG00001
	rigAssert "$rigName: in the text, exactly"                             "$rigRc $( rigText )" "0 🐭 *_${rigName}_* @dispatchr → this conversation.\\nRIG-BODY"
	rigAssert "$rigName: in the blocks, exactly"                           "$( rigBodyHas "{\"type\":\"text\",\"text\":\"$rigName\",\"style\":{\"bold\":true,\"italic\":true}}" )" 1
done
rigWorld ; rigBullets "$rigPersona" 'Mary Ann van der Berg.' dispatchr 🐭 ; rigBuild
rigAssert "a name of several words is stored first, then the rest with underscores" "$( rigIndexRow client-nrt )" 'client-nrt|🐭|Mary|Ann_van_der_Berg|dispatchr'
rigWorld

echo "-- 8. the addressee of an external send --"
rigSendOut client-nrt CRIG00001 --address-to client-nrt
rigAssert "to itself: the persona header and a real mention of the account that posts" "$( rigText )" '🐭 *_Magic Vane_* @dispatchr → 🐭 *_Magic Vane_* <@URIGNRT>.\nRIG-BODY'
rigAssert "and the blocks hold the user element for that id"               "$( rigBodyHas '{"type":"user","user_id":"URIGNRT"}' ) $( rigBodyHas 'client-nrt' )" "1 0"
rigSendOut client-nrt CRIG00001 --address-to client-sou
rigAssert "to another client: its row, which is the persona's, the plain alias, no mention id" "$( rigText ) $( rigN "$rigTmp/bodies" '<@' ) $( rigBodyHas '"type":"user"' )" '🐭 *_Magic Vane_* @dispatchr → 🐭 *_Magic Vane_* @dispatchr.\nRIG-BODY 0 0'
rigAssert "and no client identifier"                                       "$( rigBodyHas 'client-sou' ) $( rigBodyHas 'client-nrt' )" "0 0"
rigSendOut client-nrt CRIG00001 --address-to keeper-myx
rigAssert "to a non-client member: its own header and its mention"         "$( rigText )" '🐭 *_Magic Vane_* @dispatchr → 🔧 *_keeper-myx_* <@URIGKEEPER>.\nRIG-BODY'
rigSend keeper-myx magic-team --address-to client-nrt
rigAssert "in our workspace, addressing a client: its member name, as its alias too, the mark of its row, no mention" "$( rigText ) $( rigBodyHas '"type":"user"' )" '🔧 *_keeper-myx_* @forge (console) → 🐭 *_client-nrt_*.\nRIG-BODY 0'

echo "-- 9. an @name in the body --"
rigSendOutBody client-nrt CRIG00001 "ping @client-nrt and @client-sou"
rigAssert "external self-send: the sender's own name maps to its id, the other client stays literal" "$( rigBodyHas '{"type":"user","user_id":"URIGNRT"}' ) $( rigBodyHas '@client-sou' )" "1 1"
rigSendBody keeper-myx magic-team "ping @client-nrt and @client-sou"
rigAssert "internal send: neither client maps to a mention"                "$( rigBodyHas '"type":"user"' ) $( rigBodyHas '@client-nrt' )" "0 1"

echo "-- 10. the identity swap --"
printf 'channel_not_found\nok\n' > "$rigTmp/post-answers"
rigSendOut client-nrt CRIG00001
rigAssert "external send from a user token meeting channel_not_found: one post only, and the send fails" "$( rigPosts ) $( [ "$rigRc" -ne 0 ] && printf failed || printf sent )" "1 failed"
rigAssert "no post was made under the shared bot token"                    "$( LC_ALL=C grep -c 'chat.postMessage rig-bot-token-TEAM' "$rigTmp/calls" || : )" 0
printf 'channel_not_found\nok\n' > "$rigTmp/post-answers"
rigSend keeper-myx magic-team
rigAssert "control: an internal send retries once under the shared bot and succeeds" "$( rigPosts ) $rigRc $( LC_ALL=C awk '$1 == "chat.postMessage" { printf "%s ", $2 ; }' "$rigTmp/calls" )" "2 0 rig-user-token-KEEPER rig-bot-token-TEAM "
printf 'channel_not_found\nok\n' > "$rigTmp/post-answers"
rigSendOut client-sou CRIG00001
rigAssert "an external send whose client has its own bot token may swap to that one, with the same payload" "$( rigPosts ) $rigRc $( LC_ALL=C awk '$1 == "chat.postMessage" { printf "%s ", $2 ; }' "$rigTmp/calls" ) $( rigBodyHas 'Magic Vane' ) $( rigBodyHas 'client-sou' )" "2 0 rig-user-token-SOU rig-bot-token-SOU  2 0"
: > "$rigTmp/post-answers"

echo "-- 11. a client row equals the persona row, whatever the client holds --"
rigWorld
rigAssert "the two clients' rows are the persona's row under their own member names" "$( rigIndexRow client-nrt ) $( rigIndexRow client-sou ) $( rigIndexRow "$rigPersona" )" "client-nrt|🐭|Magic|Vane|dispatchr client-sou|🐭|Magic|Vane|dispatchr $rigPersona|🐭|Magic|Vane|dispatchr"
rigAssert "the build warned of nothing"                                    "$( LC_ALL=C grep -c 'WARNING' "$rigTmp/build.err" || : )" 0
rigBullets client-nrt 'Own Name.' ownalias 🦉 ; rigSkill client-nrt reference-only
rigScopeRaw client-nrt FIRST_NAME=OwnFirst FAMILY_NAME=OwnFamily ALIAS=ownscope
rigBuild
rigAssert "a client with its own Name, Alias, mark, scope keys and SKILL.md still has the persona's row" "$( rigIndexRow client-nrt )" 'client-nrt|🐭|Magic|Vane|dispatchr'
rigSendOut client-nrt CRIG00001
rigAssert "and presents the persona's, with nothing of its own in the payload" "$( rigText ) $( rigBodyHas 'Own' ) $( rigBodyHas 'own' ) $( rigBodyHas '🦉' ) $( rigBodyHas 'Decoy' )" '🐭 *_Magic Vane_* @dispatchr → this conversation.\nRIG-BODY 0 0 0 0'
rigScopeRaw client-nrt 'FIRST_NAME=a"b' 'ALIAS=bad alias!'
rigBuild
rigAssert "bad values in a client's own scope are not read: the row is the persona's and nothing warns" "$( rigIndexRow client-nrt ) $( LC_ALL=C grep -c 'WARNING' "$rigTmp/build.err" || : )" 'client-nrt|🐭|Magic|Vane|dispatchr 0'
rm -f "$rigSkills/client-nrt/client-nrt.basic.md" "$rigSkills/client-nrt/SKILL.md"
rigBuild
rigAssert "a client with no basic.md and no SKILL.md at all has the persona's row too" "$( rigIndexRow client-nrt ) $( LC_ALL=C grep -c 'WARNING' "$rigTmp/build.err" || : )" 'client-nrt|🐭|Magic|Vane|dispatchr 0'
rigWorld
rigClientSum="$( cksum < "$rigSkills/client-nrt/client-nrt.basic.md" )"
rigBuild ; rigSendOut client-nrt CRIG00001 ; rigSend client-nrt magic-team --identity-bot
rigAssert "no bullet is written into the client's basic.md by a build or a send" "$( cksum < "$rigSkills/client-nrt/client-nrt.basic.md" ) $( LC_ALL=C grep -c -E 'Name|Alias' "$rigSkills/client-nrt/client-nrt.basic.md" || : )" "$rigClientSum 2"
rigAssert "control: that file does hold a Name line of its own to begin with, the decoy" "$( LC_ALL=C grep -c 'Client Decoy' "$rigSkills/client-nrt/client-nrt.basic.md" || : )" 1
rigBullets client-sou '' '' 🦊
rigBuild
rigAssert "the persona's mark, not the client's own, is the client's mark"  "$( rigIndexRow client-sou | LC_ALL=C awk -F'|' '{ print $2 ; }' )" '🐭'
rigSendOut client-nrt CRIG00001 --address-to client-sou
rigAssert "an addressee client reads under the persona's row, which is its own row"   "$( rigText )" '🐭 *_Magic Vane_* @dispatchr → 🐭 *_Magic Vane_* @dispatchr.\nRIG-BODY'
rigLinkDrop client-sou ; rigBuild
rigSendOut client-nrt CRIG00001 --address-to client-sou
rigAssert "an addressee client with no row reads under the sender's external names, the same text" "$( rigText ) $( rigBodyHas 'client-sou' )" '🐭 *_Magic Vane_* @dispatchr → 🐭 *_Magic Vane_* @dispatchr.\nRIG-BODY 0'
rigWorld

echo "-- 11b. a persona's override reaches the client rows at the next build only --"
rigScopeRaw "$rigPersona" FIRST_NAME=Alexa FAMILY_NAME=Quill ALIAS=pr.manager
rigSendOut client-nrt CRIG00001
rigAssert "before the build: the client's external header is unchanged"    "$( rigText )" '🐭 *_Magic Vane_* @dispatchr → this conversation.\nRIG-BODY'
rigAssert "and both client rows and the persona's own row are unchanged"   "$( rigIndexRow client-nrt ) $( rigIndexRow client-sou ) $( rigIndexRow "$rigPersona" )" "client-nrt|🐭|Magic|Vane|dispatchr client-sou|🐭|Magic|Vane|dispatchr $rigPersona|🐭|Magic|Vane|dispatchr"
rigBuild
rigSendOut client-nrt CRIG00001
rigAssert "after the build: the client's external header is the override"  "$( rigText )" '🐭 *_Alexa Quill_* @pr.manager → this conversation.\nRIG-BODY'
rigAssert "both client rows and the persona's own row carry it"            "$( rigIndexRow client-nrt ) $( rigIndexRow client-sou ) $( rigIndexRow "$rigPersona" )" "client-nrt|🐭|Alexa|Quill|pr.manager client-sou|🐭|Alexa|Quill|pr.manager $rigPersona|🐭|Alexa|Quill|pr.manager"
rigSend client-nrt magic-team --identity-bot
rigAssert "control: the same client as the shared bot shows its member name, and the overridden alias is the persona's, not shown in our team" "$( rigText )" '🐭 *_client-nrt_* (console) → this conversation.\nRIG-BODY'
rigWorld ; rigScope "$rigPersona" FIRST_NAME=Alexa
rigAssert "FIRST_NAME alone: the family and alias stay from the bullets"   "$( rigIndexRow client-nrt )" 'client-nrt|🐭|Alexa|Vane|dispatchr'
rigWorld ; rigScope "$rigPersona" FAMILY_NAME=Quill
rigAssert "FAMILY_NAME alone: the first name and alias stay from the bullets" "$( rigIndexRow client-nrt )" 'client-nrt|🐭|Magic|Quill|dispatchr'
rigWorld ; rigScope "$rigPersona" ALIAS=pr.manager
rigAssert "ALIAS alone: the names stay from the bullets"                   "$( rigIndexRow client-nrt )" 'client-nrt|🐭|Magic|Vane|pr.manager'
rigWorld ; rigScope "$rigPersona" FIRST_NAME=Alexa
rigBullets "$rigPersona" 'Wren Skinner.' dispatchr 🐭
rigSendOut client-nrt CRIG00001
rigAssert "a persona bullet edited without a rebuild is not followed"      "$( rigText )" '🐭 *_Alexa Vane_* @dispatchr → this conversation.\nRIG-BODY'
rigBuild
rigAssert "after the build the bullet's family and the override's first name are both there" "$( rigIndexRow client-nrt )" 'client-nrt|🐭|Alexa|Skinner|dispatchr'
rigBullets "$rigPersona" 'Wren Skinner.' dispatchr 🦊
rigBuild
rigAssert "the persona's mark, edited and rebuilt, is every client's mark"  "$( rigIndexRow client-nrt ) $( rigIndexRow client-sou )" 'client-nrt|🦊|Alexa|Skinner|dispatchr client-sou|🦊|Alexa|Skinner|dispatchr'
rigWorld

echo "-- 12. the addressee: a missing directory refuses, a directory with no row is plain --"
rigWorldPlain
rigSend keeper-myx magic-team --address-to keeper-ghost
rigAssert "no skill directory: exit 1, no such team member and no contact of that id, nothing sent" "$rigRc $( LC_ALL=C grep -c -F -- "⛔ ERROR: DistroAgentsTools --slack-send-message: --address-to 'keeper-ghost': no such team member and no contact of that id -- expected a team member the tooling holds, or a contact id the store holds." "$rigTmp/err" || : ) $( rigNoCalls ) $( rigNoBodies )" "1 1 0 0"
rigAssert "and the message names nothing registry-related"                 "$( LC_ALL=C grep -c -i 'registry' "$rigTmp/err" || : )" 0
rigSendOut client-nrt CRIG00001 --address-to keeper-ghost
rigAssert "the same refusal in an external send"                           "$rigRc $( LC_ALL=C grep -c -F -- "'keeper-ghost': no such team member" "$rigTmp/err" || : ) $( rigNoCalls )" "1 1 0"
mkdir -p "$rigSkills/keeper-bare"
rigSend keeper-myx magic-team --address-to keeper-bare
rigAssert "a directory with no row: @member, the default icon of its prefix group, sent" "$rigRc $( rigPosts ) $( rigText )" '0 1 🔧 *_keeper-myx_* @forge (console) → 🔏 *_keeper-bare_*.\nRIG-BODY'
rigAssert "and no mention id, in the text or the blocks"                   "$( rigN "$rigTmp/bodies" '<@' ) $( rigBodyHas '"type":"user"' )" "0 0"
mkdir -p "$rigSkills/keeper-acct" ; printf 'SLACK_USER_TOKEN=rig-user-token-ACCT\n' > "$rigWs/.local/.agents/keeper-acct.agent.env"
rigSend keeper-myx magic-team --address-to keeper-acct
rigAssert "a directory with no row but a Slack account of its own: the default icon of its prefix group, its member name, and its mention id all the same" "$rigRc $( rigText ) $( rigBodyHas '{"type":"user","user_id":"URIGACCT"}' )" '0 🔧 *_keeper-myx_* @forge (console) → 🔏 *_keeper-acct_* <@URIGACCT>.\nRIG-BODY 1'
rigSend keeper-myx magic-team --address-to keeper-myx
rigAssert "control: the same send to a member with a row and an account does mention it" "$( rigText ) $( rigBodyHas '{"type":"user","user_id":"URIGKEEPER"}' )" '🔧 *_keeper-myx_* @forge (console) → 🔧 *_keeper-myx_* <@URIGKEEPER>.\nRIG-BODY 1'
rigSend keeper-myx magic-team --address-to magic-team
rigAssert "a directory holding only a basic.md has no row either: its member name, the default icon of its prefix group" "$rigRc $( rigText )" '0 🔧 *_keeper-myx_* @forge (console) → 🤖 *_magic-team_*.\nRIG-BODY'
rigSendOut client-nrt CRIG00001 --address-to keeper-bare
rigAssert "in an external send: plain as well"                             "$rigRc $( rigText )" '0 🐭 *_Magic Vane_* @dispatchr → *_keeper-bare_*.\nRIG-BODY'
rigSend keeper-myx magic-team --address-to keeper-plain
rigAssert "control: an addressee with a row, no Slack account: its mark and alias" "$( rigText )" '🔧 *_keeper-myx_* @forge (console) → 🔨 *_keeper-plain_* @plainalias.\nRIG-BODY'
rigSendOut client-nrt CRIG00001 --address-to keeper-myx
rigAssert "control: an addressee with a row and an account: its mention"   "$( rigText )" '🐭 *_Magic Vane_* @dispatchr → 🔧 *_keeper-myx_* <@URIGKEEPER>.\nRIG-BODY'
rm -f "$rigNamesFile"
rigSend keeper-myx magic-team --address-to keeper-plain
rigAssert "no registry file at all: the sender and the addressee show their member names, each with the default icon of its prefix group, sent" "$rigRc $( rigPosts ) $( rigText )" '0 1 🔏 *_keeper-myx_* (console) → 🔏 *_keeper-plain_*.\nRIG-BODY'
rigAssert "and no mention id for an addressee with no Slack account"       "$( rigN "$rigTmp/bodies" '<@' ) $( rigBodyHas '"type":"user"' )" "0 0"
rigSend keeper-myx magic-team --address-to keeper-acct
rigAssert "with no registry file an addressee with an account still gets its mention id, as before the registry" "$rigRc $( rigText ) $( rigBodyHas '{"type":"user","user_id":"URIGACCT"}' )" '0 🔏 *_keeper-myx_* (console) → 🔏 *_keeper-acct_* <@URIGACCT>.\nRIG-BODY 1'
rigSend keeper-myx magic-team --address-to client-nrt
rigAssert "a client addressee in an internal send with no registry: its member name, the default icon of its prefix group" "$rigRc $( rigText )" '0 🔏 *_keeper-myx_* (console) → 👥 *_client-nrt_*.\nRIG-BODY'
rigSendOut client-nrt CRIG00001
rigAssert "control: the external client send with no registry still refuses" "$rigRc $( rigNoCalls )" "1 0"
rigWorldPlain ; rigBullets keeper-plain 'Plain Keeper.' '' 🔨 ; rigBullets keeper-myx 'Forge Keeper.' '' 🔧 ; rigBuild
rigSend keeper-myx magic-team --address-to keeper-plain
rigAssert "a row with no alias, sender and addressee: the mark is kept, the member name is the alias" "$( rigText )" '🔧 *_keeper-myx_* (console) → 🔨 *_keeper-plain_*.\nRIG-BODY'
rigWorldPlain

echo "-- 13. an edit shows in a send only through team-members-names --"
rigIndexSet keeper-myx 5 handed
rigSend keeper-myx magic-team
rigAssert "the registry edited by hand is followed: the alias"             "$( rigText )" '🔧 *_keeper-myx_* @handed (console) → this conversation.\nRIG-BODY'
rigIndexSet keeper-myx 2 ':wrench:'
rigSend keeper-myx magic-team
rigAssert "the mark by hand: a shortcode is an emoji element"              "$( rigText ) $( rigBodyHas '{"type":"emoji","name":"wrench"}' )" ':wrench: *_keeper-myx_* @handed (console) → this conversation.\nRIG-BODY 1'
rigIndexSet client-nrt 3 Hand
rigSendOut client-nrt CRIG00001
rigAssert "a client's first name by hand: its external header follows"     "$( rigText )" '🐭 *_Hand Vane_* @dispatchr → this conversation.\nRIG-BODY'
rigIndexSet client-nrt 4 Two_Words
rigSendOut client-nrt CRIG00001
rigAssert "an underscore in a name by hand reads back as a space"          "$( rigText )" '🐭 *_Hand Two Words_* @dispatchr → this conversation.\nRIG-BODY'
rigWorldPlain
rm -f "$rigMembersFile"
rigSendOut client-nrt CRIG00001
rigAssert "the team-members registry is not read by a send: deleting it changes nothing" "$rigRc $( rigText )" '0 🐭 *_Magic Vane_* @dispatchr → this conversation.\nRIG-BODY'
rigWorldPlain
rigBullets keeper-myx 'Forge Keeper.' changed 🔧
rigSend keeper-myx magic-team
rigAssert "a basic.md Alias edited without a rebuild is not followed"      "$( rigText )" '🔧 *_keeper-myx_* @forge (console) → this conversation.\nRIG-BODY'
rigBuild
rigSend keeper-myx magic-team
rigAssert "control: after the build the same edit is followed"             "$( rigText )" '🔧 *_keeper-myx_* @changed (console) → this conversation.\nRIG-BODY'
rigWorldPlain
rigScopeRaw keeper-myx ALIAS=scoped FIRST_NAME=Other
rigScopeRaw "$rigPersona" FIRST_NAME=Alexa FAMILY_NAME=Quill ALIAS=aquill
rigSend keeper-myx magic-team
rigAssert "a scope edited without a rebuild is not followed: internal"     "$( rigText )" '🔧 *_keeper-myx_* @forge (console) → this conversation.\nRIG-BODY'
rigSendOut client-nrt CRIG00001
rigAssert "and external"                                                   "$( rigText )" '🐭 *_Magic Vane_* @dispatchr → this conversation.\nRIG-BODY'
rigBuild
rigSend keeper-myx magic-team
rigAssert "control: after the build the scope alias is followed"           "$( rigText )" '🔧 *_keeper-myx_* @scoped (console) → this conversation.\nRIG-BODY'
rigSendOut client-nrt CRIG00001
rigAssert "control: and the persona's scope names are the client's"        "$( rigText )" '🐭 *_Alexa Quill_* @aquill → this conversation.\nRIG-BODY'
rigWorldPlain
rigBullets keeper-myx 'Forge Keeper.' forge 🪛
rigSend keeper-myx magic-team
rigAssert "a basic.md mark edited without a rebuild is not followed"       "$( rigText )" '🔧 *_keeper-myx_* @forge (console) → this conversation.\nRIG-BODY'
rigBuild
rigSend keeper-myx magic-team
rigAssert "control: after the build it is"                                 "$( rigText )" '🪛 *_keeper-myx_* @forge (console) → this conversation.\nRIG-BODY'
rigWorldPlain
rigSkill keeper-myx reference-only
rigSend keeper-myx magic-team
rigAssert "a SKILL.md status edited without a rebuild changes nothing, and a send never reads it" "$rigRc $( rigText )" '0 🔧 *_keeper-myx_* @forge (console) → this conversation.\nRIG-BODY'
rigWorldPlain
rm -f "$rigSkills/client-nrt/SKILL.md" "$rigSkills/client-nrt/client-nrt.basic.md" "$rigSkills/keeper-myx/SKILL.md" "$rigSkills/keeper-myx/keeper-myx.basic.md" "$rigSkills/$rigPersona/$rigPersona.basic.md" "$rigLinkedFile"
rigSendOut client-nrt CRIG00001
rigAssert "the skill and basic files and the linked-members index deleted after the build change nothing: external" "$rigRc $( rigText )" '0 🐭 *_Magic Vane_* @dispatchr → this conversation.\nRIG-BODY'
rigSend keeper-myx magic-team --address-to client-nrt
rigAssert "and internal: its member name as its alias, with the mark of its row" "$( rigText )" '🔧 *_keeper-myx_* @forge (console) → 🐭 *_client-nrt_*.\nRIG-BODY'
rigWorldPlain ; rigScopeRaw keeper-plain ALIAS=scopedplain ; rigBuild
chmod 000 "$rigSkills"/*/SKILL.md "$rigSkills"/*/*.basic.md "$rigWs/.local/.agents/$rigPersona.agent.env" "$rigWs/.local/.agents/client-sou.agent.env" "$rigWs/.local/.agents/keeper-plain.agent.env" "$rigLinkedFile" || :
rigAssert "control: those files really are unreadable to this check"       "$( cat "$rigSkills/client-nrt/SKILL.md" 2> /dev/null | wc -c | tr -d ' ' ) $( cat "$rigSkills/client-nrt/client-nrt.basic.md" 2> /dev/null | wc -c | tr -d ' ' ) $( cat "$rigWs/.local/.agents/keeper-plain.agent.env" 2> /dev/null | wc -c | tr -d ' ' ) $( cat "$rigLinkedFile" 2> /dev/null | wc -c | tr -d ' ' )" "0 0 0 0"
rigSendOut client-nrt CRIG00001 --address-to keeper-plain
rigAssert "unreadable skill, basic, scope and linked-index files change nothing: external" "$rigRc $( rigText )" '0 🐭 *_Magic Vane_* @dispatchr → 🔨 *_keeper-plain_* @scopedplain.\nRIG-BODY'
rigSend keeper-myx magic-team --address-to keeper-plain
rigAssert "and internal"                                                   "$rigRc $( rigText )" '0 🔧 *_keeper-myx_* @forge (console) → 🔨 *_keeper-plain_* @scopedplain.\nRIG-BODY'
rigAssert "and no message names a skill file or a basic file as unreadable" "$( LC_ALL=C grep -c -E 'SKILL[.]md|[.]basic[.]md' "$rigTmp/err" || : )" 0
chmod 644 "$rigSkills"/*/SKILL.md "$rigSkills"/*/*.basic.md "$rigWs/.local/.agents/$rigPersona.agent.env" "$rigWs/.local/.agents/client-sou.agent.env" "$rigWs/.local/.agents/keeper-plain.agent.env" "$rigLinkedFile" || :
rigWorldPlain
rm -f "$rigSkills/keeper-myx/keeper-myx.basic.md" "$rigSkills/keeper-myx/SKILL.md"
rigSend client-nrt keeper-myx
rigAssert "a member target is a directory test: with no skill files of its own it is still that member's DM, which a client reaches as our own team's bot" "$rigRc $( rigPosts ) $( rigPostToken )" "0 1 rig-bot-token-TEAM"
rigWorld

echo "-- 14. the build output --"
rigWorld
rigBullets keeper-w2 'Wren Skinner.' wren 🔧 ; rigSkill keeper-w2 active
rigBullets keeper-w1 'Cher.' cher 🔧
rigBullets keeper-w3 'Mary Ann Smith.' mary 🔧
rigBullets keeper-w5 'Mary Ann van der Berg' mary5 🔧
rigBullets keeper-bt '`Wren Skinner`.' bt 🔧
rigBullets keeper-prose 'Wren Skinner, the forge keeper of the old tower.' prose 🔧
rigBullets keeper-quote 'Wren "Skin" ner.' quote 🔧
rigBullets keeper-noname '' noname 🔧
rigBullets keeper-aq 'Aq Name.' 'a"b' 🔧
rigBullets keeper-ab 'Ab Name.' 'bad!' 🔧
rigBullets keeper-sc 'Sc Name.' scopey 🔧
rigBullets keeper-sq 'Sq Name.' sqey 🔧
rigBullets keeper-ud 'Ud Name.' udey 🔧
rigBullets keeper-mix 'Mia.' '' 🔧
rigBullets keeper-ref '' '' '' ; rigSkill keeper-ref reference-only
rigSkill keeper-nb active
rigBullets keeper-notlinked 'Not Linked.' notlinked 🔧
rigBasic keeper-sh '- **Slack shortcode**: :hammer:' '- **Unicode character**: 🔨' '- **Name**: Hammer Hand.' '- **Alias**: `hh`.'
for rigMember in keeper-w2 keeper-w1 keeper-w3 keeper-w5 keeper-bt keeper-prose keeper-quote keeper-noname keeper-aq keeper-ab keeper-sc keeper-sq keeper-ud keeper-mix keeper-ref keeper-nb keeper-sh ; do rigLinkAdd "$rigMember" "$rigWsName" ; done
rigScopeRaw keeper-myx FIRST_NAME=Override
rigScopeRaw keeper-sc 'ALIAS=has space'
rigScopeRaw keeper-sq 'ALIAS=a"b'
rigScopeRaw keeper-ud 'FIRST_NAME=not decided yet'
mkdir -p "$rigAgentsDir"
printf 'seed-sessions\n' > "$rigAgentsDir/spawned-sessions.registry" ; printf 'seed-replies\n' > "$rigAgentsDir/pending-replies.registry" ; printf 'seed-log\n' > "$rigAgentsDir/comms-slack-send.2026-10.log"
rigSeedSum="$( cksum < "$rigAgentsDir/comms-slack-send.2026-10.log" )"
rigBuild
rigAssert "the build exits 0 and prints nothing on stdout"                 "$rigBuildRc $( rigLines "$rigTmp/build.out" )" "0 0"
## The grants index of a member set root other than the workspace's own is named by that root (AgentsToolsGrantsIndexEnsure), with its member slices.
rigGrantsRoot="${rigSkills//[!ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._-]/_}"
rigAssert "the build makes exactly the four registries, the member index, the grants index of its member set root with its member slices, the tool index, the harness's own three indexes, the common-syntax index, the local locks, the guard folder and the records stamp, and keeps the other files: the folder holds those, the seeded log and the member registry it reads" "$( ls "$rigAgentsDir" | LC_ALL=C tr '\n' ' ' )" "common-options comms-slack-send.2026-10.log grants.index.$rigGrantsRoot grants.index.$rigGrantsRoot.by-member guard-bin harness.hooks.index harness.roots.index locks mcp.servers.index members members.index members.registry pending-replies.registry spawned-sessions.records.stamp spawned-sessions.registry team-members-names.registry team-members.registry tool-index.md "
rigAssert "the seeded log is untouched, and the two session registries are rebuilt from their stores, which hold nothing here: no seeded row is left" "$( cksum < "$rigAgentsDir/comms-slack-send.2026-10.log" ) $( rigLines "$rigAgentsDir/spawned-sessions.registry" ) $( rigLines "$rigAgentsDir/pending-replies.registry" )" "$rigSeedSum 0 0"
rigAssert "the file naming rule: both new registries are <name>.registry, the earlier presentation file name is not written" "$( [ -f "$rigAgentsDir/team-members.registry" ] && printf yes || printf no ) $( [ -f "$rigAgentsDir/team-members-names.registry" ] && printf yes || printf no ) $( [ -e "$rigAgentsDir/member-presentation.index" ] && printf yes || printf no ) $( [ -e "$rigAgentsDir/member-presentation.index.registry" ] && printf yes || printf no )" "yes yes no no"
rigAssert "a plain row: member, mark, first, family, alias from the bullets" "$( rigIndexRow keeper-w2 )" 'keeper-w2|🔧|Wren|Skinner|wren'
rigAssert "the persona member's own row is an ordinary row"                "$( rigIndexRow "$rigPersona" )" "$rigPersona|🐭|Magic|Vane|dispatchr"
rigAssert "the clients' rows are the persona's"                            "$( rigIndexRow client-nrt ) $( rigIndexRow client-sou )" 'client-nrt|🐭|Magic|Vane|dispatchr client-sou|🐭|Magic|Vane|dispatchr'
rigAssert "a scope FIRST_NAME replaces the bullet's first name at build"   "$( rigIndexRow keeper-myx )" 'keeper-myx|🔧|Override|Keeper|forge'
rigAssert "a one-word Name: first name only, the family is -"              "$( rigIndexRow keeper-w1 )" 'keeper-w1|🔧|Cher|-|cher'
rigAssert "a three-word Name: first, then the rest with an underscore"     "$( rigIndexRow keeper-w3 )" 'keeper-w3|🔧|Mary|Ann_Smith|mary'
rigAssert "a Name with no final period is split the same"                  "$( rigIndexRow keeper-w5 )" 'keeper-w5|🔧|Mary|Ann_van_der_Berg|mary5'
rigAssert "a Name in backticks has them removed"                           "$( rigIndexRow keeper-bt )" 'keeper-bt|🔧|Wren|Skinner|bt'
rigAssert "a prose Name line is absent: first and family -"                "$( rigIndexRow keeper-prose )" 'keeper-prose|🔧|-|-|prose'
rigAssert "a Name holding double quotes is absent"                         "$( rigIndexRow keeper-quote )" 'keeper-quote|🔧|-|-|quote'
rigAssert "no Name line is absent"                                         "$( rigIndexRow keeper-noname )" 'keeper-noname|🔧|-|-|noname'
rigAssert "an Alias with a double quote is absent"                         "$( rigIndexRow keeper-aq )" 'keeper-aq|🔧|Aq|Name|-'
rigAssert "an Alias that is no handle is absent"                           "$( rigIndexRow keeper-ab )" 'keeper-ab|🔧|Ab|Name|-'
rigAssert "a scope ALIAS with a space is stored -, though the bullet was good" "$( rigIndexRow keeper-sc )" 'keeper-sc|🔧|Sc|Name|-'
rigAssert "a scope ALIAS with a double quote is stored -"                  "$( rigIndexRow keeper-sq )" 'keeper-sq|🔧|Sq|Name|-'
rigAssert "a scope first name of not decided yet is stored -, the bullet is not used instead" "$( rigIndexRow keeper-ud )" 'keeper-ud|🔧|-|Name|udey'
rigAssert "no Alias line and a one-word Name: the mark, and two dashes after the first name" "$( rigIndexRow keeper-mix )" 'keeper-mix|🔧|Mia|-|-'
rigAssert "a reference-only member with nothing: every field -"            "$( rigIndexRow keeper-ref )" 'keeper-ref|-|-|-|-'
rigAssert "a linked member with only a SKILL.md and no basic.md: all dashes" "$( rigIndexRow keeper-nb )" 'keeper-nb|-|-|-|-'
rigAssert "a member with a shortcode and a unicode character: the shortcode is the mark" "$( rigIndexRow keeper-sh )" 'keeper-sh|:hammer:|Hammer|Hand|hh'
rigAssert "a member with bullets but no path in this workspace has no row in either file" "$( LC_ALL=C grep -c 'keeper-notlinked' "$rigNamesFile" "$rigMembersFile" | LC_ALL=C tr '\n' ' ' )" "$rigNamesFile:0 $rigMembersFile:0 "
rigAssert "the row count: one per member linked in this workspace, in both files" "$( rigLines "$rigNamesFile" ) $( rigLines "$rigMembersFile" )" "21 21"
rigAssert "every names row has exactly five whitespace-separated fields, no header" "$( LC_ALL=C awk 'NF != 5 { bad++ ; } END { print bad + 0 ; }' "$rigNamesFile" )" 0
rigAssert "every team-members row has exactly four"                        "$( LC_ALL=C awk 'NF != 4 { bad++ ; } END { print bad + 0 ; }' "$rigMembersFile" )" 0
rigAssert "a team-members row is member, workspace, link kind, path"       "$( LC_ALL=C grep '^client-nrt ' "$rigMembersFile" )" "client-nrt $rigWsName source-symlink myx/pkg/skillset/client-nrt"
rigAssert "the decoy SKILL.md names are in no row"                         "$( LC_ALL=C grep -c -i 'decoy' "$rigNamesFile" || : )" 0
rigAssert "the warnings are in the package style on stderr, seventeen in all, and no error, no earlier style" "$( LC_ALL=C grep -c '^⚠️ WARNING: DistroAgentsTools --make-agents-indices: member ' "$rigTmp/build.err" || : ) $( LC_ALL=C grep -c 'ERROR: DistroAgentsTools' "$rigTmp/build.err" || : ) $( LC_ALL=C grep -c '🙋' "$rigTmp/build.err" || : )" "17 0 0"
rigAssert "every warning ends with the bullets hint, and none says SKILL.md"  "$( LC_ALL=C grep -c 'WARNING: .* is missing or not valid in its basic.md (a Name bullet of plain words, or its scope key)$' "$rigTmp/build.err" || : ) $( LC_ALL=C grep 'WARNING' "$rigTmp/build.err" | LC_ALL=C grep -c 'SKILL.md' || : )" "17 0"
rigAssert "a one-word Name warns for the family name only"                 "$( rigWarnsOf 'member keeper-w1: required field family-name' ) $( rigWarnsOf 'member keeper-w1: required field first-name' )" "1 0"
rigAssert "a prose Name warns for both names, and so does a quoted one and a missing one" "$( rigWarnsOf 'member keeper-prose: required field' ) $( rigWarnsOf 'member keeper-quote: required field' ) $( rigWarnsOf 'member keeper-noname: required field' )" "2 2 2"
rigAssert "a bad Alias bullet warns once, so does a bad scope alias, and the scope first name"  "$( rigWarnsOf 'member keeper-aq: required field alias' ) $( rigWarnsOf 'member keeper-ab: required field alias' ) $( rigWarnsOf 'member keeper-sc: required field alias' ) $( rigWarnsOf 'member keeper-sq: required field alias' ) $( rigWarnsOf 'member keeper-ud: required field first-name' )" "1 1 1 1 1"
rigAssert "a member lacking family-name and alias warns for each"          "$( rigWarnsOf 'member keeper-mix: required field family-name' ) $( rigWarnsOf 'member keeper-mix: required field alias' )" "1 1"
rigAssert "a linked member with no basic.md warns for all three"           "$( rigWarnsOf 'member keeper-nb: required field' )" 3
rigAssert "no warning for the reference-only member, the plain ones, the clients or the persona" "$( LC_ALL=C grep -c -E 'member (keeper-ref|keeper-w2|keeper-w3|keeper-w5|keeper-bt|keeper-sh|keeper-myx|client-nrt|client-sou|magic-coordinator):' "$rigTmp/build.err" || : ) $( rigWarnsOf 'persona member' )" "0 0"
rigAssert "a note per file on stderr: the path and the row count"          "$( rigN "$rigTmp/build.err" "# DistroAgentsTools $rigOpName: wrote $rigMembersFile (21 rows)" ) $( rigN "$rigTmp/build.err" "# DistroAgentsTools $rigOpName: wrote $rigNamesFile (21 rows)" )" "1 1"
rigSum="$( cat "$rigMembersFile" "$rigNamesFile" | cksum )"
rigBuild extra
rigAssert "a word that is none of its names is refused: exit 1, named, nothing on stdout" "$rigBuildRc $( rigN "$rigTmp/build.err" "ERROR: DistroAgentsTools $rigOpName: 'extra' is none of what it builds -- nothing was built." ) $( rigLines "$rigTmp/build.out" )" "1 1 0"
rigAssert "and both registries are as they were"                           "$( cat "$rigMembersFile" "$rigNamesFile" | cksum )" "$rigSum"
rigLinkDrop keeper-w1 ; rigLinkDrop keeper-w3
rigAgentsEntries="$( ls "$rigAgentsDir" | LC_ALL=C awk 'END { print NR ; }' )"
rigBuild
rigAssert "a rebuild is whole: a member that lost its path has no row in either file, the others stay" "$( rigIndexRow keeper-w1 )$( LC_ALL=C grep -c 'keeper-w3' "$rigMembersFile" || : ) $( rigLines "$rigNamesFile" ) $( rigLines "$rigMembersFile" )" "0 19 19"
## A build records no refusal of its own member probes, so it makes no session store: no session folder is in the listing.
rigAssert "control: the same build prints no error and no leftover temporary file" "$rigBuildRc $( LC_ALL=C grep -c 'ERROR: DistroAgentsTools' "$rigTmp/build.err" || : ) $( ls "$rigAgentsDir" | LC_ALL=C awk 'END { print NR ; }' )" "0 0 $rigAgentsEntries"
cp "$rigLinkedFile" "$rigTmp/linked.keep"
rm -rf "$rigAgentsDir" ; printf 'not a directory\n' > "$rigAgentsDir"
rigBuild
rigAssert "registries that cannot be written (the folder is a file): exit 1, each path named, nothing on stdout" "$rigBuildRc $( rigN "$rigTmp/build.err" "ERROR: DistroAgentsTools $rigOpName: could not write $rigMembersFile" ) $( rigN "$rigTmp/build.err" "ERROR: DistroAgentsTools $rigOpName: could not write $rigNamesFile" ) $( rigLines "$rigTmp/build.out" )" "1 1 1 0"
rm -f "$rigAgentsDir" ; mkdir -p "$rigAgentsDir" ; chmod 555 "$rigAgentsDir" || :
rigBuild
rigAssert "a folder that cannot be written into: exit 1, each path named"  "$rigBuildRc $( rigN "$rigTmp/build.err" "could not write $rigMembersFile" ) $( rigN "$rigTmp/build.err" "could not write $rigNamesFile" )" "1 1 1"
rigAssert "and it left no file"                                            "$( ls "$rigAgentsDir" | LC_ALL=C awk 'END { print NR ; }' )" 0
chmod 755 "$rigAgentsDir" || :
cp "$rigTmp/linked.keep" "$rigLinkedFile"
rigBuild
rigAssert "control: once writable the same build exits 0 and writes both"  "$rigBuildRc $( [ -s "$rigNamesFile" ] && printf written || printf missing ) $( [ -s "$rigMembersFile" ] && printf written || printf missing )" "0 written written"
rigWorld

echo "-- 15. the team-members registry holds this workspace's members only --"
rigWorld
rigBullets keeper-both 'Both Member.' bothy 🔧 ; rigBullets keeper-away 'Away Member.' awayy 🔧
rigBullets keeper-prefix 'Pre Fix.' prefixy 🔧 ; rigBullets keeper-suffix 'Suf Fix.' suffixy 🔧
rigLinkAdd keeper-both "$rigWsName" 'myx/here/skillset/keeper-both'
rigLinkAdd keeper-both other-ws 'OTHERPATH/keeper-both'
rigLinkAdd keeper-away other-ws 'OTHERPATH/keeper-away'
rigLinkAdd keeper-prefix "$rigWsName-x" 'OTHERPATH/keeper-prefix'
rigLinkAdd keeper-suffix "x$rigWsName" 'OTHERPATH/keeper-suffix'
printf '# a comment line\n\n' >> "$rigLinkedFile"
rigBuild
rigAssert "a member in this and another workspace has one row, with this workspace's path" "$( LC_ALL=C grep '^keeper-both ' "$rigMembersFile" )" "keeper-both $rigWsName source-symlink myx/here/skillset/keeper-both"
rigAssert "a member in another workspace only has no row in either file"   "$( LC_ALL=C grep -c 'keeper-away' "$rigMembersFile" "$rigNamesFile" | LC_ALL=C tr '\n' ' ' )" "$rigMembersFile:0 $rigNamesFile:0 "
rigAssert "a workspace whose name only starts or ends with this one's gets no row" "$( LC_ALL=C grep -c -E 'keeper-(prefix|suffix)' "$rigMembersFile" "$rigNamesFile" | LC_ALL=C tr '\n' ' ' )" "$rigMembersFile:0 $rigNamesFile:0 "
rigAssert "nothing in either file names the other workspace or a path of it" "$( LC_ALL=C grep -c -E 'OTHERPATH|other-ws' "$rigMembersFile" "$rigNamesFile" | LC_ALL=C tr '\n' ' ' )" "$rigMembersFile:0 $rigNamesFile:0 "
rigAssert "the names row of the shared member is there once"               "$( rigIndexRow keeper-both )" 'keeper-both|🔧|Both|Member|bothy'
rigAssert "the other members' rows are the four of the world and the one shared member, in both files" "$( rigLines "$rigMembersFile" ) $( rigLines "$rigNamesFile" )" "5 5"
rm -f "$rigLinkedFile"
rigBuild
rigAssert "with no linked-members index at all both registries are empty and the build succeeds" "$rigBuildRc $( rigLines "$rigMembersFile" ) $( rigLines "$rigNamesFile" ) $( [ -f "$rigMembersFile" ] && [ -f "$rigNamesFile" ] && printf files || printf missing )" "0 0 0 files"
rigWorld

echo "-- 16. a value in a scope that cannot be stored is -, warned about --"
rigScopeBad(){ ## label, member, KEY=value line, the field named in the warning
	rigWorldPlain ; rigScopeRaw "$2" "$3" ; rigBuild
	rigAssert "$1: the field is - in the row and the build warns once, exit 0" "$rigBuildRc $( rigDashes "$2" ) $( rigWarnsOf "indices: member $2: required field $4 is missing or not valid in its basic.md" )" "0 1 1"
}
rigBadValues=( 'a"b' 'a\b' "a$( printf '\001' )b" "a$( printf '\302\205' )b" 'a_b' '"Magic"' "'Magic'" )
rigBadNames=( 'a double quote' 'a backslash' 'a control byte' 'a C1 control byte (C2 85)' 'an underscore' 'double quotes around it' 'single quotes around it' )
rigAt=0
for rigValue in "${rigBadValues[@]}" ; do
	rigScopeBad "persona FIRST_NAME with ${rigBadNames[$rigAt]}" "$rigPersona" "FIRST_NAME=$rigValue" first-name
	rigAssert "persona FIRST_NAME with ${rigBadNames[$rigAt]}: the persona warns, and the clients' rows are dashes" "$( rigWarnsOf "persona member $rigPersona: required field first-name" ) $( rigIndexRow client-nrt )" "1 client-nrt|-|-|-|-"
	rigSendOut client-nrt CRIG00001
	rigAssert "persona FIRST_NAME with ${rigBadNames[$rigAt]}: the external send refuses, nothing sent" "$rigRc $( rigN "$rigTmp/err" "missing first-name, family-name, alias; nothing was sent" ) $( rigNoCalls ) $( rigNoBodies )" "1 1 0 0"
	rigAt=$(( rigAt + 1 ))
done
rigScopeBad "persona FAMILY_NAME with a quote" "$rigPersona" 'FAMILY_NAME=Q"u' family-name
rigScopeBad "persona ALIAS with a space" "$rigPersona" 'ALIAS=a b' alias
rigScopeBad "persona ALIAS starting with a dash" "$rigPersona" 'ALIAS=-dash' alias
rigScopeBad "persona ALIAS with a double quote" "$rigPersona" 'ALIAS=a"b' alias
rigScopeBad "persona ALIAS with a slash" "$rigPersona" 'ALIAS=a/b' alias
rigSendOut client-nrt CRIG00001
rigAssert "persona ALIAS with a slash: the external send refuses, no fallback to the bullet alias" "$rigRc $( rigNoCalls ) $( rigBodyHas 'dispatchr' )" "1 0 0"
rigScopeBad "an ordinary member's ALIAS with a space" keeper-myx 'ALIAS=a b' alias
rigAssert "and its own warning is the member one, the clients' rows are untouched" "$( rigWarnsOf 'persona member' ) $( rigIndexRow client-nrt )" '0 client-nrt|🐭|Magic|Vane|dispatchr'
rigSend keeper-myx magic-team
rigAssert "an ordinary sender with an alias stored -: its member name, its mark, sent" "$rigRc $( rigText )" '0 🔧 *_keeper-myx_* (console) → this conversation.\nRIG-BODY'
rigWorldPlain ; rigScope "$rigPersona" 'FIRST_NAME=' 'ALIAS='
rigAssert "sibling: an empty scope value is unset, the bullets apply, no warning" "$( rigIndexRow client-nrt ) $( LC_ALL=C grep -c 'WARNING' "$rigTmp/build.err" || : )" 'client-nrt|🐭|Magic|Vane|dispatchr 0'
rigSendOut client-nrt CRIG00001
rigAssert "sibling: and the external send goes out"                        "$rigRc $( rigText )" '0 🐭 *_Magic Vane_* @dispatchr → this conversation.\nRIG-BODY'
rigWorldPlain ; rigScope "$rigPersona" FIRST_NAME=Alexa ALIAS=pr.manager
rigAssert "sibling: valid values are stored, no warning"                   "$( rigIndexRow client-nrt ) $( LC_ALL=C grep -c 'WARNING' "$rigTmp/build.err" || : )" 'client-nrt|🐭|Alexa|Vane|pr.manager 0'
rigSendOut client-nrt CRIG00001
rigAssert "sibling: and they are what the external send shows"             "$rigRc $( rigText )" '0 🐭 *_Alexa Vane_* @pr.manager → this conversation.\nRIG-BODY'
rigWorldPlain ; rigScope "$rigPersona" 'FIRST_NAME=Mary Ann'
rigAssert "sibling: a scope first name with a space is valid, stored with an underscore" "$( rigIndexRow client-nrt ) $( LC_ALL=C grep -c 'WARNING' "$rigTmp/build.err" || : )" 'client-nrt|🐭|Mary_Ann|Vane|dispatchr 0'
rigSendOut client-nrt CRIG00001
rigAssert "sibling: and it reads back with the space"                      "$( rigText )" '🐭 *_Mary Ann Vane_* @dispatchr → this conversation.\nRIG-BODY'

echo "-- 17. non-client members are unchanged: their own bullets and their own scope --"
rigWorldPlain ; rigScope keeper-plain ALIAS=kplain ; rigScope keeper-myx ALIAS=kmyx
rigSend keeper-myx magic-team
rigAssert "an ordinary member's scope alias is its internal sender alias, the member name unchanged" "$( rigText )" '🔧 *_keeper-myx_* @kmyx (console) → this conversation.\nRIG-BODY'
rigSend keeper-myx magic-team --address-to keeper-plain
rigAssert "an addressee with no Slack account shows its scope alias"       "$( rigText )" '🔧 *_keeper-myx_* @kmyx (console) → 🔨 *_keeper-plain_* @kplain.\nRIG-BODY'
rigAssert "the persona's row and the clients' are not touched by them"     "$( rigIndexRow "$rigPersona" ) $( rigIndexRow client-nrt )" "$rigPersona|🐭|Magic|Vane|dispatchr client-nrt|🐭|Magic|Vane|dispatchr"
rigWorldPlain ; rigScope keeper-plain ALIAS=kplain
rigSend keeper-myx magic-team
rigAssert "control: another member's alias is untouched by it"             "$( rigText )" '🔧 *_keeper-myx_* @forge (console) → this conversation.\nRIG-BODY'
rigWorldPlain ; rigScope keeper-myx FIRST_NAME=Alexa FAMILY_NAME=Quill
rigAssert "a non-client's own scope names replace its bullets'; the persona is not read for it" "$( rigIndexRow keeper-myx ) $( rigIndexRow "$rigPersona" )" "keeper-myx|🔧|Alexa|Quill|forge $rigPersona|🐭|Magic|Vane|dispatchr"
rigWorldPlain ; rigScope "$rigPersona" FIRST_NAME=Alexa FAMILY_NAME=Quill ALIAS=pr.manager
rigAssert "a persona override does not reach a non-client member"          "$( rigIndexRow keeper-myx ) $( rigIndexRow keeper-plain )" 'keeper-myx|🔧|Forge|Keeper|forge keeper-plain|🔨|Plain|Keeper|plainalias'
rigWorldPlain
for rigName in "Zoë" "Борис" "Ünal" ; do
	rigScope "$rigPersona" "FIRST_NAME=$rigName"
	rigSendOut client-nrt CRIG00001
	rigAssert "$rigName in the persona's FIRST_NAME: in the text, exactly" "$rigRc $( rigText )" "0 🐭 *_$rigName Vane_* @dispatchr → this conversation.\\nRIG-BODY"
	rigAssert "$rigName in the persona's FIRST_NAME: in the blocks, exactly" "$( rigBodyHas "\"text\":\"$rigName Vane\",\"style\":{\"bold\":true,\"italic\":true}" )" 1
	rigWorldPlain
done

echo "-- 17b. the Name shapes of the persona's bullet --"
rigShape(){ ## label, Name text as written (empty: no line), first, family, warnings (fields missing)
	rigWorld ; rigBullets "$rigPersona" "$2" dispatchr 🐭 ; rigBuild
	rigAssert "$1: the persona's own row"                                  "$( rigIndexRow "$rigPersona" )" "$rigPersona|🐭|$3|$4|dispatchr"
	rigAssert "$1: warnings, as the persona and as a member"               "$( rigWarnsOf "persona member $rigPersona: required field" ) $( rigWarnsOf "indices: member $rigPersona: required field" )" "$5 $5"
	rigSendOut client-nrt CRIG00001
	if [ "$5" = 0 ] ; then
		rigAssert "$1: the clients' rows are the persona's, and the external header is the name read back" "$( rigIndexRow client-nrt ) $rigRc $( rigText )" "client-nrt|🐭|$3|$4|dispatchr 0 🐭 *_$3 ${4//_/ }_* @dispatchr → this conversation.\\nRIG-BODY"
	else
		rigAssert "$1: the clients' rows are dashes, the external send refused with nothing posted" "$( rigIndexRow client-nrt ) $rigRc $( rigNoCalls )" "client-nrt|-|-|-|- 1 0"
	fi
}
rigShape "two words with a final period" 'Magic Vane.' Magic Vane 0
rigShape "two words, no period" 'Magic Vane' Magic Vane 0
rigShape "one word with a period" 'Magic.' Magic - 1
rigShape "one word" 'Magic' Magic - 1
rigShape "three words" 'Mary Ann Smith.' Mary Ann_Smith 0
rigShape "a hyphenated word and an apostrophe" "Jean-Luc D'Arc." Jean-Luc D\'Arc 0
rigShape "in backticks" '`Magic Vane`.' Magic Vane 0
rigShape "a prose line with a comma" 'Magic Vane, the dispatcher.' - - 2
rigShape "a prose line with a bracket" 'Magic Vane (the dispatcher).' - - 2
rigShape "a prose line with a second sentence" 'Magic Vane. The dispatcher.' - - 2
rigShape "a double space" 'Magic  Vane.' - - 2
rigShape "a colon" 'Magic: Vane' - - 2
rigShape "an at sign" 'Magic V@ne.' - - 2
rigShape "no Name line" '' - - 2
rigShape "a localised name" 'Zauberer Müller.' Zauberer Müller 0
rigWorld

echo "-- 17c. an Alias bullet with a space or a quote --"
rigWorld ; rigBullets keeper-as 'As Name.' 'bad alias' 🔧 ; rigLinkAdd keeper-as "$rigWsName" ; rigBuild
rigAssert "an Alias bullet with a space is cut at the space by the marks function, which stays as it was: the first word is the alias" "$( rigIndexRow keeper-as )" 'keeper-as|🔧|As|Name|bad'
rigAssert "and does not warn, because what the registry reads is the marks function's output" "$( rigWarnsOf 'member keeper-as:' )" 0
rigWorld ; rigBullets "$rigPersona" 'Magic Vane.' 'dis"patchr' 🐭 ; rigBuild
rigAssert "a persona Alias bullet with a double quote is absent, and the clients' rows are dashes" "$( rigIndexRow "$rigPersona" ) $( rigIndexRow client-nrt )" "$rigPersona|🐭|Magic|Vane|- client-nrt|-|-|-|-"
rigWorld

echo "-- 18. static: the send reads team-members-names, the persona is named in one place --"
rigNamers(){ ## file, pattern -- the functions holding a non-comment line that matches the pattern, one line, sorted
	LC_ALL=C awk -v pat="$2" '/^case "\$1" in/ { fn = "(send dispatcher arm)" ; } /^[A-Za-z0-9_]+\(\)[ \t]*\{/ { fn = $1 ; sub(/\(\).*/, "", fn) ; } $0 ~ pat && $0 !~ /^[ \t]*#/ && fn != "" { print fn ; }' "$1" | LC_ALL=C sort -u | LC_ALL=C tr '\n' ' '
}
rigFnCut(){ ## file, function name -- that function's text, from its first line to its closing brace
	LC_ALL=C awk -v name="$2" 'index( $0, name "(){" ) == 1 { on = 1 ; } on { print ; } on && /^}/ { exit ; }' "$1"
}
rigAssert "the Slack include names no basic.md path in code"               "$( rigNamers "$rigInclude" '[.]basic[.]md' )" ""
rigAssert "the registries include names a basic.md path in the marks function and the Name bullet function only" "$( rigNamers "$rigRegInclude" '[.]basic[.]md' )" "AgentsToolsCommsSlackMemberMarks AgentsToolsRegistryMemberNameBullet "
rigAssert "the registries include reads a member's scope in one function only" "$( rigNamers "$rigRegInclude" '--agents-config-option' )" "AgentsToolsRegistryMemberNamesRead "
rigAssert "the Slack include names no presentation scope key at all"       "$( LC_ALL=C grep -c -E 'FIRST_NAME|FAMILY_NAME|--select[ \"]*ALIAS' "$rigInclude" || : )" 0
printf 'F(){\n\tx="$d/.basic.md"\n}\nG(){\n\ty="$d/.basic.md"\n}\n# the .basic.md again in a comment\n' > "$rigTmp/sample.include"
rigAssert "control: a sample with two functions naming a basic.md is caught, a comment is not" "$( rigNamers "$rigTmp/sample.include" '[.]basic[.]md' )" "F G "
rigReadFn="$( rigFnCut "$rigInclude" AgentsToolsCommsSlackMemberPresentation )"
rigAssert "control: the presentation function was cut out of the include"  "$( printf '%s\n' "$rigReadFn" | LC_ALL=C grep -c '^AgentsToolsCommsSlackMemberPresentation(){' || : )" 1
rigAssert "the presentation function names the names registry, once"       "$( printf '%s\n' "$rigReadFn" | LC_ALL=C grep -c "$rigNamesName" || : )" 1
rigAssert "and no skill file, basic file, scope file, linked index or config read" "$( printf '%s\n' "$rigReadFn" | LC_ALL=C grep -v '^[[:space:]]*#' | LC_ALL=C grep -c -E 'SKILL[.]md|basic[.]md|agent[.]env|config-option|--select|linked|team-members[.]|AgentsToolsRegistryTeamMembersRows' || : )" 0
rigAssert "control: the same pattern does find those in the names read function" "$( [ "$( rigFnCut "$rigRegInclude" AgentsToolsRegistryMemberNamesRead | LC_ALL=C grep -v '^[[:space:]]*#' | LC_ALL=C grep -c -E 'config-option|--select' || : )" -gt 0 ] && printf found || printf blind )" found
rigAssert "the persona member is assigned once in the registries include, as a whole line" "$( LC_ALL=C grep -c -x "registryPersonaMember=\"$rigPersona\"" "$rigRegInclude" || : ) $( LC_ALL=C grep -c '^registryPersonaMember=' "$rigRegInclude" || : )" "1 1"
rigAssert "and its literal name is written nowhere else in the registries include code" "$( LC_ALL=C grep -v '^[[:space:]]*#' "$rigRegInclude" | LC_ALL=C grep -c -F -- "$rigPersona" || : )" 1
rigAssert "the client branch names the constant, not a member: no literal member name in the Rows function" "$( rigFnCut "$rigRegInclude" AgentsToolsRegistryTeamMembersNamesRows | LC_ALL=C grep -v '^[[:space:]]*#' | LC_ALL=C sed -e 's/"magic-team"//g' -e 's/"human-owner"//g' | LC_ALL=C grep -c -E '(magic|keeper|partner)-[a-z]' || : ) $( [ "$( rigFnCut "$rigRegInclude" AgentsToolsRegistryTeamMembersNamesRows | LC_ALL=C grep -c 'registryPersonaMember' || : )" -gt 0 ] && printf names-it || printf blind )" "0 names-it"
rigAssert "the Slack include holds no assignment of it"                    "$( LC_ALL=C grep -c -E 'registryPersonaMember=' "$rigInclude" || : )" 0
printf 'registryPersonaMember="a"\nregistryPersonaMember="b"\n' > "$rigTmp/sample.include"
rigAssert "control: a sample with two assignments counts two"              "$( LC_ALL=C grep -c '^registryPersonaMember=' "$rigTmp/sample.include" || : )" 2
rigAssert "the earlier index include, its file name, its functions and its builder are gone" "$( cat "$rigHere"/*/*.include | LC_ALL=C grep -c -E 'member-presentation|AgentsToolsMemberIndex|AgentsTools[.]MemberIndex|slackPersonaMember|AgentsToolsCommsSlackPersonaMarks|AgentsToolsCommsSlackMemberDefaults|AgentsToolsCommsSlackPresentationInvalid|AgentsToolsCommsSlackMemberName' || : ) $( [ -e "$rigHere/AgentsTools.MemberIndex.include" ] && printf present || printf absent ) $( [ -e "$rigHere/AgentsToolsCommsSlackMemberName.awk" ] && printf present || printf absent ) $( [ -e "$rigPackage/builders/source-prepare/1000-make-member-index.sh" ] && printf present || printf absent )" "0 absent absent absent"
rigAssert "control: the same read of all includes does find a function that is there" "$( cat "$rigHere"/*/*.include | LC_ALL=C grep -c -E 'AgentsToolsCommsSlackMemberPresentation|AgentsToolsRegistryAgentsIndicesBuild' | LC_ALL=C awk '{ print ( $1 > 0 ) ? "found" : "blind" ; }' )" found
rigAssert "the marks function is defined in the registries include, not the Slack include" "$( LC_ALL=C grep -c '^AgentsToolsCommsSlackMemberMarks(){' "$rigRegInclude" || : ) $( LC_ALL=C grep -c '^AgentsToolsCommsSlackMemberMarks(){' "$rigInclude" || : )" "1 0"

echo "-- 19. the two call places of the build --"
rigBuilder="$rigPackage/builders/source-prepare/$rigBuilderName"
rigLocalTools="$MDLT_ORIGIN/myx/myx.distro-.local/sh-scripts/DistroLocalTools.fn.sh"
rigMakeInclude="$( ls "$rigHere"/*/AgentsTools.Make.include 2> /dev/null | sed -n 1p )" || :
rigAssert "the builder is in builders/source-prepare of the agents package" "$( [ -f "$rigBuilder" ] && printf present || printf absent ) $( ls "$rigPackage/builders" )" "present source-prepare"
rigAssert "and nothing of it is under sh-lib"                              "$( [ -e "$rigHere/builders" ] && printf present || printf absent ) $( ls "$rigHere" | LC_ALL=C grep -c -F -- "$rigBuilderName" || : )" "absent 0"
rigAssert "the builder runs the build once, as the bare agents script name, with no name of a part"  "$( rigN "$rigBuilder" "DistroAgentsTools.fn.sh" ) $( LC_ALL=C grep -c -x -F -- "DistroAgentsTools.fn.sh $rigBuilderCall" "$rigBuilder" || : )" "1 1"
rigAssert "the Local Tools script holds no call of the build, in any spelling" "$( LC_ALL=C grep -c -E -- 'make-agents-indices|1201-agents-indices|agents-indices' "$rigLocalTools" || : )" 0
rigAssert "control: the same pattern does find the build's name in a sample"  "$( printf 'x --make-agents-indices\n' > "$rigTmp/sample.sh" ; LC_ALL=C grep -c -E -- 'make-agents-indices|agents-indices' "$rigTmp/sample.sh" || : )" 1
rigWsArm="$( LC_ALL=C awk '/^\t--make-workspace-integrations\)/ { on = 1 ; } on { print ; } on && /^\t;;/ { exit ; }' "$rigMakeInclude" )"
rigAssert "control: the make-workspace-integrations arm was cut out of the Make include, with its two calls of the install, one a part" "$( printf '%s\n' "$rigWsArm" | LC_ALL=C grep -c -F -- '--install-workspace-integrations' || : )" 2
rigAssert "the arm calls the build once"                                   "$( printf '%s\n' "$rigWsArm" | LC_ALL=C grep -v '^[[:space:]]*#' | LC_ALL=C grep -c -F -- "$rigBuilderCall" || : )" 1
rigAssert "the call is a whole line, with the failure return and no \"\$@\""  "$( printf '%s\n' "$rigWsArm" | LC_ALL=C grep -c -x -F -- "$( printf '\t\t' )DistroAgentsTools $rigBuilderCall || { set +e ; return 1 ; }" || : )" 1
rigFirstCall="$( printf '%s\n' "$rigWsArm" | LC_ALL=C awk '/^\t\tDistroAgentsTools / && $2 != "--intern-directory-register" && ! lineSeen++ { print $2 ; }' )"
rigAssert "the arm starts with the places registration, which the grants read, then the console command" "$( printf '%s\n' "$rigWsArm" | LC_ALL=C awk '/^\t\tDistroAgentsTools / && ! lineSeen++ { print $2 ; }' ) $rigFirstCall" "--intern-directory-register --make-console-command"
rigAssert "and the build comes after the part of the install that writes the member registry and after the member homes, and before the part that reads the indices" "$( printf '%s\n' "$rigWsArm" | LC_ALL=C awk '/DistroAgentsTools --install-workspace-integrations / { if ( !first ) first = NR ; else second = NR ; } /DistroAgentsTools --intern-member-home-register / { homes = NR ; } /DistroAgentsTools --make-(harness|agents)-indices / { build = NR ; } END { print ( first && first < homes && homes < build && build < second ) ? "ordered" : "not ordered" ; }' )" ordered
rigAssert "control: a sample with the build ahead of the install is not ordered" "$( printf '\t\tDistroAgentsTools --make-harness-indices || x\n\t\tDistroAgentsTools --install-workspace-integrations "$@" || x\n\t\tDistroAgentsTools --intern-member-home-register || x\n\t\tDistroAgentsTools --install-workspace-integrations "$@" || x\n' | LC_ALL=C awk '/DistroAgentsTools --install-workspace-integrations / { if ( !first ) first = NR ; else second = NR ; } /DistroAgentsTools --intern-member-home-register / { homes = NR ; } /DistroAgentsTools --make-(harness|agents)-indices / { build = NR ; } END { print ( first && first < homes && homes < build && build < second ) ? "ordered" : "not ordered" ; }' )" "not ordered"
rigRunBuilder(){ ## agents scripts directory on the path or none -- the builder run as the source-prepare build runs it, the rig workspace as the workspace; rc in rigRc
	rigRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="${1:+$1:}$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" sh "$rigBuilder" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null || rigRc=$?
}
rigWorld ; rm -f "$rigNamesFile" "$rigMembersFile"
rigRunBuilder "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts"
rigAssert "the builder, run with the agents scripts on the path, builds both registries" "$rigRc $( [ -s "$rigMembersFile" ] && printf written || printf missing ) $( [ -s "$rigNamesFile" ] && printf written || printf missing ) $( rigIndexRow client-nrt )" '0 written written client-nrt|🐭|Magic|Vane|dispatchr'
rigAssert "and says what it builds on stderr, nothing on stdout"            "$( rigN "$rigTmp/err" 'Build: make agents indices' ) $( rigLines "$rigTmp/out" )" "1 0"
rm -f "$rigNamesFile" "$rigMembersFile"
rigRunBuilder ""
rigAssert "control: with the agents scripts not on the path the builder fails 127 and builds nothing, so the rows above measure the path" "$rigRc $( [ -e "$rigNamesFile" ] && printf written || printf none )" "127 none"

echo "-- 20. the help pair --"
rigHelpInclude="$rigHere/help/Help.DistroAgentsTools.include"
rigHelpMd="$rigHere/help/Help.DistroAgentsTools.help.md"
rigSyntax="📘 syntax: DistroAgentsTools.fn.sh $rigOpName [<name>...]"
rigAssert "the syntax echo is in the help include, once, as a whole line"   "$( LC_ALL=C grep -c -x -F -- "echo \"$rigSyntax\" >&2" "$rigHelpInclude" || : )" 1
rigAssert "the syntax line is in the help.md, once, as a whole line"        "$( LC_ALL=C grep -c -x -F -- "$rigSyntax" "$rigHelpMd" || : )" 1
rigAssert "the help.md has the operation's entry, once, under its own heading line" "$( LC_ALL=C grep -c -x -F -- "$( printf '\t\t%s [<name>...]' "$rigOpName" )" "$rigHelpMd" || : )" 1
rigAssert "control: a sample holding the syntax line twice counts two"      "$( printf '%s\n%s\n' "$rigSyntax" "$rigSyntax" > "$rigTmp/sample.md" ; LC_ALL=C grep -c -x -F -- "$rigSyntax" "$rigTmp/sample.md" || : )" 2

echo "-- 21. the keys are accepted by the config writer, in any locale --"
rigWorld
rigUpsert(){ ## locale, member, key, value -- one --upsert-from-stdin; rc in rigRc
	rigRc=0
	( cd "$rigWs" && printf '%s' "$4" | env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" LC_ALL="$1" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" \
		bash "$rigTool" --agents-config-option "$2" --upsert-from-stdin "$3" ) > "$rigTmp/up.out" 2> "$rigTmp/up.err" || rigRc=$?
}
rigSelect(){ ## locale, member, key
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" LC_ALL="$1" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" \
		bash "$rigTool" --agents-config-option "$2" --select "$3" 2> /dev/null )
}
for rigLocale in C en_US.UTF-8 ; do
	for rigKey in FIRST_NAME FAMILY_NAME ALIAS ; do
		rigUpsert "$rigLocale" "$rigPersona" "$rigKey" "Val$rigKey"
		rigAssert "[$rigLocale] $rigKey is accepted, the key is in the scope file, and --select returns it" "$rigRc $( LC_ALL=C grep -c "^$rigKey=Val$rigKey\$" "$rigWs/.local/.agents/$rigPersona.agent.env" || : ) $( rigSelect "$rigLocale" "$rigPersona" "$rigKey" )" "0 1 Val$rigKey"
	done
	rigUpsert "$rigLocale" "$rigPersona" FIRST_NAME ''
	rigAssert "[$rigLocale] control: an empty value is refused and the stored value is kept" "$( [ "$rigRc" -ne 0 ] && printf refused || printf accepted ) $( rigSelect "$rigLocale" "$rigPersona" FIRST_NAME )" "refused ValFIRST_NAME"
done

echo "-- 18. a member with no person name by design is not warned about --"
rigWorld
rigBullets magic-team 'The Conclave is the name of the team, a prose line.' conclave ⚛️ ; rigSkill magic-team active
rigBullets human-owner '' '' '' ; rigSkill human-owner active
rigBullets keeper-w1 'Cher.' cher 🔧
for rigMember in magic-team human-owner keeper-w1 ; do rigLinkAdd "$rigMember" "$rigWsName" ; done
rigBuild
rigAssert "magic-team and human-owner have rows, with dashes for the names the bullets do not give" "$( rigIndexRow magic-team ) $( rigIndexRow human-owner )" 'magic-team|⚛️|-|-|conclave human-owner|-|-|-|-'
rigAssert "and no warning names either of them, active or not"             "$( rigWarnsOf 'member magic-team:' ) $( rigWarnsOf 'member human-owner:' )" "0 0"
rigAssert "a normal member is warned, in the build's own line: the member name exactly as the roster writes it" "$( LC_ALL=C grep -c -F -x '⚠️ WARNING: DistroAgentsTools --make-agents-indices: member keeper-w1: required field family-name is missing or not valid in its basic.md (a Name bullet of plain words, or its scope key)' "$rigTmp/build.err" || : )" 1
rigWorld

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ SLACK CLIENT PERSONA CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'SLACK_CLIENT_PERSONA: OK (%d assertions, offline)\n' "$rigPasses"
