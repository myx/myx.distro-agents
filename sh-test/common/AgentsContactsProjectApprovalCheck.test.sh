#!/usr/bin/env bash
## AgentsContactsProjectApprovalCheck -- a limited project, its access rows and its parts, counts only while the owner of the rig has approved its files as they are. Run on a scratch workspace with a limited project and a trusted one. Held:
##   1. one that waits gives no row and no part, and its call is answered as for a part that does not exist
##   2. who approves and drops, what an approval refuses, and who writes which projects are trusted
##   3. approved, both count; a file changed, added, renamed or removed closes it again, and so does another declaration of the same files; a new time alone does not
##   4. the drop, a link, a declared file that is gone
##   5. one process makes the digests of one operation, and none starts with no limited project
##   6. what a project declares, each row marked against what was approved
## Offline; only the rig’s own trees are written.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsTools.RigPortalParts.decl.include" ] || rigRefuse "the parts are not at the origin this workspace resolves"
. "$rigPackage/sh-test/check-fixtures/rig-distro-workspace.include.sh" || exit 1
rigTmp="$( rigDistroTmp AgentsContactsProjectApprovalCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigPath="$( rigDistroPath )" || rigRefuse "no myx.common on PATH, which the source scan needs"
rigPython="$( PATH="$rigPath" command -v python3 )" || rigRefuse "this machine has no python3"
rigWs="$rigTmp/ws"
rigDistroWorkspace "$rigWs" farm || rigRefuse "the scratch workspace could not be made"
mkdir -p "$rigTmp/home" "$rigTmp/data" "$rigTmp/bin" "$rigWs/.local/agents/members/keeper-x" "$rigWs/.local/temp" || exit 1
## a python3 that leaves a mark for each process it starts
printf '#!/bin/sh\necho mark >> "%s"\nexec "%s" "$@"\n' "$rigTmp/python.marks" "$rigPython" > "$rigTmp/bin/python3" && chmod +x "$rigTmp/bin/python3" || exit 1
rigSettings(){ ## the account of the human-owner, the trusted projects
	printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\nMDAT_ACCESS_PROJECTS=%s\n' "$1" "$2" > "$rigWs/.local/.agents/magic-team.agent.env"
}
rigSettings "$( id -un )" farm/web-trust
printf '%s\n' '---' 'name: keeper-x' 'description: rig member' '---' > "$rigWs/.local/agents/members/keeper-x/SKILL.md"
printf 'rig\n' > "$rigWs/.local/agents/members/keeper-x/keeper-x.basic.md"
rigProject(){ ## project, part id
	rigDistroProject "$rigWs" farm "$1" "Declares: magic-team:access:data/access.list magic-team:part:$2:data/portal"$'\n' || rigRefuse "the project $1 could not be made"
	mkdir -p "$rigWs/source/farm/$1/data/portal/lib" || exit 1
	printf 'feature\t%s-see\ttier-client\ttier-admin\tSee\tSees\n' "$2" > "$rigWs/source/farm/$1/data/access.list"
	printf 'part\t%s\tline\ncall\thome\tread\ttier-client\n' "$2" > "$rigWs/source/farm/$1/data/portal/part.list"
	printf 'printf '\''{"blocks":[{"kind":"text","text":"%s ran"}]}\\n'\''\n' "$2" > "$rigWs/source/farm/$1/data/portal/part.sh"
	printf '# a helper\n' > "$rigWs/source/farm/$1/data/portal/lib/helper.sh"
}
rigProject web-lim lim
rigProject web-trust trust
rigLim="$rigWs/source/farm/web-lim/data"
cd "$rigWs" || exit 1
rigEnv=( env -i MDAT_SCHEDULE_THREAD=off MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:$rigPath" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" )
rigContacts(){ ## the operation, its words... -- the answer on one line, the reason into err
	"${rigEnv[@]}" ${rigAs[@]+"${rigAs[@]}"} bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" "$@" 2> "$rigTmp/err" < /dev/null | LC_ALL=C tr '\t\n' ' |'
	return "${PIPESTATUS[0]}"
}
rigAs=()
rigRecord(){ ## the operation, its words...
	"${rigEnv[@]}" MDAT_RIG_CALL_MEMBER=keeper-x bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" "$@" > "$rigTmp/contacts.out" 2>&1 || rigRefuse "$1 failed: $( < "$rigTmp/contacts.out" )"
}
rigRecord --collect-organisation --id acme --name "Acme Works"
rigRecord --collect-contact --id hal --name Hal --organisation acme --tier tier-client --keyword "login:$( id -un )" --reached-by keeper-x
rigRecord --collect-contact --id boss --name Boss --organisation acme --tier tier-owner --reached-by keeper-x
rigRecord --collect-contact --id amy --name Amy --organisation acme --tier tier-admin --reached-by keeper-x

rigTool(){ ## parts-read or part-call, the arguments of the frame
	"${rigEnv[@]}" bash "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" "$1" 2> "$rigTmp/tool.err" <<< "{\"person\":{\"account\":\"hal\",\"name\":\"Hal\",\"tier\":\"tier-client\"},\"role\":\"\",\"keywordRole\":\"\",\"arguments\":$2}"
}
rigCall(){ ## part id: the status, and the last line of the reason or whether the program ran
	local callOut callStatus=0
	callOut="$( rigTool part-call "{\"part\":\"$1\",\"call\":\"home\",\"values\":{}}" )" || callStatus=$?
	case "$callOut" in *"$1 ran"*) callOut=ran ;; *) callOut="$( tail -1 "$rigTmp/tool.err" )" ;; esac
	printf '%s %s' "$callStatus" "$callOut"
}
rigSees(){ ## part id, project: whether its row of hal and its part are there, and what its call answers
	local seeRead seeParts seeRow=no seePart=no
	seeRead="$( rigContacts --access-read hal )"
	case "$seeRead" in *" farm/$2 "*) seeRow=row ;; esac
	seeParts="$( rigTool parts-read '{}' )"
	case "$seeParts" in *"\"id\":\"$1\""*) seePart=part ;; esac
	printf '%s %s %s' "$seeRow" "$seePart" "$( rigCall "$1" )"
}
rigClosed="no no 1 no such part" rigOpen="row part 0 ran"
rigField(){ ## number of the field in the row of web-lim of --access-projects: project state digest who date time zone
	local fieldRows
	fieldRows="$( rigContacts --access-projects )"
	case "|$fieldRows" in *"|farm/web-lim "*) ;; *) return 0 ;; esac
	fieldRows="|$fieldRows" ; fieldRows="${fieldRows#*|farm/web-lim }" ; fieldRows="farm/web-lim ${fieldRows%%|*}"
	printf '%s' "$fieldRows" | LC_ALL=C awk -v fieldNumber="$1" '{ printf "%s", $fieldNumber ; }'
}
rigApprove(){ ## approves web-lim for the digest of its files now
	rigContacts --access-project-approve farm/web-lim "$( rigField 3 )" > /dev/null || rigRefuse "the approval failed: $( < "$rigTmp/err" )"
}
rigLines(){ ## file: its lines counted
	LC_ALL=C awk 'END { print NR ; }' "$1"
}
rigWaitsSaid(){ ## file
	LC_ALL=C awk '$0 == "access: farm/web-lim: waits for the approval of the owner: passed over" { saidCount++ ; } END { print saidCount + 0 ; }' "$1"
}

echo "-- 1. a project that waits --"
rigAssert "a trusted project counts and runs with no approval" "$( rigSees trust web-trust )" "$rigOpen"
rigAssert "a limited one that waits gives no row and no part, and no call of it runs" "$( rigSees lim web-lim )" "$rigClosed"
rigAssert "its call is answered as one of a part that does not exist" "$( rigCall lim )" "$( rigCall nothing )"
rigAssert "it stands in the list as waiting, and no trusted project stands there" "$( rigContacts --access-projects | LC_ALL=C awk -v RS='|' 'NF { printf "%s %s %s|", $1, $2, length($3) ; }' )" "farm/web-lim waiting 64|"
rigContacts --access-read hal > /dev/null
rigAssert "a read says it once" "$( rigWaitsSaid "$rigTmp/err" )" 1
"${rigEnv[@]}" bash "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" --part-list < /dev/null > "$rigTmp/out" 2> "$rigTmp/err" || rigRefuse "--part-list failed: $( < "$rigTmp/err" )"
rigAssert "so does a list of parts at the console, which shows the trusted one alone" "$( rigWaitsSaid "$rigTmp/err" ) $( grep -c '"id":"trust"' "$rigTmp/out" ) $( grep -c '"id":"lim"' "$rigTmp/out" )" "1 1 0"
rigAs=( contactsProjectsKnown=1 contactsProjectsRows=$'farm/web-lim\tapproved\tx\tx\tx' )
rigAssert "nothing in the environment approves it" "$( rigContacts --access-read hal | grep -c 'farm/web-lim' )" 0
rigAs=()

echo "-- 2. who approves, and what is refused --"
rigDigest="$( rigField 3 )"
rigRefused(){ ## operation words...: the status, the lines of the refusal, and whether a record is there
	local refusedStatus=0
	rigContacts "$@" > /dev/null || refusedStatus=$?
	printf '%s %s %s' "$refusedStatus" "$( grep -c 'ERROR' "$rigTmp/err" )" "$( [ -s "$rigTmp/data/contacts/access-projects.list" ] && echo written || echo nothing )"
}
rigAssert "a digest that is not that of the files is refused" "$( rigRefused --access-project-approve farm/web-lim "${rigDigest%?}x" )" "1 1 nothing"
rigAssert "so is a trusted project" "$( rigRefused --access-project-approve farm/web-trust "$rigDigest" )" "1 1 nothing"
rigAssert "so is a project nobody has" "$( rigRefused --access-project-approve farm/none "$rigDigest" )" "1 1 nothing"
rigAssert "so is a drop where there is no approval" "$( rigRefused --access-project-drop farm/web-lim )" "1 1 nothing"
rigAs=( MDAT_SPAWN_AGENT=keeper-x )
rigAssert "a member of the team approves nothing" "$( rigRefused --access-project-approve farm/web-lim "$rigDigest" )" "1 1 nothing"
rigTrust(){ ## the operation of the settings, its words...: the status, the lines of the refusal, and the trusted projects after it
	local trustStatus=0
	"${rigEnv[@]}" ${rigAs[@]+"${rigAs[@]}"} bash "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" --agents-config-option magic-team "$@" > /dev/null 2> "$rigTmp/err" <<< farm/web-lim || trustStatus=$?
	printf '%s %s %s' "$trustStatus" "$( grep -c 'ERROR' "$rigTmp/err" )" "$( "${rigEnv[@]}" bash "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" --agents-config-option magic-team --select MDAT_ACCESS_PROJECTS 2>&1 < /dev/null )"
}
for rigWrite in "--upsert MDAT_ACCESS_PROJECTS farm/web-lim" "--upsert-if MDAT_ACCESS_PROJECTS farm/web-lim farm/web-trust" "--upsert-from-stdin MDAT_ACCESS_PROJECTS" "--delete MDAT_ACCESS_PROJECTS" "--delete-if MDAT_ACCESS_PROJECTS farm/web-trust" ; do
	rigAssert "nor does it change which projects are trusted: ${rigWrite%% *}" "$( rigTrust $rigWrite )" "1 1 farm/web-trust"
	rigSettings "$( id -un )" farm/web-trust
done
rigGives(){ ## the status of giving a new contact the highest tier, and how many records there are of it
	local giveStatus=0
	rigContacts --collect-contact --id sly --name Sly --organisation acme --reached-by keeper-x --tier tier-owner > /dev/null || giveStatus=$?
	printf '%s %s' "$giveStatus" "$( find "$rigTmp/data/contacts/persons" -name 'sly.md' | grep -c . )"
}
for rigName in MDAT_SESSION_ID MDAT_SPAWN_SESSION_ID harnessSessionId CLAUDE_CODE_SESSION_ID ; do
	rigAs=( "$rigName=no-such-session" )
	rigAssert "a session that names no member approves nothing: $rigName" "$( rigRefused --access-project-approve farm/web-lim "$rigDigest" )" "1 1 nothing"
	rigAssert "nor does it change which projects are trusted: $rigName" "$( rigTrust --upsert MDAT_ACCESS_PROJECTS farm/web-lim )" "1 1 farm/web-trust"
	rigSettings "$( id -un )" farm/web-trust
	rigAssert "nor does it give anybody a tier: $rigName" "$( rigGives )" "1 0"
done
rigAs=()
rigAssert "the console of the human-owner does" "$( rigTrust --upsert MDAT_ACCESS_PROJECTS farm/web-trust,farm/web-more )" "0 0 farm/web-trust,farm/web-more"
rigSettings "$( id -un )" farm/web-trust
ssh-keygen -q -t ed25519 -N '' -C rig-client -f "$rigTmp/key-boss" < /dev/null > /dev/null 2>&1 && ssh-keygen -q -t ed25519 -N '' -C rig-client -f "$rigTmp/key-amy" < /dev/null > /dev/null 2>&1 || rigRefuse "a key could not be made"
"${rigEnv[@]}" bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" --collect-rig-client --contact boss --workspace Laptop < "$rigTmp/key-boss.pub" > "$rigTmp/contacts.out" 2>&1 || rigRefuse "the client of boss: $( < "$rigTmp/contacts.out" )"
"${rigEnv[@]}" bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" --collect-rig-client --contact amy --workspace Laptop < "$rigTmp/key-amy.pub" > "$rigTmp/contacts.out" 2>&1 || rigRefuse "the client of amy: $( < "$rigTmp/contacts.out" )"
rigSession(){ ## client id: a rig-client session of that client, signed in
	"${rigEnv[@]}" bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigSession.decl.include" && sessionId="$( AgentsToolsRigSession ssh )" && AgentsToolsRigSessionAuthenticate "$sessionId" "$1" > /dev/null && printf %s "$sessionId"' rig "$1" || rigRefuse "the session of $1 could not be made"
}
rigAmy="$( rigSession amy-laptop )" || exit 1
rigBoss="$( rigSession boss-laptop )" || exit 1
rigAs=( MDAT_SESSION_ID="$rigAmy" )
rigAssert "a rig client below tier-owner gives nobody a tier, on the account of the human-owner too" "$( rigGives )" "1 0"
rigAs=()
rigAssert "the console of the human-owner does" "$( rigGives )" "0 1"
## no account of this machine is that of the human-owner from here to the end of the section
rigSettings nobody-here farm/web-trust
rigAssert "an account that is not that of the human-owner approves nothing" "$( rigRefused --access-project-approve farm/web-lim "$rigDigest" )" "1 1 nothing"
rigAs=( MDAT_SESSION_ID="$rigAmy" )
rigAssert "nor does a rig client below tier-owner" "$( rigRefused --access-project-approve farm/web-lim "$rigDigest" )" "1 1 nothing"
rigAs=( MDAT_SESSION_ID="$rigBoss" )
rigAssert "a rig client at tier-owner does, for that digest" "$( rigContacts --access-project-approve farm/web-lim "$rigDigest" > /dev/null ; echo "$? $( rigField 2 ) $( rigField 4 )" )" "0 approved contact:boss"
rigAssert "and takes it back" "$( rigContacts --access-project-drop farm/web-lim > /dev/null ; echo "$? $( rigField 2 )" )" "0 waiting"
rigAs=()
rigSettings "$( id -un )" farm/web-trust

echo "-- 3. approved, and changed --"
rigApprove
rigAssert "approved, its row and its part count and its call runs" "$( rigSees lim web-lim )" "$rigOpen"
rigAssert "the list says approved, for that digest, by whom and when" "$( rigField 2 ) $( rigField 3 ) $( rigField 4 ) $( rigField 5 | grep -cE '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' )" "approved $rigDigest user-$( id -un ) 1"
touch -t 202001010000 "$rigLim/portal/part.sh" "$rigLim/access.list"
rigAssert "a new time on a file changes nothing" "$( rigField 2 ) $( rigSees lim web-lim )" "approved $rigOpen"
rigChanged(){ ## what was done to the files
	rigAssert "$1: it is changed, and everything of it is closed" "$( rigField 2 ) $( rigSees lim web-lim )" "changed $rigClosed"
}
rigBack(){ ## what was undone
	rigAssert "$1: the approval counts again for the same files" "$( rigField 2 ) $( rigSees lim web-lim )" "approved $rigOpen"
}
cp "$rigLim/portal/lib/helper.sh" "$rigTmp/helper.sh"
printf '# more\n' >> "$rigLim/portal/lib/helper.sh"
rigChanged "a file of the part changed"
cp "$rigTmp/helper.sh" "$rigLim/portal/lib/helper.sh"
rigBack "the file as it was"
printf 'x\n' > "$rigLim/portal/.added"
rigChanged "a file added"
rm "$rigLim/portal/.added"
rigBack "the added file gone"
mv "$rigLim/portal/lib/helper.sh" "$rigLim/portal/lib/helper2.sh"
rigChanged "a file renamed"
mv "$rigLim/portal/lib/helper2.sh" "$rigLim/portal/lib/helper.sh"
rigBack "the name as it was"
rm "$rigLim/portal/lib/helper.sh"
rigChanged "a file removed"
cp "$rigTmp/helper.sh" "$rigLim/portal/lib/helper.sh"
rigBack "the file back"
rigDeclare(){ ## the id web-lim declares its part by: the distro tooling keeps what it read of a source tree, so that goes with it
	rigDistroProject "$rigWs" farm web-lim "Declares: magic-team:access:data/access.list magic-team:part:$1:data/portal"$'\n' && find "$rigWs/.local/system-index" -mindepth 1 -maxdepth 1 -exec rm -rf -- {} + || rigRefuse "web-lim could not be declared again"
}
rigDeclare other
rigAssert "the same files declared as a part of another id: it is changed, and everything of it is closed" "$( rigField 2 ) $( rigSees other web-lim )" "changed $rigClosed"
rigDeclare lim
rigBack "the declaration as it was"
printf '# more\n' >> "$rigLim/access.list"
rigChanged "an access file changed"
rigApprove
rigAssert "approved again for the files as they are now" "$( rigSees lim web-lim )" "$rigOpen"

echo "-- 4. the drop, a link, a file that is gone --"
rigContacts --access-project-drop farm/web-lim > /dev/null
rigAssert "a dropped approval closes it" "$? $( rigField 2 ) $( rigSees lim web-lim )" "0 waiting $rigClosed"
ln -s "$rigTmp/helper.sh" "$rigLim/portal/lib/link.sh"
rigAssert "a link in the folder of a part refuses the approval, and is said" "$( rigRefused --access-project-approve farm/web-lim "$( rigField 3 )" ) $( grep -c 'data/portal/lib/link.sh is a link' "$rigTmp/err" ) $( rigSees lim web-lim )" "1 1 nothing 1 $rigClosed"
rm "$rigLim/portal/lib/link.sh"
rigApprove
ln -s lib "$rigLim/portal/linked"
rigAssert "a link to a folder closes an approved one" "$( rigSees lim web-lim )" "$rigClosed"
rm "$rigLim/portal/linked"
mv "$rigLim/access.list" "$rigTmp/access.list"
rigApprove
rigAssert "approved without its access file, the rows kept from before do not count" "$( rigContacts --access-read hal | grep -c 'lim-see' )" 0
mv "$rigTmp/access.list" "$rigLim/access.list"

echo "-- 5. the processes of the digests --"
rigProject web-lim2 other
rm -f "$rigTmp/python.marks"
"${rigEnv[@]}" bash "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" --part-list < /dev/null > /dev/null 2> "$rigTmp/err" || rigRefuse "--part-list failed: $( < "$rigTmp/err" )"
rigAssert "one process for a list of parts at the console, with two limited projects" "$( rigLines "$rigTmp/python.marks" )" 1
rm -f "$rigTmp/python.marks"
rigTool parts-read '{}' > /dev/null
rigAssert "one for a list of parts of the Hub" "$( rigLines "$rigTmp/python.marks" )" 1
rm -f "$rigTmp/python.marks"
rigSettings "$( id -un )" "farm/web-trust, farm/web-lim, farm/web-lim2"
rigContacts --access-read hal > /dev/null
rigTool parts-read '{}' > /dev/null
rigAssert "none where no project is limited" "$( [ -e "$rigTmp/python.marks" ] && rigLines "$rigTmp/python.marks" || echo 0 )" 0

echo "-- 6. what a project declares --"
rigSettings "$( id -un )" "farm/web-trust, farm/web-lim2"
rigContacts --access-project-drop farm/web-lim > /dev/null || rigRefuse "the approval could not be taken back: $( < "$rigTmp/err" )"
printf 'feature\tlim-see\ttier-client\ttier-admin\tSee\tSees\nrole:lim-hand\ttitle\tHand\nrole:lim-hand\tprovides\tfeature:lim-see\n' > "$rigLim/access.list"
printf 'part\tLim\tline\ncall\thome\tread\ttier-client\ncall\tadd\twrite\tlim-see\nabout\tadd\tAdd \033[31mone\n' > "$rigLim/portal/part.list"
rigDeclares(){ ## the rows of web-lim without that of the project
	rigContacts --access-project-read farm/web-lim | LC_ALL=C awk -v RS='|' 'NF && $1 != "project" { printf "%s|", $0 ; }'
}
rigSeeRow="feature lim-see tier-client tier-admin See Sees|"
rigRoleRows="role lim-hand title Hand|MARK role lim-hand provides feature:lim-see|"
rigPartRows="MARK part lim Lim |MARK call lim home read tier-client |"
rigAll="MARK ${rigSeeRow}MARK ${rigRoleRows}${rigPartRows}MARK call lim add write lim-see Add [31mone|"
rigAssert "one that waits: every row is new, and no control character is passed on" "$( rigDeclares )" "${rigAll//MARK/new}"
rigAssert "the row of the project is that of the list" "$( rigContacts --access-project-read farm/web-lim | cut -d'|' -f1 )" "project $( rigContacts --access-projects | cut -d'|' -f1 )"
rigApprove
rigAssert "approved: every row is kept" "$( rigDeclares )" "${rigAll//MARK/kept}"
printf 'feature\tlim-see\teveryone\ttier-admin\tSee\tSees\nrole:lim-hand\ttitle\tHand\nrole:lim-hand\tprovides\tfeature:lim-see\n' > "$rigLim/access.list"
rigWant="new feature lim-see everyone tier-admin See Sees|MARK ${rigRoleRows}${rigPartRows}MARK call lim add write lim-see Add [31mone|gone $rigSeeRow"
rigAssert "changed: what is new and what is gone are marked" "$( rigDeclares )" "${rigWant//MARK/kept}"
rigContacts --access-project-drop farm/web-lim > /dev/null
rigAssert "after a drop every row is new again" "$( rigDeclares | LC_ALL=C awk -v RS='|' 'NF { print $1 ; }' | sort -u )" new
ln -s "$rigTmp/helper.sh" "$rigLim/portal/lib/link.sh"
rigSettings "$( id -un )" farm/web-trust
ln -s "$rigTmp/helper.sh" "$rigWs/source/farm/web-lim2/data/portal/lib/link.sh"
rm "$rigLim/portal/lib/link.sh"
rigAssert "another project that cannot be approved takes no row from this one" "$( rigDeclares | LC_ALL=C awk -v RS='|' 'NF { print $1 ; }' | sort -u )" new
rm "$rigWs/source/farm/web-lim2/data/portal/lib/link.sh"
ln -s "$rigTmp/helper.sh" "$rigLim/portal/lib/link.sh"
rigAssert "of one that cannot be approved only its own row is given, with the reason" "$( rigDeclares )$( rigContacts --access-project-read farm/web-lim | grep -c 'no digest: data/portal/lib/link.sh is a link' )" 1
rm "$rigLim/portal/lib/link.sh"
rigAssert "a trusted project has nothing to approve, and is refused" "$( rigContacts --access-project-read farm/web-trust > /dev/null ; echo "$?" ) $( grep -c 'ERROR' "$rigTmp/err" )" "1 1"

printf 'AgentsContactsProjectApprovalCheck: %s passed, %s failed\n' "$rigPasses" "$rigFails"
[ "$rigFails" = 0 ]
