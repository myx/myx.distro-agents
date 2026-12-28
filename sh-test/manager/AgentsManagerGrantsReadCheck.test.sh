#!/usr/bin/env bash
## Behavioural check on the console’s read of the grants of one contact, one session or one workspace, run rather than read, against a rig workspace built here: `--manager-grants-read <contact|session|workspace> <id>`.
## Held:
##   1. THE ROWS: the row `store grants <state> <count> <subject> <id>`, then a row `grant <kind> <tool> <target> <holder> <granted by> <time>` for each grant, `-` for none: a contact’s standing grants (kind `standing`, holder `contact:<id>`, from
##      its record, as `--list-permissions --contact` lists them), a session’s grants (the kind and the signer the grants file of the session holds, the holder the session whose store holds it), and the registry rows of a workspace by its name
##      (`<member>:<workspace>:<kind>:<rule>`: the kind, the tool and the target the rule names, the member for the holder, no signer and no time).
##   2. A SUBJECT WITH NO GRANT gives the store row with the count 0. A session with no store says `absent`. A contact that is not recorded is refused.
##   3. REFUSED: no word, a subject that is none of the three, an id that is no bare name, a missing id and a third word: one error line, rc 1, nothing on stdout.
##   4. ONLY A READ: no file of the team data, of the stores of the sessions or of the registry is made, changed or removed. Offline; only the rig’s own tree is read.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigTools="${rigHere%/sh-lib}/sh-scripts/DistroAgentsTools.fn.sh"
rigContacts="${rigHere%/sh-lib}/sh-scripts/DistroAgentsContacts.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTools" ] && [ -f "$rigContacts" ] || rigRefuse "the tools are not at the origin this workspace resolves: ${rigHere%/sh-lib}/sh-scripts"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerGrantsReadCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/members/keeper-x" "$rigHome" "$rigData"
rigAcct="$( id -un 2> /dev/null )" || rigAcct="unknown"
rigAcct="$( printf '%s' "$rigAcct" | LC_ALL=C tr -s ' \t\r\n' '_' )"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$rigAcct" > "$rigWs/.local/.agents/magic-team.agent.env"
printf -- '---\nname: keeper-x\ndescription: rig member\n---\n' > "$rigWs/.local/agents/members/keeper-x/SKILL.md"
printf 'rig\n' > "$rigWs/.local/agents/members/keeper-x/keeper-x.basic.md"
rigRc=0
rigEnv(){ ## words -- the call, as a clean child of the rig, its rc in rigRc, its output in out and err
	rigRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" || rigRc=$?
}
rigRows(){ ## the output rows, a TAB written `|`, a line `/`, a stamp of a grant written `<time>`
	LC_ALL=C grep -v '^SystemContext:' "$rigTmp/out" | LC_ALL=C sed -E 's/[0-9]{8}T[0-9]{4,6}Z$/<time>/' | LC_ALL=C tr '\t' '|' | LC_ALL=C tr '\n' '/'
}
rigWrite(){ ## words -- a call that writes a record of the rig, by the owner of the records
	rigEnv "$@"
	[ "$rigRc" = 0 ] || rigRefuse "a record of the rig could not be written: $* : $( cat "$rigTmp/err" )"
}
rigWrite bash "$rigContacts" --collect-contact --id ada --name Ada --email ada@example.org --reached-by keeper-x
rigWrite bash "$rigContacts" --collect-contact --id bob --name Bob --email bob@example.org --reached-by keeper-x
rigWrite bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsAccess.decl.include" && AgentsToolsContactsAccessAllowAdd ada "contact:Read:/rig/x/**:human-owner:20261223T000000Z" "/rig/x/**"'
rigWrite bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsAccess.decl.include" && AgentsToolsContactsAccessAllowAdd ada "contact:Edit:/rig/y/**:human-owner:20261223T000000Z" "/rig/y/**"'
rigWrite bash "$rigTools" --intern-op-permission-refusal-log keeper-x --session-id rig-cow --tool Read --target '/rig/s/**' --reason "rig"
rigRefusal="$( LC_ALL=C grep -o -E 'refusal-[0-9a-f-]+' "$rigTmp/out" | sed -n 1p )"
rigWrite bash "$rigTools" --intern-op-permission-grant-open human-owner --session-id rig-cow --refusal-id "${rigRefusal:-none}" --kind session
## A target holding a colon is kept escaped in the store of the grants (`%3A`), and the read shows it as it is.
rigWrite bash "$rigTools" --intern-op-permission-refusal-log keeper-x --session-id rig-cow --tool Read --target '/rig/c:d/**' --reason "rig"
rigRefusal="$( LC_ALL=C grep -o -E 'refusal-[0-9a-f-]+' "$rigTmp/out" | sed -n 1p )"
rigWrite bash "$rigTools" --intern-op-permission-grant-open human-owner --session-id rig-cow --refusal-id "${rigRefusal:-none}" --kind session
## The registry rows are written by the registry's own writer (--make-agents-indices), in two distro rig workspaces, ws-rig with one declared write row of its own and ws-other with none, and joined here into the registry of the rig.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-distro-workspace.include.sh" || exit 1
rigRegPath="$( rigDistroPath )" || rigRefuse "no myx.common on PATH, which the distro declares read needs"
rigRegTmp="$( rigDistroTmp AgentsManagerGrantsReadCheck )" || rigRefuse "the folder of the registry rig could not be made"
trap 'chmod -R u+w "$rigTmp" "$rigRegTmp" 2> /dev/null ; rm -rf -- "$rigTmp" "$rigRegTmp"' EXIT
mkdir -p "$rigRegTmp/home" "$rigRegTmp/data" "$rigRegTmp/skills/magic-developer"
printf '# magic-developer\n' > "$rigRegTmp/skills/magic-developer/magic-developer.basic.md"
for rigRegName in ws-rig ws-other ; do
	rigRegWs="$rigRegTmp/$rigRegName"
	rigDistroWorkspace "$rigRegWs" myx || rigRefuse "the registry rig workspace $rigRegName could not be made"
	[ "$rigRegName" != ws-rig ] || {
		mkdir -p "$rigRegWs/source/myx/rig-rows"
		printf 'Name: rig-rows\n\nDeclares: \\\n\tmagic-team:permissions:workspace:*:allow-write:magic-developer:source/** \\\n\n' > "$rigRegWs/source/myx/rig-rows/project.inf"
	}
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigRegTmp/home" PATH="$rigRegPath" MMDAPP="$rigRegWs" MDLT_ORIGIN="$rigRegWs/.local" MDLT_OPTION="--run-from-path $rigRegWs/.local" \
		MDAT_SKILLSET_ROOT="$rigRegTmp/skills" MDAT_DATA_ROOT="$rigRegTmp/data" bash -c 'cd "$MMDAPP" && exec bash "$@"' rig "$rigRegWs/.local/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --make-agents-indices permissions grants > /dev/null 2>&1 < /dev/null \
		|| rigRefuse "the registry of $rigRegName could not be written"
	cat "$rigRegWs/.local/agents/permissions.registry" >> "$rigWs/.local/agents/permissions.registry" || rigRefuse "the registry of $rigRegName could not be joined"
done
rigRegRoot="$rigRegTmp/ws-rig"
rigRegCount="$( LC_ALL=C grep -c '^[^:]*:ws-rig:' "$rigWs/.local/agents/permissions.registry" || : )"
rigRegAll="$( LC_ALL=C grep -c '' "$rigWs/.local/agents/permissions.registry" || : )"
rigSums(){ ## -- every file the read looks at as one sum: the team data, the stores of the sessions and the registry
	( cd "$rigTmp" && find data ws/.local/agents/sessions ws/.local/agents/permissions.registry -type f -exec cksum {} + | LC_ALL=C sort | cksum )
}
rigBefore="$( rigSums )"

echo "-- 1. the rows --"
rigEnv bash "$rigTools" --manager-grants-read contact ada
rigAssert "a contact: its standing grants, in the order of its record" "$rigRc $( rigRows )" \
	"0 store|grants|present|2|contact|ada/grant|standing|Read|/rig/x/**|contact:ada|human-owner|<time>/grant|standing|Edit|/rig/y/**|contact:ada|human-owner|<time>/"
rigEnv bash "$rigTools" --manager-grants-read session rig-cow
rigAssert "a session: the grants of its store, the signer and the time written there, the session for the holder" "$rigRc $( rigRows )" "0 store|grants|present|2|session|rig-cow/grant|session|Read|/rig/s/**|rig-cow|human-owner|<time>/grant|session|Read|/rig/c:d/**|rig-cow|human-owner|<time>/"
rigEnv bash "$rigTools" --manager-grants-read workspace ws-rig
rigRowsText="$( rigRows )"
rigAssert "a workspace: the store row counts the registry rows of that name only, not those of the other workspace" "$rigRc ${rigRowsText%%/*} $( [ "$rigRegCount" -lt "$rigRegAll" ] && printf fewer-than-all )" "0 store|grants|present|$rigRegCount|workspace|ws-rig fewer-than-all"
rigAssert "a workspace: the tool and the target of a rule, the member for the holder, no signer and no time" "$( printf '%s' "$rigRowsText" | LC_ALL=C grep -c -F -- "grant|workspace|Edit|/$rigRegRoot/source/**|magic-developer|-|-/" || : ) $( printf '%s' "$rigRowsText" | LC_ALL=C grep -c -F -- "grant|tool|AgentDispatcherTools|-|magic-coordinator|-|-/" || : )" "1 1"

## The owners give their rows in one pass: a rule row of five fields for each registry row, and the grants of a session's stores with their targets as they are.
rigEnv bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/team-data/AgentsTools.TeamRegistry.decl.include" && AgentsToolsTeamGrantRuleRows "$MMDAPP" permissions.registry'
rigAssert "the rule rows of the owner: a row of five fields for each registry row" "$rigRc $( LC_ALL=C awk -F'\t' 'NF != 5 { badCount++ ; } END { print NR " " ( badCount + 0 ) ; }' "$rigTmp/out" ) $rigRegAll" "0 $rigRegAll 0 $rigRegAll"
rigEnv bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/grants/AgentsTools.Grants.decl.include" && AgentsToolsGrantsSessionRows "$MMDAPP" rig-cow'
rigAssert "the session rows of the owner: the grants of the stores with the target as it is, a row of six fields" "$rigRc $( LC_ALL=C awk -F'\t' 'NF != 6 { badCount++ ; } $3 == "/rig/c:d/**" { colonCount++ ; } END { print NR " " ( badCount + 0 ) " " ( colonCount + 0 ) ; }' "$rigTmp/out" )" "0 2 0 1"

echo "-- 2. no grant, no store, no contact --"
rigEnv bash "$rigTools" --manager-grants-read contact bob
rigAssert "a contact with no grant gives the store row with 0" "$rigRc $( rigRows )" "0 store|grants|present|0|contact|bob/"
rigEnv bash "$rigTools" --manager-grants-read workspace ws-nowhere
rigAssert "a workspace no registry row names gives the store row with 0" "$rigRc $( rigRows )" "0 store|grants|present|0|workspace|ws-nowhere/"
rigEnv bash "$rigTools" --manager-grants-read session no-such-session
rigAssert "a session with no store says absent" "$rigRc $( rigRows )" "0 store|grants|absent|0|session|no-such-session/"
rigEnv bash "$rigTools" --manager-grants-read contact nobody
rigAssert "a contact that is not recorded: refused, nothing on stdout" "$rigRc $( LC_ALL=C grep -v -c '^SystemContext:' "$rigTmp/out" || : ) $( LC_ALL=C grep -c 'ERROR' "$rigTmp/err" || : )" "1 0 1"

echo "-- 3. refused --"
for rigWords in "" "contact" "bogus ada" "contact ada extra" "contact a;b" "session ../x" "workspace a/b" "session .." "workspace ." ; do
	rigEnv bash "$rigTools" --manager-grants-read $rigWords
	rigAssert "refused in one line, nothing on stdout: [$rigWords]" "$rigRc $( LC_ALL=C grep -v -c '^SystemContext:' "$rigTmp/out" || : ) $( LC_ALL=C grep -c 'ERROR' "$rigTmp/err" || : )" "1 0 1"
done
## A store that is there and cannot be read is an error, never `absent`.
rigGrantsFile="$( find "$rigWs/.local/agents/sessions" -name grants -type f | sed -n 1p )"
[ -n "$rigGrantsFile" ] || rigRefuse "the rig holds no grants file of a session"
chmod 000 "$rigGrantsFile"
rigEnv bash "$rigTools" --manager-grants-read session rig-cow
chmod 600 "$rigGrantsFile"
rigAssert "a session store that cannot be read: an error, nothing on stdout" "$rigRc $( LC_ALL=C grep -v -c '^SystemContext:' "$rigTmp/out" || : ) $( LC_ALL=C grep -c 'ERROR' "$rigTmp/err" || : )" "1 0 1"

echo "-- 4. only a read --"
rigAssert "no file of the team data, the stores of the sessions or the registry was made, changed or removed" "$( rigSums )" "$rigBefore"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ MANAGER GRANTS READ CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_GRANTS_READ: OK (%d assertions, offline, rig tree only)\n' "$rigPasses"
