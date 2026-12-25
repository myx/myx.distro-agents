#!/usr/bin/env bash
## AgentsRigSessionReportCheck -- a rig client that announces its own sessions to the rig, run, not read: the setting MDAT_RIG_REPORT_SESSIONS=yes makes a round send one `session` message for each spawn record that changed.
## Held: with the setting off or not set nothing is sent and the rig has no session of the client; with it on, the first round announces the sessions that are running now and none of the history, a later round announces
## each record that changed once, with its id, its state, its member and its start and nothing of its description or comment; a one-off plain agent is never announced; a record that did not change is not sent again.
## Over a stand-in `ssh` that runs the rig’s helper; no network. Offline; only the rig’s own trees are written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigPackage="${rigHere%/sh-lib}"
rigTool="$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh"
rigTools="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] && [ -f "$rigTools" ] || rigRefuse "the tool is not at the origin this workspace resolves"
rigKeygen="$( PATH=/usr/bin:/bin command -v ssh-keygen )" || rigRefuse "this machine has no ssh-keygen"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigSessionReportCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigHoldersEnd "$rigTmp" ; chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigAcct="$( id -un 2> /dev/null )" || rigAcct="unknown"
rigAcct="$( printf '%s' "$rigAcct" | LC_ALL=C tr -s ' \t\r\n' '_' )"
rigSide(){ ## side, [url] -- a workspace of that name: its tree, the owner’s console account, the URL where one is given, and a member the rig can name
	mkdir -p "$rigTmp/$1/ws/.local/.agents" "$rigTmp/$1/ws/.local/agents" "$rigTmp/$1/ws/.local/temp" "$rigTmp/$1/home" "$rigTmp/$1/data"
	printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n%s' "$rigAcct" "${2:+MDAT_RIG_URL=$2
}" > "$rigTmp/$1/ws/.local/.agents/magic-team.agent.env"
	mkdir -p "$rigTmp/$1/ws/.local/agents/members/keeper-x"
	printf -- '---\nname: keeper-x\ndescription: rig member\n---\n' > "$rigTmp/$1/ws/.local/agents/members/keeper-x/SKILL.md"
	printf 'rig\n' > "$rigTmp/$1/ws/.local/agents/members/keeper-x/keeper-x.basic.md"
}
rigPath="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" rigIn=""
rigAs(){ ## side, mode, words... -- one call as a clean child of that side, on the PATH rigPath: stdout in out, stderr in err
	local asSide="$1" asMode="$2" ; shift 2
	( cd "$rigTmp/$asSide/ws" && env -i MDAT_WORKSPACE_MODE="$asMode" HOME="$rigTmp/$asSide/home" PATH="$rigPath" MMDAPP="$rigTmp/$asSide/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/$asSide/data" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < "${rigIn:-/dev/null}"
	rigRc=$?
}
rigSide rig
for rigClient in boss ada dan ; do rigSide "client-$rigClient" "ssh://rig-client@rig.example" ; done
for rigClient in boss ada dan ; do
	rigAs "client-$rigClient" rig-client bash "$rigTools" --manager-keys-generate rig-client
	[ "$rigRc" = 0 ] || rigRefuse "the key of client $rigClient could not be made: $( cat "$rigTmp/err" )"
done
rigAs rig team-rig bash "$rigTool" --collect-contact --id boss --name Boss --email boss@example.org --tier tier-owner --reached-by keeper-x
rigAs rig team-rig bash "$rigTool" --collect-contact --id ada --name Ada --email ada@example.org --tier tier-admin --reached-by keeper-x
rigAs rig team-rig bash "$rigTool" --collect-contact --id dan --name Dan --email dan@example.org --tier tier-admin --reached-by keeper-x
for rigClient in boss ada dan ; do
	rigIn="$rigTmp/client-$rigClient/ws/.local/agents/rig-client/key.pub" rigAs rig team-rig bash "$rigTool" --collect-rig-client --contact "$rigClient" --workspace "Laptop"
	[ "$rigRc" = 0 ] || rigRefuse "the key of client $rigClient could not be registered: $( cat "$rigTmp/err" )"
done
rigIn=""
mkdir -p "$rigTmp/rbin" "$rigTmp/bin"
cat > "$rigTmp/carrier.sh" <<RIG_CARRIER
#!/usr/bin/env bash
cd "$rigTmp/rig/ws" && exec env -i MDAT_WORKSPACE_MODE=team-rig MDAT_RIG_CALL_MEMBER=keeper-x RIG_TMP="$rigTmp" HOME="$rigTmp/rig/home" PATH="$rigTmp/rbin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/rig/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \\
	MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/rig/data" bash "$rigTools" --intern-rig-gateway --stdio --rig-name rig.example
RIG_CARRIER
chmod +x "$rigTmp/carrier.sh"
printf '#!/usr/bin/env bash\nexec bash "%s/carrier.sh"\n' "$rigTmp" > "$rigTmp/bin/ssh"
chmod +x "$rigTmp/bin/ssh"
rigField(){ printf '%s' "$1" | LC_ALL=C awk -v jsonPath="$2" -v optionalFlag=1 -f "$rigHere/harness/AgentsHarnessJsonField.awk" || : ; }
rigRaw(){ ## client side, frame text -- the link run with the frame sent as it stands, every frame the rig answers with, one a line, in frames.out; ends at `end` or `denied`
	local rawSide="$1" ; printf '%s' "$2" > "$rigTmp/frame.txt" ; rigAs "$rawSide" rig-client bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigLink.decl.include"
		RawHandler(){ local rawLine ; printf "%s\n" "$( cat "$RIG_TMP/frame.txt" )" >&3 ; while IFS= read -r -t 20 -u 4 rawLine ; do printf "%s\n" "$rawLine" ; case "$rawLine" in "{\"frameOp\":\"end\""*|"{\"frameOp\":\"result\""*|"{\"frameOp\":\"denied\""*) break ;; esac ; done ; printf "{\"frameOp\":\"bye\"}\n" >&3 ; }
		AgentsToolsRigLinkOpen rig.example RawHandler "$RIG_TMP/carrier.sh"'
	cp "$rigTmp/out" "$rigTmp/frames.out"
}
rigLastFrame(){ tail -1 "$rigTmp/frames.out" ; }
rigFlowDir="$rigTmp/rig/ws/.local/agents/rig-flow/boss-laptop" rigSpawned="$rigTmp/client-boss/ws/.local/agents/spawned" rigEnvFile="$rigTmp/client-boss/ws/.local/.agents/magic-team.agent.env"
rigFlow(){ ## words... -- `--rig-flow` of the client boss
	rigAs client-boss rig-client bash "$rigTools" --rig-flow "$@"
}
rigList(){ ## -- the sessions the rig lists, in out
	rigAs rig team-rig bash "$rigTool" --rig-client-sessions
}
rigRecord(){ ## id, status, owner -- a spawn record of the client, written whole
	mkdir -p "$rigSpawned/$1"
	printf -- '---\nsession-id: %s\nspawn-id: %s\nowner: %s\nstatus: %s\nstarted-at: 2026-12-24 10:00 +0200\ndescription: A secret errand of the owner\nsession-comment: a private comment\n---\n\n# Spawn session: %s\n' "$1" "$1" "$3" "$2" "$1" > "$rigSpawned/$1/$1.spawn.md"
}
rigRecord sess-old spawn-succeeded keeper-x
rigRecord sess-run spawn-started keeper-x
rigRecord sess-plain spawn-started plain-agent

echo "-- 1. the setting is not set --"
rigFlow pump
rigList
rigAssert "nothing is sent: the rig has no session of the client" "$rigRc $( wc -c < "$rigTmp/out" | tr -d ' ' ) $( ls "$rigFlowDir/sessions" 2> /dev/null | awk 'END { print NR ; }' )" "0 0 0"

echo "-- 2. the setting is on --"
printf 'MDAT_RIG_REPORT_SESSIONS=yes\n' >> "$rigEnvFile"
rigFlow pump
rigList
rigAssert "the first round announces what runs now, and none of the history, and no plain agent" "$( awk -F'\t' '{ printf "%s:%s:%s:%s ", $1, $2, $4, $5 ; }' "$rigTmp/out" )" "local:sess-run:running:keeper-x "
rigAssert "the rig’s record holds no description and no comment" "$( grep -c -i 'secret\|comment\|description' "$rigFlowDir/sessions/sess-run.md" || : )" "0"
sleep 1
rigRecord sess-run spawn-succeeded keeper-x
rigRecord sess-new spawn-failed keeper-y
rigFlow pump
rigList
rigAssert "a record that changed is announced again, a new one too, in the states the rig knows" "$( awk -F'\t' '{ printf "%s:%s:%s ", $2, $4, $5 ; }' "$rigTmp/out" )" "sess-new:failed:keeper-y sess-run:ended:keeper-x "
rigBefore="$( ls "$rigTmp/client-boss/ws/.local/agents/rig-client/flow/out" | tail -n 1 )"
rigFlow pump
rigAssert "a round with nothing changed sends nothing" "$( ls "$rigTmp/client-boss/ws/.local/agents/rig-client/flow/out" | tail -n 1 )" "$rigBefore"

echo "-- 3. the report by hand --"
sleep 1
rigRecord sess-hand spawn-started keeper-z
rigFlow report
rigFlow pump
rigList
rigAssert "report keeps the changed records for the next round, which sends them once" "$( awk -F'\t' '{ printf "%s ", $2 ; }' "$rigTmp/out" )" "sess-hand sess-new sess-run "

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
