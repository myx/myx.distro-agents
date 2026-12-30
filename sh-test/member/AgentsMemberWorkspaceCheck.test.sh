#!/usr/bin/env bash
## Behavioural check, member workspace: an operation naming a member runs in the workspace it was called from, and what the root harness reads.
## Offline: stub curl and console over a fixture machine.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:=$MMDAPP/.local}"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/member-workspace-check.include.sh" || exit 1

rigWorld
rigRunIn ws-here --agents-config-option keeper-here --select WHERE ; rigRc=$?
[ "$rigRc" = 0 ] && [ "$(< "$rigTmp/out" )" = "ws-here" ] || rigRefuse "the baseline config select did not answer from the current workspace, so no row below would be measured: rc=$rigRc $( LC_ALL=C grep -m1 -E 'ERROR|WARNING' "$rigTmp/err" )"
rigResolve ws-here client-nrt RigOp ; resRc=$?
[ "$resRc" = 0 ] && [ -n "$(< "$rigTmp/resOut" )" ] || rigRefuse "the resolver is not callable on its own or does not resolve the baseline member: rc=$resRc $(< "$rigTmp/resErr" )"
rigBring ws-here keeper-there RigOp ; brRc=$?
[ "$brRc" = 0 ] && [ -n "$(< "$rigTmp/brOut" )" ] || rigRefuse "the bring is not callable on its own or does not bring the baseline member: rc=$brRc $(< "$rigTmp/brErr" )"
[ -d "$( rigView ws-there )/keeper-there" ] && [ ! -e "$( rigView ws-here )/keeper-there" ] || rigRefuse "the fixture does not hold the invited member in its own workspace's view only, so no row below would tell the two views apart"

echo "-- 1. the resolver: the current workspace first, then a source link, then the first tracked --"
rigResolve ws-here keeper-here ; resRc=$?
rigAssert "a member in the current workspace: nothing printed, no refusal"   "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [] []"
rigResolve ws-here keeper-both ; resRc=$?
rigAssert "present here and a source link elsewhere: the current workspace still wins" "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [] []"
rigResolve ws-here client-nrt ; resRc=$?
rigAssert "a member only elsewhere, a source link: that workspace's absolute path" "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [$rigTmp/work/ws-there] []"
rigResolve ws-here keeper-multi ; resRc=$?
rigAssert "in two other workspaces, the source link listed second wins over the first listed" "$resRc [$(< "$rigTmp/resOut" )]" "0 [$rigTmp/work/ws-third]"
rigResolve ws-here keeper-nosrc ; resRc=$?
rigAssert "in two other workspaces and no source link: the first tracked one"  "$resRc [$(< "$rigTmp/resOut" )]" "0 [$rigTmp/work/ws-there]"
rigResolve ws-third keeper-both ; resRc=$?
rigAssert "from another workspace the same member resolves to its source link, not to where the caller is" "$resRc [$(< "$rigTmp/resOut" )]" "0 [$rigTmp/work/ws-there]"
rigResolve ws-there keeper-here ; resRc=$?
rigAssert "and the other way: a member present only in ws-here resolves there from ws-there" "$resRc [$(< "$rigTmp/resOut" )]" "0 [$rigTmp/work/ws-here]"
rigResolve ws-there keeper-both ; resRc=$?
rigAssert "a member present in the current workspace of a second pair: no switch" "$resRc [$(< "$rigTmp/resOut" )]" "0 []"
rigAssert "a name is mapped to the tracked line whose last segment equals it, trailing slash dropped, a longer decoy name unused" "$( rigResolve ws-here client-nrt ; cat "$rigTmp/resOut" )" "$rigTmp/work/ws-there"
rigResolve ws-here keeper-pre ; resRc=$?
rigAssert "a workspace name that is only a prefix of a tracked one matches nothing: a named refusal" "$resRc [$(< "$rigTmp/resOut" )] $( rigHolding "$rigTmp/resErr" "member 'keeper-pre' is in the team members index but is present in no tracked workspace" )" "1 [] 1"
rigResolve ws-here keeper-rel ; resRc=$?
rigAssert "a relative tracked line is not a workspace path: a named refusal"   "$resRc [$(< "$rigTmp/resOut" )]" "1 []"
rigListAdd "$rigTmp/work/ws-rel" ; mkdir -p "$rigTmp/work/ws-rel"
rigResolve ws-here keeper-rel ; resRc=$?
rigAssert "accepted sibling: with an absolute line for it the same member resolves to it" "$resRc [$(< "$rigTmp/resOut" )]" "0 [$rigTmp/work/ws-rel]"
rigResolve ws-here keeper-unknown ; resRc=$?
rigAssert "a name the index does not know: not refused, nothing printed"    "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [] []"
rigResolve ws-third magic-team ; resRc=$?
rigAssert "magic-team is never resolved, though the index holds rows for it and none where it is asked for" "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [] []"
rigResolve ws-third human-owner ; resRc=$?
rigAssert "human-owner is never resolved either"                           "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [] []"
rigResolve ws-here '' ; resRc=$?
rigAssert "an empty name is not resolved"                                  "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [] []"
rigResolve ws-rig client-nrt ; resRc=$?
rigAssert "a current workspace the index has no row for never switches, whatever the member"  "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [] []"
rigResolve ws-rig keeper-nowhere ; resRc=$?
rigAssert "and not even a known member of no tracked workspace is refused there" "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [] []"
rigIndexOff
rigResolve ws-here client-nrt ; resRc=$?
rigAssert "no members index at all: nothing printed, no refusal"           "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [] []"
rigIndexOn
rigResolve ws-here client-nrt RigOpName ; resRc=$?
rigAssert "control: with the index back the same call resolves"            "$resRc [$(< "$rigTmp/resOut" )]" "0 [$rigTmp/work/ws-there]"
rigWorld

echo "-- 2. the resolver's failure rules, each with an accepted sibling, and what each message names --"
rigResolve ws-here keeper-nowhere --some-op ; resRc=$?
rigAssert "(a) a known member present in no tracked workspace: rc 1, nothing on stdout" "$resRc [$(< "$rigTmp/resOut" )]" "1 []"
rigAssert "(a) the error names the command, the operation and the member, says nothing was done, then where it was asked for from, where its workspace was looked for and the workspaces the index gives it" "$(< "$rigTmp/resErr" )" "⛔ ERROR: RigCmd --some-op: member 'keeper-nowhere' is in the team members index but is present in no tracked workspace -- nothing was done. It was asked for from $rigTmp/work/ws-here, where it is not set up, and its own workspace was looked for among the tracked workspaces of this machine ($rigTmp/home/.agents/magic-team), which hold none of: $rigTmp/work/ws-nolist"
mkdir -p "$rigTmp/work/ws-nolist" ; rigListAdd "$rigTmp/work/ws-nolist"
rigResolve ws-here keeper-nowhere ; resRc=$?
rigAssert "(a) accepted sibling: tracked and present on the machine, the same member resolves" "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [$rigTmp/work/ws-nolist] []"
rigResolve ws-here keeper-gone ; resRc=$?
rigAssert "(b) a chosen path missing on the machine: rc 1, nothing on stdout"  "$resRc [$(< "$rigTmp/resOut" )]" "1 []"
rigAssert "(b) the error names the member and the path, says nothing was done, then where it was asked for from and what the index says is in the missing workspace" "$(< "$rigTmp/resErr" )" "⛔ ERROR: RigCmd RigOp: the workspace of member 'keeper-gone' is not present on this machine: $rigTmp/work/gone/ws-gone -- nothing was done. It was asked for from $rigTmp/work/ws-here, where it is not set up, and the machine's members index says its skillset and its own access are in that workspace, which is missing."
rigResolve ws-here keeper-gonemix ; resRc=$?
rigAssert "(b) the source link is chosen and is missing, so it is a refusal rather than a quiet fall back to the other workspace" "$resRc [$(< "$rigTmp/resOut" )] $( rigHolding "$rigTmp/resErr" "not present on this machine: $rigTmp/work/gone/ws-gone" )" "1 [] 1"
mkdir -p "$rigTmp/work/gone/ws-gone"
rigResolve ws-here keeper-gone ; resRc=$?
rigAssert "(b) accepted sibling: with the directory there the same member resolves" "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [$rigTmp/work/gone/ws-gone] []"
rigResolve ws-here keeper-gonemix ; resRc=$?
rigAssert "(b) and the mixed member too, to its source link"                "$resRc [$(< "$rigTmp/resOut" )]" "0 [$rigTmp/work/gone/ws-gone]"
rigResolve ws-here keeper-unknown ; resRc=$?
rigAssert "(c) a name not in the index is not refused by the resolver, with the same lists that refuse the others" "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [] []"
rigWorld ; rm -f "$rigTmp/home/.agents/magic-team/known-workspaces.registry"
rigResolve ws-here client-nrt ; resRc=$?
rigAssert "(a) no tracked list at all: a member elsewhere is in no tracked workspace"  "$resRc [$(< "$rigTmp/resOut" )] $( rigHolding "$rigTmp/resErr" "present in no tracked workspace" )" "1 [] 1"
rigResolve ws-here keeper-here ; resRc=$?
rigAssert "(a) accepted sibling: a member present in the current workspace needs no list"  "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [] []"
rigWorld

echo "-- 3. the member's part: an invited member's skillset is brought from the workspace it is set up in, and nothing else --"
rigWorld
rigBring ws-here keeper-here ; brRc=$?
rigAssert "a member set up here brings nothing: nothing printed, no refusal" "$brRc [$(< "$rigTmp/brOut" )] [$(< "$rigTmp/brErr" )]" "0 [] []"
rigBring ws-here keeper-both ; brRc=$?
rigAssert "set up here and elsewhere too: nothing either, this workspace's own is read" "$brRc [$(< "$rigTmp/brOut" )] [$(< "$rigTmp/brErr" )]" "0 [] []"
rigBring ws-here keeper-there ; brRc=$?
rigAssert "an invited member, set up only elsewhere: that workspace's member set view, a tab, that workspace" "$brRc [$(< "$rigTmp/brOut" )] [$(< "$rigTmp/brErr" )]" "0 [$( rigView ws-there )"$'\t'"$rigTmp/work/ws-there] []"
rigPre=( "MDAT_SKILLSET_ROOT=$( rigView ws-here )" )
rigBring ws-here keeper-there ; brRc=$?
rigAssert "the same where the caller's root is this workspace's own view, by name" "$brRc [$(< "$rigTmp/brOut" )]" "0 [$( rigView ws-there )"$'\t'"$rigTmp/work/ws-there]"
rigPre=( "MDAT_SKILLSET_ROOT=$( rigView ws-there )" )
rigBring ws-here keeper-there ; brRc=$?
rigAssert "a caller that already reads the member's root is given that same root back, so nothing is left to change" "$brRc [$( LC_ALL=C cut -f1 "$rigTmp/brOut" )]" "0 [$( rigView ws-there )]"
rigPre=( "MDAT_SKILLSET_ROOT=$rigTmp/home/elsewhere/members" )
rigBring ws-here keeper-there ; brRc=$?
rigAssert "a root a caller carries is never read for an invited member: the folder is the one the member registries give, resolved per call" "$brRc [$(< "$rigTmp/brOut" )] [$(< "$rigTmp/brErr" )]" "0 [$( rigView ws-there )"$'\t'"$rigTmp/work/ws-there] []"
rigBring ws-here keeper-multi ; brRc=$?
rigAssert "and that root names neither the folder looked in nor the member: the member is brought from its source link's workspace" "$brRc [$(< "$rigTmp/brOut" )] [$(< "$rigTmp/brErr" )]" "0 [$( rigView ws-third )"$'\t'"$rigTmp/work/ws-third] []"
rigPre=()
rigBring ws-here keeper-multi ; brRc=$?
rigAssert "set up in two others: the view of the workspace the resolver names, its source link" "$brRc [$(< "$rigTmp/brOut" )]" "0 [$( rigView ws-third )"$'\t'"$rigTmp/work/ws-third]"
rigBring ws-there keeper-here ; brRc=$?
rigAssert "and the other way: in ws-there a member set up only in ws-here brings ws-here's view" "$brRc [$(< "$rigTmp/brOut" )]" "0 [$( rigView ws-here )"$'\t'"$rigTmp/work/ws-here]"
rigBring ws-here keeper-unknown ; brRc=$?
rigAssert "a name the index does not know brings nothing and is not refused" "$brRc [$(< "$rigTmp/brOut" )] [$(< "$rigTmp/brErr" )]" "0 [] []"
rigBring ws-here magic-team ; brRc=$?
rigAssert "magic-team brings nothing"                                      "$brRc [$(< "$rigTmp/brOut" )] [$(< "$rigTmp/brErr" )]" "0 [] []"
rigBring ws-rig keeper-here ; brRc=$?
rigAssert "in a workspace the index has no row for, nobody is invited: nothing brought, whoever the member" "$brRc [$(< "$rigTmp/brOut" )] [$(< "$rigTmp/brErr" )]" "0 [] []"
rm -f "$( rigView ws-there )/keeper-there"
rigBring ws-here keeper-there --some-op ; brRc=$?
rigAssert "(c) the member's directory is not in its own workspace's view: rc 1, nothing on stdout" "$brRc [$(< "$rigTmp/brOut" )]" "1 []"
rigAssert "(c) the error names the command, the operation, the member, the workspace we run from, what is missing, and where it was looked for and why there" "$(< "$rigTmp/brErr" )" "⛔ ERROR: RigCmd --some-op: member 'keeper-there' cannot be brought into the workspace this operation runs from, $rigTmp/work/ws-here: its skillset cannot be read -- nothing was done. Looked for its member directory at $( rigView ws-there )/keeper-there, in $rigTmp/work/ws-there, the workspace the machine's members index ($rigTmp/home/.agents/magic-team/members.registry) says it is set up in."
rigMemberAt ws-there keeper-there
rigBring ws-here keeper-there ; brRc=$?
rigAssert "(c) accepted sibling: set up there again, the same member is brought" "$brRc [$( LC_ALL=C cut -f1 "$rigTmp/brOut" )] [$(< "$rigTmp/brErr" )]" "0 [$( rigView ws-there )] []"
rm -f "$( rigView ws-there )/magic-team"
rigBring ws-here keeper-there --some-op ; brRc=$?
rigAssert "(d) the view of the member's workspace holds the member but not the team's own folder: rc 1, nothing on stdout" "$brRc [$(< "$rigTmp/brOut" )]" "1 []"
rigAssert "(d) the error names the command, the operation, the member, the workspace we run from, what is missing, and where it was looked for and why there" "$(< "$rigTmp/brErr" )" "⛔ ERROR: RigCmd --some-op: member 'keeper-there' cannot be brought into the workspace this operation runs from, $rigTmp/work/ws-here: the team's own folder cannot be read where its skillset is -- nothing was done. Looked for the team's directory at $( rigView ws-there )/magic-team, in $rigTmp/work/ws-there, the workspace the machine's members index ($rigTmp/home/.agents/magic-team/members.registry) says the member is set up in."
rigBring ws-there keeper-there ; brRc=$?
rigAssert "(d) called from that same workspace the member is set up here and nothing is brought, so the bring does not stop it" "$brRc [$(< "$rigTmp/brOut" )] [$(< "$rigTmp/brErr" )]" "0 [] []"
rigMemberAt ws-there magic-team
rigBring ws-here keeper-there ; brRc=$?
rigAssert "(d) accepted sibling: with the team's folder in that view again, the same member is brought" "$brRc [$( LC_ALL=C cut -f1 "$rigTmp/brOut" )] [$(< "$rigTmp/brErr" )]" "0 [$( rigView ws-there )] []"
rigBring ws-here keeper-nowhere --some-op ; brRc=$?
rigAssert "(a) a known member in no tracked workspace is stopped by the resolver's own message, once" "$brRc [$(< "$rigTmp/brOut" )] $( rigHolding "$rigTmp/brErr" "⛔ ERROR: RigCmd --some-op: member 'keeper-nowhere' is in the team members index but is present in no tracked workspace -- nothing was done." ) $( rigLines "$rigTmp/brErr" )" "1 [] 1 1"
mkdir -p "$rigTmp/work/ws-nolist" ; rigListAdd "$rigTmp/work/ws-nolist"
rigBring ws-here keeper-nowhere ; brRc=$?
rigAssert "(a) tracked and on the machine, but the member is not set up there: stopped as (c), naming that workspace's view" "$brRc [$(< "$rigTmp/brOut" )] $( rigHolding "$rigTmp/brErr" "Looked for its member directory at $( rigView ws-nolist )/keeper-nowhere, in $rigTmp/work/ws-nolist, the workspace" )" "1 [] 1"
rigMemberAt ws-nolist magic-team ; rigMemberAt ws-nolist keeper-nowhere
rigBring ws-here keeper-nowhere ; brRc=$?
rigAssert "(a) accepted sibling: tracked, on the machine and set up there, the same member is brought" "$brRc [$(< "$rigTmp/brOut" )] [$(< "$rigTmp/brErr" )]" "0 [$( rigView ws-nolist )"$'\t'"$rigTmp/work/ws-nolist] []"
rigBring ws-here keeper-gone ; brRc=$?
rigAssert "(b) a workspace missing on the machine is stopped by the resolver's own message, once" "$brRc [$(< "$rigTmp/brOut" )] $( rigHolding "$rigTmp/brErr" "⛔ ERROR: RigCmd RigOp: the workspace of member 'keeper-gone' is not present on this machine: $rigTmp/work/gone/ws-gone -- nothing was done." ) $( rigLines "$rigTmp/brErr" )" "1 [] 1 1"
rigMemberAt gone/ws-gone magic-team ; rigMemberAt gone/ws-gone keeper-gone
rigBring ws-here keeper-gone ; brRc=$?
rigAssert "(b) accepted sibling: with the workspace there and the member set up in it, the same member is brought" "$brRc [$(< "$rigTmp/brOut" )] [$(< "$rigTmp/brErr" )]" "0 [$( rigView gone/ws-gone )"$'\t'"$rigTmp/work/gone/ws-gone] []"

echo "-- 4. the dispatcher: an operation naming a member set up here is unchanged --"
rigWorld
rigRunIn ws-here --agents-config-option keeper-here --select WHERE ; rigRc=$?
rigAssert "a member in the current workspace: its own scope, no note about a workspace on stderr" "$rigRc $(< "$rigTmp/out" ) $( rigQuiet )" "0 ws-here 0"
rigRunIn ws-here --agents-config-option keeper-both --select WHERE ; rigRc=$?
rigAssert "present in both: the current workspace's scope"                 "$rigRc $(< "$rigTmp/out" )" "0 ws-here"
rigRunIn ws-rig --agents-config-option client-nrt --select WHERE ; rigRc=$?
rigAssert "from a rig workspace the index has no row for: its own scope, whoever the member" "$rigRc $(< "$rigTmp/out" )" "0 ws-rig"
rigRunIn ws-here --member-help --team-member keeper-here ; rigRc=$?
rigAssert "its skillset is read from this workspace's own view: the help names its armed file there" "$rigRc $( rigHelpNames "$( rigView ws-here )/keeper-here/keeper-here.armed.md" )" "0 1"
rigRunIn ws-here --agents-config-option keeper-unknown --select WHERE ; rigRc=$?
rigUnknownWith="$rigRc $(< "$rigTmp/out" ) $(< "$rigTmp/err" )"
rigIndexOff
rigRunIn ws-here --agents-config-option keeper-unknown --select WHERE ; rigRc=$?
rigUnknownWithout="$rigRc $(< "$rigTmp/out" ) $(< "$rigTmp/err" )"
rigIndexOn
rigAssert "a name not in the index: the operation answers exactly as with no index at all" "$rigUnknownWith" "$rigUnknownWithout"
rigRunIn ws-here --agents-config-option keeper-here --select WHERE ; rigRc=$?
rigWith="$rigRc $(< "$rigTmp/out" ) $(< "$rigTmp/err" )"
rigIndexOff
rigRunIn ws-here --agents-config-option keeper-here --select WHERE ; rigRc=$?
rigWithout="$rigRc $(< "$rigTmp/out" ) $(< "$rigTmp/err" )"
rigIndexOn
rigAssert "unchanged: a member in the current workspace answers byte for byte as with no index at all, stderr included" "$rigWith" "$rigWithout"
rigRunIn ws-here --agents-config-option magic-team --select SLACK_CHANNEL_MAGIC_TEAM ; rigRc=$?
rigAssert "magic-team as the member argument: the current workspace's channel" "$rigRc $(< "$rigTmp/out" )" "0 CHERE0001"
rigRunIn ws-here --slack-send-message --team-member keeper-here magic-team RIG-BODY
rigAssert "its send: its own token, channel and header"                      "$( rigTokens )$( rigChannel ) $( rigText )" 'rig-user-token-KHERE CHERE0001 🔧 *_keeper-here_* @herakeep (console) → this conversation.\nRIG-BODY'
rm -f "$( rigView ws-here )/magic-team"
rigRunIn ws-here --member-help --team-member keeper-here ; rigRc=$?
rigAssert "a file its help needs that this view cannot give stops the help: rc 1, the file and the view it looked in named, no help printed, never an empty floor with rc 0" "$rigRc $( rigHolding "$rigTmp/err" "⛔ ERROR: DistroAgentsKnowledge --member-help: the team's own operations cannot be read for keeper-here: $( rigView ws-here )/magic-team/magic-team.armed.md not found in the member set view $( rigView ws-here ) -- the help was not completed" ) $( rigHolding "$rigTmp/err" '# Tooling help output' ) $( rigHolding "$rigTmp/err" "can't open file" )" "1 1 0 0"
rigMemberAt ws-here magic-team
rigRunIn ws-here --member-help --team-member keeper-here ; rigRc=$?
rigAssert "accepted sibling: with the team's folder in the view again, the same help is printed" "$rigRc $( rigHolding "$rigTmp/err" '# Tooling help output' ) $( rigHelpNames "$( rigView ws-here )/keeper-here/keeper-here.armed.md" )" "0 1 1"

echo "-- 5. the dispatcher: an operation naming an invited member runs in the workspace it was called from --"
rigWorld
rigRunIn ws-here --agents-config-option keeper-there --select WHERE ; rigRc=$?
rigAssert "it reads the settings of the workspace it was called from, which holds none for it: for a key that is no system's nothing is answered, its own workspace's is not read, and stderr has no note about a workspace being changed" "$rigRc [$(< "$rigTmp/out" )] $( rigQuiet )" "0 [] 0"
rigScopeOf ws-here keeper-there 'WHERE=ws-here-for-keeper-there'
rigRunIn ws-here --agents-config-option keeper-there --select WHERE ; rigRc=$?
rigAssert "accepted sibling: a setting the workspace it was called from holds for it is the one read" "$rigRc [$(< "$rigTmp/out" )]" "0 [ws-here-for-keeper-there]"
rm -f "$rigTmp/work/ws-here/.local/.agents/keeper-there.agent.env"
rigRunIn ws-here --agents-config-option keeper-multi --select WHERE ; rigRc=$?
rigAssert "set up in two others, each holding a setting for it: neither is read"   "$rigRc [$(< "$rigTmp/out" )]" "0 []"
rigRunIn ws-there --agents-config-option keeper-here --select WHERE ; rigRc=$?
rigAssert "and the other way: called from ws-there, a member set up only in ws-here reads ws-there's, which holds none" "$rigRc [$(< "$rigTmp/out" )]" "0 []"
rigRunIn ws-here --member-help --team-member keeper-there ; rigRc=$?
rigAssert "its skillset is read from the workspace it is set up in: the help names its armed file where the tooling's directory puts it, and nothing of it under the caller's" "$rigRc $( rigHelpNames "$( rigMemberHome ws-there keeper-there )/keeper-there.armed.md" ) $( rigHolding "$rigTmp/err" "$( rigView ws-here )/keeper-there" )" "0 1 0"
rigRunIn ws-here --member-help --team-member keeper-multi ; rigRc=$?
rigAssert "set up in two others: read from its source link's workspace" "$rigRc $( rigHelpNames "$( rigMemberHome ws-third keeper-multi )/keeper-multi.armed.md" )" "0 1"
rigPre=( "MDAT_SKILLSET_ROOT=$rigTmp/home/elsewhere/members" )
rigRunIn ws-here --member-help --team-member keeper-there ; rigRc=$?
rigAssert "accepted sibling: a member set root the caller set somewhere else is kept, and read"   "$rigRc $( rigHelpNames "$rigTmp/home/elsewhere/members/keeper-there/keeper-there.armed.md" )" "0 1"
rigPre=()
rigSumThere="$( rigTreeSum ws-there )"
rigPre=( MDSC_CACHED=/stale/cache MDSC_ID_RIGSTALE=stale )
rigRunIn ws-here --slack-send-message --team-member keeper-there magic-team RIG-BODY ; rigRc=$?
rigInvitedEnv="$( rigEnvLine chat.postMessage )"
rigAssert "it is not carried: when curl was called MMDAPP was the workspace it was called from, and the tooling origin was kept" "$rigRc $( rigEnvOf chat.postMessage MMDAPP ) $( rigEnvOf chat.postMessage ORIGIN )" "0 $rigTmp/work/ws-here $MDLT_ORIGIN"
rigAssert "its team data is that workspace's own"                          "$( rigEnvOf chat.postMessage DATAROOT )" "$rigTmp/work/ws-here/.local/agents/team-data-root"
rigAssert "the member's own workspace is left as it was: nothing written under its .local" "$( rigTreeSum ws-there )" "$rigSumThere"
rigRunIn ws-here --slack-send-message --team-member keeper-here magic-team RIG-BODY
rigAssert "the environment its call ran in is, field for field, the one a member set up here gets" "$rigInvitedEnv" "$( rigEnvLine chat.postMessage )"
rigPre=()
rigRunIn ws-here --agents-config-option keeper-nowhere --select WHERE ; rigRc=$?
rigAssert "(a) a known member in no tracked workspace: named error from the dispatcher, rc 1, nothing on stdout" "$rigRc $( rigLines "$rigTmp/out" ) $( rigHolding "$rigTmp/err" "⛔ ERROR: DistroAgentsTools --agents-config-option: member 'keeper-nowhere' is in the team members index but is present in no tracked workspace -- nothing was done." )" "1 0 1"
rigRunIn ws-here --agents-config-option keeper-gone --select WHERE ; rigRc=$?
rigAssert "(b) its workspace missing on the machine: named error, rc 1, nothing on stdout" "$rigRc $( rigLines "$rigTmp/out" ) $( rigHolding "$rigTmp/err" "⛔ ERROR: DistroAgentsTools --agents-config-option: the workspace of member 'keeper-gone' is not present on this machine: $rigTmp/work/gone/ws-gone -- nothing was done." )" "1 0 1"
rm -f "$( rigView ws-there )/keeper-there"
rigRunIn ws-here --agents-config-option keeper-there --select WHERE ; rigRc=$?
rigAssert "(c) its skillset cannot be brought: named error saying what is missing and where it was looked for, rc 1, nothing on stdout" "$rigRc $( rigLines "$rigTmp/out" ) $( rigHolding "$rigTmp/err" "⛔ ERROR: DistroAgentsTools --agents-config-option: member 'keeper-there' cannot be brought into the workspace this operation runs from, $rigTmp/work/ws-here: its skillset cannot be read -- nothing was done. Looked for its member directory at $( rigView ws-there )/keeper-there, in $rigTmp/work/ws-there, the workspace" )" "1 0 1"
rigMemberAt ws-there keeper-there
rigRunIn ws-here --agents-config-option keeper-there --select WHERE ; rigRc=$?
rigAssert "(c) accepted sibling: set up there again, the operation runs, here"     "$rigRc [$(< "$rigTmp/out" )]" "0 []"
rm -f "$( rigView ws-there )/magic-team"
rigRunIn ws-here --member-help --team-member keeper-there ; rigRc=$?
rigAssert "(d) the view of its workspace lacks the team's own folder: stopped at the bring, by name, rc 1, so no reader meets a half view: no help is begun and no file is reported as one that could not be opened" "$rigRc $( rigHolding "$rigTmp/err" "⛔ ERROR: DistroAgentsKnowledge --member-help: member 'keeper-there' cannot be brought into the workspace this operation runs from, $rigTmp/work/ws-here: the team's own folder cannot be read where its skillset is -- nothing was done. Looked for the team's directory at $( rigView ws-there )/magic-team, in $rigTmp/work/ws-there, the workspace" ) $( rigHolding "$rigTmp/err" '# Duty instructions' ) $( rigHolding "$rigTmp/err" "can't open file" )" "1 1 0 0"
rigMemberAt ws-there magic-team
rigRunIn ws-here --member-help --team-member keeper-there ; rigRc=$?
rigAssert "(d) accepted sibling: with the team's folder there again, the help is printed, read from the directory the tooling answers" "$rigRc $( rigHolding "$rigTmp/err" '# Tooling help output' ) $( rigHelpNames "$( rigMemberHome ws-there keeper-there )/keeper-there.armed.md" )" "0 1 1"
rigMemberAt gone/ws-gone magic-team ; rigMemberAt gone/ws-gone keeper-gone ; mkdir -p "$rigTmp/work/gone/ws-gone/.local/.agents" ; printf 'WHERE=ws-gone\n' > "$rigTmp/work/gone/ws-gone/.local/.agents/keeper-gone.agent.env"
mkdir -p "$rigTmp/work/ws-nolist/.local/.agents" ; rigListAdd "$rigTmp/work/ws-nolist" ; rigMemberAt ws-nolist magic-team ; rigMemberAt ws-nolist keeper-nowhere ; printf 'WHERE=ws-nolist\n' > "$rigTmp/work/ws-nolist/.local/.agents/keeper-nowhere.agent.env"
rigRunIn ws-here --agents-config-option keeper-gone --select WHERE ; rigRc=$?
rigAssert "(b) accepted sibling: with its workspace there and the member set up in it, the operation runs, here, and that workspace's setting for it is still not read" "$rigRc [$(< "$rigTmp/out" )]" "0 []"
rigRunIn ws-here --agents-config-option keeper-nowhere --select WHERE ; rigRc=$?
rigAssert "(a) accepted sibling: once its workspace is tracked and it is set up there, the same"     "$rigRc [$(< "$rigTmp/out" )]" "0 []"

echo "-- 5b. an invited member's own settings of a system the calling workspace holds none of are read from the workspace it is set up in --"
rigWorld
rigScopeOf ws-there keeper-there 'WHERE=ws-there' 'SLACK_USER_TOKEN=rig-user-token-KTHERE' 'SLACK_WORKSPACE_DOMAIN=kthere.slack.invalid' 'JIRA_SITE=jira-kthere.invalid' 'JIRA_USER=kthere@rig.invalid' 'EMAIL_USER=kthere@rig.invalid'
rigSumThere="$( rigTreeSum ws-there )"
rigRunIn ws-here --agents-config-option keeper-there --select SLACK_USER_TOKEN ; rigRc=$?
rigAssert "its own setting of a system the workspace it was called from holds none of is read from the workspace it is set up in" "$rigRc [$(< "$rigTmp/out" )]" "0 [rig-user-token-KTHERE]"
rigAssert "and the tooling says so in one line: the member, each such system by its key prefix, the workspace that holds none and the one they are read from" "$( rigFallbackSaid ) $( rigHolding "$rigTmp/err" "# DistroAgentsTools --agents-config-option: member 'keeper-there' holds no settings of its own in $rigTmp/work/ws-here for SLACK_*, EMAIL_*, JIRA_* -- each is read from $rigTmp/work/ws-there, the workspace it is set up in" )" "1 1"
rigRunIn ws-here --agents-config-option keeper-there --select JIRA_USER ; rigRc=$?
rigAssert "another system's the same" "$rigRc [$(< "$rigTmp/out" )]" "0 [kthere@rig.invalid]"
rigRunIn ws-here --agents-config-option keeper-there --select-default EMAIL_USER rig-default ; rigRc=$?
rigAssert "a read with a default answers that workspace's value" "$rigRc [$(< "$rigTmp/out" )]" "0 [kthere@rig.invalid]"
rigRunIn ws-here --agents-config-option keeper-there --select-default EMAIL_SMTP_HOST rig-default ; rigRc=$?
rigAssert "and the default where that workspace holds the system but not the key" "$rigRc [$(< "$rigTmp/out" )]" "0 [rig-default]"
rigRunIn ws-here --agents-config-option keeper-there --select SLACK_BOT_TOKEN ; rigRc=$?
rigAssert "a key its own workspace lacks is none: the system is read there, whole, and nothing of this workspace's team is put in its place" "$rigRc [$(< "$rigTmp/out" )]" "0 []"
rigRunIn ws-here --agents-config-option keeper-there --select CONFLUENCE_SITE ; rigRc=$?
rigAssert "a system neither workspace holds for it is none, and is not in the line" "$rigRc [$(< "$rigTmp/out" )] $( rigHolding "$rigTmp/err" 'CONFLUENCE_' )" "0 [] 0"
rigRunIn ws-here --agents-config-option keeper-there --select WHERE ; rigRc=$?
rigAssert "a key that is no system's is never read from there, though that workspace holds it" "$rigRc [$(< "$rigTmp/out" )]" "0 []"
rigRunIn ws-here --agents-config-option keeper-there --select-all ; rigRc=$?
rigAssert "the listing of a scope is the calling workspace's own, which holds none" "$rigRc [$(< "$rigTmp/out" )]" "0 []"
rigAssert "the member's own workspace is only read: nothing written under its .local" "$( rigTreeSum ws-there )" "$rigSumThere"
rigScopeOf ws-here keeper-there 'JIRA_SITE=jira-khere.invalid'
rigRunIn ws-here --agents-config-option keeper-there --select JIRA_SITE ; rigRc=$?
rigAssert "system by system: one setting of a system held here, and that system is read here" "$rigRc [$(< "$rigTmp/out" )]" "0 [jira-khere.invalid]"
rigRunIn ws-here --agents-config-option keeper-there --select JIRA_USER ; rigRc=$?
rigAssert "alone, what it lacks here too: no credential is put together from two workspaces" "$rigRc [$(< "$rigTmp/out" )]" "0 []"
rigRunIn ws-here --agents-config-option keeper-there --select SLACK_USER_TOKEN ; rigRc=$?
rigAssert "while a system this workspace still holds none of is read from its own workspace as before, and the line names those systems only" "$rigRc [$(< "$rigTmp/out" )] $( rigHolding "$rigTmp/err" "for SLACK_*, EMAIL_* -- each is read from $rigTmp/work/ws-there" )" "0 [rig-user-token-KTHERE] 1"
rigRunIn ws-here --agents-config-option keeper-there --upsert SLACK_CONVERSATIONS CHERE0001
rigRunIn ws-here --agents-config-option keeper-there --select SLACK_USER_TOKEN ; rigRc=$?
rigAssert "a setting written for it is written here, never there, and from then on its system is this workspace's" "$rigRc [$(< "$rigTmp/out" )] $( rigHolding "$rigTmp/work/ws-here/.local/.agents/keeper-there.agent.env" 'SLACK_CONVERSATIONS=CHERE0001' ) $( rigHolding "$rigTmp/work/ws-there/.local/.agents/keeper-there.agent.env" 'SLACK_CONVERSATIONS' )" "0 [] 1 0"
rm -f "$rigTmp/work/ws-here/.local/.agents/keeper-there.agent.env"
rigScopeOf ws-there keeper-multi 'WHERE=ws-there' 'SLACK_USER_TOKEN=rig-user-token-MULTITHERE'
rigScopeOf ws-third keeper-multi 'WHERE=ws-third' 'SLACK_USER_TOKEN=rig-user-token-MULTITHIRD'
rigRunIn ws-here --agents-config-option keeper-multi --select SLACK_USER_TOKEN ; rigRc=$?
rigAssert "set up in two others: from the workspace it is set up in by the resolver's answer, its source link" "$rigRc [$(< "$rigTmp/out" )] $( rigHolding "$rigTmp/err" "each is read from $rigTmp/work/ws-third, the workspace it is set up in" )" "0 [rig-user-token-MULTITHIRD] 1"
rigRunIn ws-there --agents-config-option keeper-here --select SLACK_USER_TOKEN ; rigRc=$?
rigAssert "and the other way: called from ws-there, a member set up only in ws-here" "$rigRc [$(< "$rigTmp/out" )]" "0 [rig-user-token-KHERE]"
rigScopeOf ws-there keeper-both 'WHERE=ws-there' 'SLACK_USER_TOKEN=rig-user-token-KBOTHTHERE' 'JIRA_SITE=jira-kboth-there.invalid'
rigRunIn ws-here --agents-config-option keeper-both --select JIRA_SITE ; rigRc=$?
rigAssert "never for a member set up here: a system this workspace holds none of for it is none, though another workspace it is set up in holds it, and nothing is said" "$rigRc [$(< "$rigTmp/out" )] $( rigFallbackSaid )" "0 [] 0"
rigRunIn ws-third --agents-config-option magic-team --select SLACK_WORKSPACE_DOMAIN ; rigRc=$?
rigAssert "never for the team's own settings: a workspace whose magic-team scope lacks one answers none, whatever the others hold" "$rigRc [$(< "$rigTmp/out" )] $( rigFallbackSaid )" "0 [] 0"
rigRunIn ws-here --agents-config-option keeper-unknown --select SLACK_USER_TOKEN ; rigRc=$?
rigAssert "never for a name the index does not know" "$rigRc [$(< "$rigTmp/out" )] $( rigFallbackSaid )" "0 [] 0"
rigRunIn ws-here --slack-send-message --team-member keeper-there magic-team RIG-BODY ; rigRc=$?
rigAssert "a whole operation says it once, however many settings it reads on the way" "$rigRc $( rigFallbackSaid ) $( rigHolding "$rigTmp/err" "# DistroAgentsSlack --slack-send-message: member 'keeper-there' holds no settings of its own in $rigTmp/work/ws-here for SLACK_*, EMAIL_*, JIRA_*" )" "0 1 1"
rigPre=( "MDAT_SKILLSET_ROOT=$( rigView ws-there )" )
rigRunIn ws-here --slack-send-message --team-member keeper-there magic-team RIG-BODY ; rigRc=$?
rigAssert "and inside its own session, which already reads its member set root, a call does not say it again, and reads the same" "$rigRc $( rigFallbackSaid ) $( rigTokens )" "0 0 rig-user-token-KTHERE "
rigPre=()
rigRunIn ws-here --slack-send-message --team-member keeper-here magic-team RIG-BODY ; rigRc=$?
rigAssert "control: nothing is said for a member set up here" "$rigRc $( rigFallbackSaid ) $( rigTokens )" "0 0 rig-user-token-KHERE "
rigWorld

echo "-- 6. one run, one process: an invited member's operation resolves its folder for itself and is never re-run --"
rigWorld
rigTraceIn ws-here --agents-config-option keeper-there --select WHERE ; rigRc=$?
rigAssert "an invited member's call runs once, in its own process: its folder is never carried in, so no second call into itself" "$rigRc [$(< "$rigTmp/out" )] $( rigHolding "$rigTmp/trace" "export MDAT_SKILLSET_ROOT=" ) $( rigHolding "$rigTmp/trace" "AgentsToolsMemberWorkspaceSkillsetBring keeper-there --agents-config-option" )" "0 [] 0 1"
rigTraceIn ws-here --agents-config-option keeper-here --select WHERE ; rigRc=$?
rigAssert "control: a member set up here is looked up once too"      "$rigRc $(< "$rigTmp/out" ) $( rigHolding "$rigTmp/trace" "export MDAT_SKILLSET_ROOT=" ) $( rigHolding "$rigTmp/trace" "AgentsToolsMemberWorkspaceSkillsetBring keeper-here --agents-config-option" )" "0 ws-here 0 1"
rigPre=( "MDAT_SKILLSET_ROOT=$( rigView ws-there )" )
rigTraceIn ws-here --agents-config-option keeper-there --select WHERE ; rigRc=$?
rigAssert "a root a caller carries decides nothing: the call runs here, its folder read from the registry, and is never re-run" "$rigRc [$(< "$rigTmp/out" )] $( rigHolding "$rigTmp/trace" "export MDAT_SKILLSET_ROOT=" ) $( rigHolding "$rigTmp/trace" "AgentsToolsMemberWorkspaceSkillsetBring keeper-there --agents-config-option" )" "0 [] 0 1"
rigPre=()
rigTraceIn ws-here --agents-config-option keeper-multi --select WHERE ; rigRc=$?
rigAssert "a member whose workspace is not the first row: no re-run under that workspace's view either" "$rigRc $( rigHolding "$rigTmp/trace" "export MDAT_SKILLSET_ROOT=" )" "0 0"
rigTraceIn ws-here --slack-send-message --team-member keeper-there magic-team RIG-BODY ; rigRc=$?
rigAssert "a send, whose stub reaches its implementation and the Slack call under it by the same door: no re-run, one post" "$rigRc $( rigHolding "$rigTmp/trace" "export MDAT_SKILLSET_ROOT=" ) $( rigHolding "$rigTmp/calls" "chat.postMessage " )" "0 0 1"

echo "-- 7. an invited member talks in the Slack of the workspace it was called from, under its own identity --"
rigWorld
rigRunIn ws-here --slack-send-message --team-member keeper-there magic-team RIG-BODY ; rigRc=$?
rigAssert "its send goes to the team's channel of the workspace it was called from, under its own identity, which that workspace holds none of and its own does" "$rigRc $( rigTokens )$( rigChannel )" "0 rig-user-token-KTHERE CHERE0001"
rigAssert "under its own name, with the mark and alias of its row in the names registry of the workspace it is set up in: the calling workspace's registry holds no row for it" "$( rigText )" '🔧 *_keeper-there_* @therekeep (console) → this conversation.\nRIG-BODY'
rigAssert "nothing of the team of the workspace it is set up in is used: not its bot, not its channel" "$( rigHolding "$rigTmp/calls" 'bot-token-THERE' ) $( rigHolding "$rigTmp/bodies" 'CTHERE0001' )" "0 0"
rigRunIn ws-here --slack-read --team-member keeper-there magic-team --oldest 1 ; rigRc=$?
rigAssert "its read is made under the same identity"                       "$rigRc $( awk '$1 == "conversations.history" || $1 == "conversations.replies" { printf "%s ", $2 ; }' "$rigTmp/calls" )" "0 rig-user-token-KTHERE "
rigRunIn ws-here --slack-send-message --team-member keeper-multi magic-team RIG-BODY ; rigRc=$?
rigAssert "a member with no identity of its own in either workspace posts as the team bot of the workspace it was called from, in that team's channel" "$rigRc $( rigTokens )$( rigChannel )" "0 rig-bot-token-HERE CHERE0001"
rigRunIn ws-here --slack-react --team-member keeper-there CHERE0001:1.000001 eyes
rigAssert "an error says which Slack the call used and that it is the one of the workspace the operation runs in" "$( rigHolding "$rigTmp/err" "THIS CALL USED the Slack here.slack.invalid, by the settings of the workspace $rigTmp/work/ws-here (the workspace this operation runs in)" )" 1
rigAssert "and that a conversation of another Slack is not a missing bot"  "$( rigHolding "$rigTmp/err" 'check which Slack the target belongs to before reading this as a bot that is not in the channel' )" 1
rigAssert "and where the member's own Slack settings were read from, being another workspace's" "$( rigHolding "$rigTmp/err" "(the workspace this operation runs in), the member's own Slack settings read from $rigTmp/work/ws-there, the workspace it is set up in" )" 1
rigRunIn ws-here --slack-react --team-member keeper-here CHERE0001:1.000001 eyes
rigAssert "control: for a member set up here the same error names this workspace's settings and no other workspace" "$( rigHolding "$rigTmp/err" "by the settings of the workspace $rigTmp/work/ws-here (the workspace this operation runs in)" ) $( rigHolding "$rigTmp/err" "the member's own Slack settings read from" )" "1 0"
## The team's bot reacts in its own channel, so only a conversation of another Slack still ends in the error this row reads.
rigRunIn ws-here --slack-react --team-member client-nrt COTHER001:1.000001 eyes
rigAssert "nor for a client on our own organisation's side, where its own Slack settings are not read at all, wherever it is set up" "$( rigHolding "$rigTmp/err" "by the settings of the workspace $rigTmp/work/ws-here (the workspace this operation runs in)" ) $( rigHolding "$rigTmp/err" "the member's own Slack settings read from" )" "1 0"
## keeper-multi holds no identity of its own, so its calls are the bot's from the first one: a refusal is not tried again under it.
rigAssert "a member whose identity is the bot's already, told channel_not_found, reacts once" "$( rigBotOnce reactions.add --slack-react --team-member keeper-multi COTHER001:1.000001 eyes )" "1 rig-bot-token-HERE"
rigAssert "and reads that conversation once" "$( rigBotOnce conversations.history --slack-read --team-member keeper-multi COTHER001 --oldest 1 )" "1 rig-bot-token-HERE"
rigAssert "and reads a thread of it once" "$( rigBotOnce conversations.replies --slack-read --team-member keeper-multi COTHER001:1.000001 --thread )" "1 rig-bot-token-HERE"
rigAssert "and reads one message of it once" "$( rigBotOnce conversations.replies --slack-read --team-member keeper-multi COTHER001:1.000002 )" "1 rig-bot-token-HERE"
printf '%s\n' 'keeper-there 🔧 There Keeper therekeep' >> "$rigTmp/work/ws-here/.local/agents/team-members-names.registry"
rigRunIn ws-here --slack-send-message --team-member keeper-there magic-team RIG-BODY
rigAssert "accepted sibling: with a row for it in the names registry of the workspace it was called from, its header is that row's" "$( rigTokens )$( rigText )" 'rig-user-token-KTHERE 🔧 *_keeper-there_* @therekeep (console) → this conversation.\nRIG-BODY'
rigScopeOf ws-here keeper-there 'SLACK_USER_TOKEN=rig-user-token-KTHEREINHERE'
## The account id kept from the other token's send is dropped: a send that finds it differs reports that and fails once.
rm -f "$rigTmp/work/ws-here/.local/cache/comms/slack/.user-id-keeper-there.txt"
rigRunIn ws-here --slack-send-message --team-member keeper-there magic-team RIG-BODY ; rigRc=$?
rigAssert "accepted sibling: with an identity for it in the settings of the workspace it was called from, it posts under that one, and its own workspace's is not read" "$rigRc $( rigTokens )$( rigChannel ) $( rigHolding "$rigTmp/calls" 'KTHERE ' )" "0 rig-user-token-KTHEREINHERE CHERE0001 0"
rigRunIn ws-there --slack-send-message --team-member keeper-here magic-team RIG-BODY ; rigRc=$?
rigAssert "and the other way: called from ws-there, a member set up only in ws-here posts under its own identity in ws-there's channel" "$rigRc $( rigTokens )$( rigChannel )" "0 rig-user-token-KHERE CTHERE0001"
rigRunIn ws-there --slack-send-message --team-member keeper-there magic-team RIG-BODY
rigAssert "control: called from the workspace it is set up in, its own identity, channel and header there" "$( rigTokens )$( rigChannel ) $( rigText )" 'rig-user-token-KTHERE CTHERE0001 🔧 *_keeper-there_* @therekeep (console) → this conversation.\nRIG-BODY'

echo "-- 8. a client-* member is invited like any other: its operation runs in the workspace it was called from --"
rigWorld
rigRunIn ws-here --agents-config-option client-nrt --select WHERE ; rigRc=$?
rigAssert "a client set up only in another workspace reads the settings of the workspace it was called from, which holds none for it: for a key that is no system's nothing is answered, the settings of the workspace it is set up in are not read, and stderr has no note about a workspace being changed" "$rigRc [$(< "$rigTmp/out" )] $( rigQuiet )" "0 [] 0"
## The client's settings, persona row and contacts in the calling workspace, which a client send needs.
rigScopeOf ws-here client-nrt 'WHERE=ws-here' 'CLIENT_SLACK_USER_TOKEN=rig-user-token-NRTHERE' 'CLIENT_JIRA_SITE=jira-here.invalid' 'CLIENT_JIRA_USER=nrt-here@rig.invalid' 'CLIENT_JIRA_API_TOKEN=rig-jira-token-HERE'
printf '%s\n' 'magic-coordinator 🐭 Magic Vane dispatchr' >> "$rigTmp/work/ws-here/.local/agents/team-members-names.registry"
rigContactSeed "$rigTmp/work/ws-here/.local/agents/team-data-root" client-nrt rig-nrt-team CNRT00001 -
rigRunIn ws-here --agents-config-option client-nrt --select WHERE ; rigRc=$?
rigAssert "accepted sibling: a setting the workspace it was called from holds for the client is the one read" "$rigRc [$(< "$rigTmp/out" )]" "0 [ws-here]"
rigAssert "the caller's own shell keeps its MMDAPP after the call"          "$( MMDAPP="$rigTmp/work/ws-here" ; ( cd "$rigTmp/work/ws-here" && env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$MMDAPP" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" bash -c 'bash "$1" --agents-config-option client-nrt --select WHERE > /dev/null 2>&1 ; printf "%s" "$MMDAPP"' rig-shell "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" ) )" "$rigTmp/work/ws-here"
rigTraceIn ws-here --agents-config-option client-nrt --select WHERE ; rigRc=$?
rigAssert "its call runs once, in this shell: no member set root is carried into it, and no workspace is switched to" "$rigRc $(< "$rigTmp/out" ) $( rigHolding "$rigTmp/trace" "export MDAT_SKILLSET_ROOT=" ) $( LC_ALL=C grep -c "+ AgentsToolsMemberWorkspace " "$rigTmp/trace" || : )" "0 ws-here 0 0"
rigRunIn ws-here --member-help --team-member client-nrt ; rigRc=$?
rigAssert "its skillset is read from the workspace it is set up in: the help names its armed file where the tooling's directory puts it"  "$rigRc $( rigHelpNames "$( rigMemberHome ws-there client-nrt )/client-nrt.armed.md" )" "0 1"
rigSumThere="$( rigTreeSum ws-there )"
rigPre=( MDSC_CACHED=/stale/cache MDSC_ID_RIGSTALE=stale "MDAT_DATA_ROOT=$rigTmp/work/ws-here/.local/agents/team-data-root" )
rigRunIn ws-here --slack-send-message --team-member client-nrt magic-team RIG-BODY ; rigRc=$?
rigClientEnv="$( rigEnvLine chat.postMessage )"
rigAssert "its send is not carried: when curl was called MMDAPP was the workspace it was called from, the tooling origin was kept, and so was the data root the caller carried" "$rigRc $( rigEnvOf chat.postMessage MMDAPP ) $( rigEnvOf chat.postMessage ORIGIN ) $( rigEnvOf chat.postMessage DATAROOT )" "0 $rigTmp/work/ws-here $MDLT_ORIGIN $rigTmp/work/ws-here/.local/agents/team-data-root"
rigRunIn ws-here --slack-send-message --team-member keeper-here magic-team RIG-BODY
rigAssert "the environment its call ran in is, field for field, the one a member set up here gets" "$rigClientEnv" "$( rigEnvLine chat.postMessage )"
rigPre=()
rigRunIn ws-here --slack-send-message --team-member client-nrt magic-team RIG-BODY ; rigRc=$?
rigAssert "a --member- send of a client reaches our own team: the bot and the channel of the workspace it was called from" "$rigRc $( rigTokens )$( rigChannel )" "0 rig-bot-token-HERE CHERE0001"
rigAssert "under its own name, with the mark of its row in the names registry of the workspace it is set up in, its member name as its alias and never its persona's, and its metadata" "$( rigText ) $( rigHolding "$rigTmp/bodies" '"metadata"' )" '🐭 *_client-nrt_* (console) → this conversation.\nRIG-BODY 1'
rigAssert "no token the client holds was used, in either workspace, and nothing of the workspace it is set up in" "$( rigHolding "$rigTmp/calls" 'NRTHERE' ) $( rigHolding "$rigTmp/calls" 'NRTTHERE' ) $( rigHolding "$rigTmp/calls" 'token-THERE' ) $( rigHolding "$rigTmp/bodies" 'CTHERE0001' )" "0 0 0 0"
rigRunIn ws-here --client-comms-slack-send-message --team-member client-nrt CNRT00001 RIG-BODY ; rigRc=$?
rigAssert "a --client- send of the same client reaches the other organisation: the token this workspace holds for the client, the conversation named by its id" "$rigRc $( rigTokens )$( rigChannel )" "0 rig-user-token-NRTHERE CNRT00001"
rigAssert "under the names of the persona member's row in this workspace's registry, which is an invited client's row, with no client identifier and no metadata in the payload" "$( rigText ) $( rigHolding "$rigTmp/bodies" 'client-nrt' ) $( rigHolding "$rigTmp/bodies" '"metadata"' )" '🐭 *_Magic Vane_* @dispatchr → this conversation.\nRIG-BODY 0 0'
rigAssert "it ran in the workspace it was called from, and the team's bot and the other workspace's token for the client were not used" "$( rigEnvOf chat.postMessage MMDAPP ) $( rigHolding "$rigTmp/calls" 'rig-bot-token' ) $( rigHolding "$rigTmp/calls" 'NRTTHERE' )" "$rigTmp/work/ws-here 0 0"
rigAssert "the workspace the client is set up in is left as it was: nothing written under its .local" "$( rigTreeSum ws-there )" "$rigSumThere"
rigRunIn ws-here --client-comms-jira-board-list --team-member client-nrt ; rigRc=$?
rigAssert "a --client-* Jira operation runs here too: the call goes to the site this workspace's scope holds for the client, as that scope's user"  "$rigRc $( awk '$1 == "http" { print $2, $3 ; }' "$rigTmp/calls" ) $( rigEnvOf http MMDAPP )" "0 jira-here.invalid nrt-here@rig.invalid $rigTmp/work/ws-here"
rigRunIn ws-rig --client-comms-jira-board-list --team-member client-nrt
rigAssert "from a workspace the index has no row for: its own scope's site" "$( awk '$1 == "http" { print $2, $3 ; }' "$rigTmp/calls" )" "jira-rig.invalid rig@rig.invalid"
rigRunIn ws-rig --client-comms-slack-send-message --team-member client-nrt CRIG000001 RIG-BODY
rigAssert "and there its own token and row for the client" "$( rigTokens )$( rigChannel ) $( rigText )" 'rig-user-token-NRTRIG CRIG000001 🐭 *_Rig Persona_* @rigalias → this conversation.\nRIG-BODY'
rigIndexOff
rigRunIn ws-here --client-comms-jira-board-list --team-member client-nrt ; rigRc=$?
rigAssert "control: with no index the client is not invited, and is not set up here: refused, naming the member, no call made" "$rigRc $( rigLines "$rigTmp/calls" ) $( rigHolding "$rigTmp/err" "no such member skill directory: client-nrt" )" "1 0 1"
rigIndexOn
rigRunIn ws-here --intern-op-client-sweep-input-scan keeper-nowhere ; rigRc=$?
rigAssert "a --client-* operation names the same refusal for a known member in no tracked workspace" "$rigRc $( rigHolding "$rigTmp/err" "⛔ ERROR: DistroAgentsTools --intern-op-client-sweep-input-scan: member 'keeper-nowhere' is in the team members index but is present in no tracked workspace -- nothing was done" )" "1 1"
rigRunIn ws-here --intern-op-client-sweep-input-scan client-nrt
rigAssert "accepted sibling: a client set up in another workspace is not refused there, its own operation answers" "$( rigHolding "$rigTmp/err" "present in no tracked workspace" ) $( rigHolding "$rigTmp/err" "is not present on this machine" )" "0 0"
rm -f "$( rigView ws-there )/client-nrt"
rigRunIn ws-here --client-comms-slack-send-message --team-member client-nrt CNRT00001 RIG-BODY ; rigRc=$?
rigAssert "(c) a client whose skillset cannot be brought is stopped as any invited member is, by name, and nothing is called" "$rigRc $( rigLines "$rigTmp/calls" ) $( rigHolding "$rigTmp/err" "⛔ ERROR: DistroAgentsTools --client-comms-slack-send-message: member 'client-nrt' cannot be brought into the workspace this operation runs from, $rigTmp/work/ws-here: its skillset cannot be read -- nothing was done." )" "1 0 1"
rigMemberAt ws-there client-nrt


echo "-- 10. --spawn-session, a read of the team data and the root harness --"
rigWorld
## The default routine is a coworking one, so each member's session also seats a magic-coordinator: two starts a member.
rigSessionIn ws-here --routine-default keeper-there ; rigRc=$? ; rigSettle HERE ; rigSettleCount HERE 2
rigAssert "a session for an invited member is launched in the workspace it was called from, given no member set root" "$rigRc $( rigLaunched ) $( rigRoots HERE )" "0 HERE=ws-here keeper-there=unset magic-coordinator=unset"
rigSpawnedBefore="$( rigSpawnedCount ws-here )"
rigSessionIn ws-here --routine-default keeper-there keeper-here ; rigRc=$? ; rigSettle HERE ; rigSettleCount HERE 4
rigAssert "two members, one invited and one set up here: both launched here, each given no member set root" "$rigRc $( rigLaunched ) $( rigRoots HERE )" "0 HERE=ws-here keeper-here=unset keeper-there=unset magic-coordinator=unset magic-coordinator=unset"
rigAssert "and the records of both are the calling workspace's, none in the other"          "$(( $( rigSpawnedCount ws-here ) - rigSpawnedBefore )) $( rigSpawnedCount ws-there )" "4 0"
rigSessionIn ws-here --routine-default keeper-nowhere ; rigRc=$?
rigAssert "a member whose directory is nowhere on this machine is no team member here: refused by name, nothing launched"  "$rigRc [$( rigLaunched )] $( rigHolding "$rigTmp/err" "spawn-session: ⛔ ERROR: no such team member: keeper-nowhere" )" "1 [] 1"
mkdir -p "$rigTmp/work/ws-nolist" ; rigMemberAt ws-nolist magic-team ; rigMemberAt ws-nolist keeper-nowhere
rigSessionIn ws-here --routine-default keeper-nowhere ; rigRc=$?
rigAssert "(a) set up in a workspace that is not tracked: refused by the resolver's message, nothing launched"  "$rigRc [$( rigLaunched )] $(( $( rigHolding "$rigTmp/out" "present in no tracked workspace -- nothing was done" ) + $( rigHolding "$rigTmp/err" "present in no tracked workspace -- nothing was done" ) ))" "1 [] 1"
rigListAdd "$rigTmp/work/ws-nolist"
rigSessionIn ws-here --routine-default keeper-nowhere ; rigRc=$? ; rigSettle HERE ; rigSettleCount HERE 2
rigAssert "(a) accepted sibling: once that workspace is tracked, the same member is launched here, given no member set root" "$rigRc $( rigLaunched ) $( rigRoots HERE )" "0 HERE=ws-here keeper-nowhere=unset magic-coordinator=unset"
rigSessionIn ws-here --routine-default keeper-here ; rigRc=$? ; rigSettle HERE ; rigSettleCount HERE 2
rigAssert "control: a member set up here is launched here"                 "$rigRc $( rigLaunched ) $( rigRoots HERE )" "0 HERE=ws-here keeper-here=unset magic-coordinator=unset"
## A member that cannot be brought, named after one that can: the check of every member comes before the first start.
rm -f "$( rigView ws-there )/magic-team"
rigSpawnedBefore="$( rigSpawnedCount ws-here )"
rigSessionIn ws-here --routine-default keeper-here keeper-there ; rigRc=$? ; rigSettle
rigAssert "a good member first and one that cannot be brought second: nothing is started, no record, named error" "$rigRc [$( rigLaunched )] $(( $( rigSpawnedCount ws-here ) - rigSpawnedBefore )) $( rigHolding "$rigTmp/err" "spawn-session: member 'keeper-there' cannot be brought into the workspace this operation runs from" )" "1 [] 0 1"
rigMemberAt ws-there magic-team
for rigNoteWs in there here ; do
	for rigNoteMember in keeper-there keeper-here keeper-pre ; do
		printf -- '---\nstate: working\nsession-id: RIG-%s-SESSION\n---\nbody\n' "$rigNoteWs" | rigOwnerWs="$rigTmp/work/ws-$rigNoteWs" rigOwnerData="$rigTmp/work/ws-$rigNoteWs/.local/agents/team-data-root" rigOwnerInboxPut "$rigNoteMember" note-20260809T155000Z-rig-read.md
	done
done
rigRunIn ws-here --get-inbox-item --team-member keeper-there note-20260809T155000Z-rig-read.md
rigAssert "a read of the team data naming an invited member reads the team data of the workspace it was called from, not the member's" "$( rigNoteOwner )" "RIG-here-SESSION"
rigRunIn ws-here --get-inbox-item --team-member keeper-here note-20260809T155000Z-rig-read.md
rigAssert "control: for a member set up here it reads the same, this workspace's own"     "$( rigNoteOwner )" "RIG-here-SESSION"
rigRunIn ws-there --get-inbox-item --team-member keeper-there note-20260809T155000Z-rig-read.md
rigAssert "control: called from the member's own workspace it reads that one's"     "$( rigNoteOwner )" "RIG-there-SESSION"
rigRunIn ws-here --get-inbox-item --team-member keeper-pre note-20260809T155000Z-rig-read.md ; rigRc=$?
rigAssert "(a) a read of the team data names the same refusal"     "$rigRc $( rigHolding "$rigTmp/err" "member 'keeper-pre' is in the team members index but is present in no tracked workspace -- nothing was done" )" "1 1"
printf -- '---\nexecutors: magic-coordinator\nmaintainers: magic-coordinator\nrequires-session-kind: standalone\n---\n# rig advance routine fixture\n' > "$( rigMemberHome ws-here magic-coordinator )/magic-coordinator.advance.routine.md"
rigRootIn ws-here --routine advance --non-interactive --wait ; rigRc=$? ; rigSettle HERE
rigAssert "the root harness, whose caller is the coordinator set up in the current workspace: launched there" "$rigRc $( rigLaunched ) $( rigRoots HERE )" "0 HERE=ws-here magic-coordinator=unset"
rigSpawnedBefore="$( rigSpawnedCount ws-there )" ; rigBoardBeforeThere="$( rigBoardItems ws-there )" ; rigBoardBeforeHere="$( rigBoardItems ws-here )"
rigRootIn ws-there --routine advance --non-interactive --wait ; rigRc=$? ; rigSettle THERE
rigAssert "the same from a workspace the coordinator is not set up in: it is invited, its session launched in the workspace it was asked from, given no member set root" "$rigRc $( rigLaunched ) $( rigRoots THERE )" "0 THERE=ws-there magic-coordinator=unset"
rigAssert "and the record stays in the workspace it was asked from"        "$(( $( rigSpawnedCount ws-there ) - rigSpawnedBefore ))" "1"
rigAssert "and the dispatch item and board stay in the workspace it was asked from" "$(( $( rigBoardItems ws-there ) - rigBoardBeforeThere )) $(( $( rigBoardItems ws-here ) - rigBoardBeforeHere ))" "1 0"
rigWorld
rigLoopIn ws-here ; rigRc=$? ; rigSettle HERE
rigAssert "the main loop in the coordinator's own workspace: the iteration passes and launches no session of its own (the schedule starts what is declared)"  "$rigRc [$( rigLaunched )]" "0 []"
rigLoopIn ws-there ; rigRc=$? ; rigSettle THERE
rigAssert "the main loop in a workspace the coordinator is not set up in: the same, the iteration passes and launches no session of its own" "$rigRc [$( rigLaunched )]" "0 []"

echo "-- 12. static: where a member's workspace is looked up, and not --"
rigDispatchEntry="$( awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceDispatchEntry.awk" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" )"
rigAssert "control: the dispatcher's entry was cut out, up to the context include"  "$( printf '%s\n' "$rigDispatchEntry" | grep -c 'AgentsContext.UseAgentsTools.exec.include' || : )" 1
rigAssert "the entry brings once, before the context include, for every member alike: it resolves no workspace itself and has no arm of its own for a client-* member" "$( printf '%s\n' "$rigDispatchEntry" | LC_ALL=C grep -c "AgentsToolsMemberWorkspaceSkillsetBring \"\$2\" \"\$1\"" || : ) $( printf '%s\n' "$rigDispatchEntry" | grep -c "AgentsToolsMemberWorkspaceResolve \"" || : ) $( printf '%s\n' "$rigDispatchEntry" | grep -c -F -e 'client-*)' || : )" "1 0 0"
rigExclusion="$( printf '%s\n' "$rigDispatchEntry" | sed -n -e '/|\*:|\*:-\*) ;;/{' -e 's/^[[:space:]]*//' -e 's/) ;;$//' -e 'p' -e '}' || : )"
## Excluded: operations whose second word is no member, and those recording a name rather than running as it.
rigAssert "the entry's one exclusion line: the spawn proxy, the routine lock operations, the markdown merge, the MCP operations, the Decisions append, the review implementations, the directory and workspace ops, the make operations, the manager's own operations, the part calls, the session floor removal, the diagram sync, an empty second word, an option" "$rigExclusion" '--intern-op-agent-spawn-proxy:*|--intern-op-routine-lock-*:*|--intern-merge-md-files:*|--intern-mcp-*:*|--intern-op-decisions-append:*|--intern-op-review-*:*|--intern-directory-*:*|--owner-workspace-*:*|--make-*:*|--manager-*:*|--part-call:*|--session-floor-remove:*|--camunda-diagram-sync-stale:*|*:|*:-*'
rigAssert "control: a sample entry without the wrapping operations is told apart" "$( printf -- '--intern-op-agent-spawn-proxy:*|--intern-mcp-*:*|--part-call:*|*:|*:-*\n' )" "$( printf '%s' "$rigExclusion" | sed 's/--intern-op-routine-lock-[*]:[*]|//; s/--intern-merge-md-files:[*]|//; s/--intern-op-decisions-append:[*]|//; s/--intern-op-review-[*]:[*]|//; s/--intern-directory-[*]:[*]|--owner-workspace-[*]:[*]|--make-[*]:[*]|--manager-[*]:[*]|//; s/--session-floor-remove:[*]|--camunda-diagram-sync-stale:[*]|//' )"
rigAssert "an invited member's call runs whole in this shell, its folder resolved where it is read, and no root is carried into it" "$( printf '%s\n' "$rigDispatchEntry" | grep -c -F -e '( export MDAT_SKILLSET_ROOT="$memberBrought" ; DistroAgentsTools "$@" )' || : ) $( printf '%s\n' "$rigDispatchEntry" | grep -c -F -e 'AgentsToolsMemberWorkspaceSkillsetBring "$2" "$1"' || : )" "0 1"
rigAssert "no call is carried to another workspace: the entry switches to none"  "$( printf '%s\n' "$rigDispatchEntry" | grep -c 'AgentsToolsMemberWorkspace "' || : )" 0
rigAssert "the resolver is called by the bring, by what answers whether a member is invited and which workspace it is set up in, by the settings read and by the workspace-option check, and nowhere else" "$( LC_ALL=C grep -l "AgentsToolsMemberWorkspaceResolve \"" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/*.include "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/*.sh "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts"/*.sh 2> /dev/null | sed 's|.*/||' | LC_ALL=C sort | LC_ALL=C tr '\n' ' ' )" "AgentsTools.CommonOptionsCommonGivenMore.exec.include AgentsTools.MemberWorkspace.Resolve.decl.include AgentsTools.MemberWorkspace.SettingsConfigOptionElsewhere.decl.include AgentsTools.MemberWorkspace.decl.include "
rigAssert "the bring is called from the dispatcher entry, the common options, the client operation run, the spawn proxy, the spawn session's up-front member check, the harness and the console entry, and nowhere else" "$( LC_ALL=C grep -l "AgentsToolsMemberWorkspaceSkillsetBring \"" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/*.include "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/*.sh "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts"/*.sh 2> /dev/null | sed 's|.*/||' | LC_ALL=C sort | LC_ALL=C tr '\n' ' ' )" "AgentsConsoleShellScript.template.sh AgentsTools.ClientOperationRun.exec.include AgentsTools.CommonOptions.decl.include AgentsTools.InternOpAgentSpawnProxy.exec.include AgentsTools.SpawnSession.exec.include AgentsUniversalHarness.sh DistroAgentsTools.fn.sh "
rigAssert "the spawn proxy launches the console of the workspace it runs in, with MMDAPP set to it, and names no other workspace to start a spawn in" "$( [ "$( grep -c 'MMDAPP="\$MMDAPP".*"\$MMDAPP/DistroAgentsConsole.sh"' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.SpawnConsoleLaunch.decl.include || : )" -gt 0 ] && printf launches-here || printf blind ) $( cat "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.InternOpAgentSpawnProxy*.exec.include | grep -c 'spawnWorkspace' || : )" "launches-here 0"
rigAssert "which is the workspace it was called from for every member, a client-* member too: MMDAPP is never set in the file, only handed to what it starts" "$( LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceProxyScan.awk" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.InternOpAgentSpawnProxy*.exec.include )" "0 0"
rigAssert "the --intern-mcp-execute workspace arm uses the shared switch function, and the include defines it once" "$( LC_ALL=C grep -c "AgentsToolsMemberWorkspace \"\$2\"" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.InternMcpExecute.exec.include || : ) $( LC_ALL=C grep -c "^AgentsToolsMemberWorkspace(){" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.MemberWorkspace.decl.include || : )" "1 1"
rigAssert "the switch unsets the distro index variables, MDSC_ID by prefix"  "$( awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceSwitchUnsets.awk" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.MemberWorkspace.decl.include )" 2
rigAssert "the switch never unsets the tooling origin, nor sets it to anything but the value it saved"                   "$( awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceSwitchOrigin.awk" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.MemberWorkspace.decl.include )" 0
rigAssert "control: the same pattern finds an origin line in a sample"      "$( printf 'unset MDLT_ORIGIN\n' | grep -c 'MDLT_ORIGIN' || : )" 1

echo "-- 13. the member set root after a switch: a workspace's own index view holds its own members only --"
rigAssert "a root that was the old workspace's own index view becomes the new workspace's own" "$( rigSwitchRoot "$rigTmp/work/ws-here/.local/agents/members" )" "$rigTmp/work/ws-there/.local/agents/members"
rigAssert "accepted sibling: a root set anywhere else is kept across the switch" "$( rigSwitchRoot "$rigTmp/home/elsewhere/members" )" "$rigTmp/home/elsewhere/members"
rigAssert "the spawn proxy starts every session through the console launch that unsets the member set root, which the session resolves at its entry, and hands over no member set root of its own" "$( [ "$( cat "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.SpawnProxyWaitClose.exec.include | grep -c 'AgentsToolsSpawnConsoleLaunch -u MDAT_SKILLSET_ROOT' || : )" -gt 0 ] && printf unset || printf none ) $( awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceBareLaunch.awk" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.InternOpAgentSpawnProxy*.exec.include )" "unset 0"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ MEMBER WORKSPACE CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'MEMBER_WORKSPACE: OK (%d assertions, offline)\n' "$rigPasses"
