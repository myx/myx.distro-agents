#!/usr/bin/env bash
## Behavioural check on `DistroAgentsKnowledge.fn.sh`: a query is an AND of terms and groups over the sources added, answered as markdown sections or, under `--mdat-output-format json`, as JSON entries.
## Held, over a rig team data store and a rig distro workspace: the sources and the acting member's own inbox, the grammar, the nesting markdown, the project docs, the refusals, the index (fused, fallback, read set, one resolver) and the limit spent on readable files.
## Offline: the rig's own team data store and workspace.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigKnowledge="$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsKnowledge.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsKnowledgeQueryCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents" "$rigTmp/home" "$rigTmp/skills"
. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
## Every item the query reads, and the folder it lies in, is written by its store's own writer (rig-owner-writes.include.sh).
rigBodyCount=0
rigStoreBody(){ ## text -- the path of a body file holding it
	rigBodyCount=$(( rigBodyCount + 1 ))
	printf '%s\n' "$1" > "$rigTmp/body$rigBodyCount"
	printf '%s' "$rigTmp/body$rigBodyCount"
}
rigItem(){ ## selector (`board backlog task-x.md`, `inbox keeper-rig note-x.md`), body text
	rigStoreItem "$rigTmp" "$rigData" "$rigWs" keeper-rig "$1" "$( rigStoreBody "$2" )" \
		|| rigRefuse "could not build the fixture item $1 through its store's own writer"
}

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigQuery(){ ## result name, words... -- one query as keeper-rig's run; rc in <name>.rc
	local queryName="$1" queryRc=0
	shift
	( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
		MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_SPAWN_AGENT=keeper-rig MDAT_SPAWN_SESSION_ID=rig-knowledge-run \
		bash "$rigKnowledge" "$@" ) > "$rigTmp/$queryName.out" 2> "$rigTmp/$queryName.err" < /dev/null || queryRc=$?
	printf '%s' "$queryRc" > "$rigTmp/$queryName.rc"
}
rigConsole(){ ## result name, words... -- one query as the console: no acting member; rc in <name>.rc
	local consoleName="$1" consoleRc=0
	shift
	( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
		MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigTmp/skills" \
		bash "$rigKnowledge" "$@" ) > "$rigTmp/$consoleName.out" 2> "$rigTmp/$consoleName.err" < /dev/null || consoleRc=$?
	printf '%s' "$consoleRc" > "$rigTmp/$consoleName.rc"
}
rigHolds(){ ## result name, text -- yes or no
	if grep -q -F -- "$2" "$rigTmp/$1.out" 2> /dev/null ; then printf yes ; else printf no ; fi
}

echo "-- 1. board items: the snippet holding the word, with its item named --"
rigItem "board backlog task-20261019T0100Z-rig-alpha.md" "$( printf -- '---\ntype: task\nowner: keeper-rig\n---\n\n# Rig task alpha\n\nThe RIGWORDONE and the RIGWORDTWO stand here together.\n' )"
rigItem "board backlog task-20261019T0101Z-rig-beta.md" "$( printf -- '---\ntype: task\nowner: keeper-rig\n---\n\n# Rig task beta\n\nOnly the RIGWORDONE stands here.\n' )"
rigItem "board backlog task-20261019T0102Z-rig-gamma.md" "$( printf -- '---\ntype: task\nowner: keeper-rig\n---\n\n# Rig task gamma\n\nNothing of the words here.\n' )"
rigItem "inbox keeper-rig note-20261019T0103Z-rig-note.md" "$( printf -- '---\ntype: note\nfrom: magic-coordinator\n---\n\nThe RIGINBOXWORD of a note.\n' )"
rigQuery one --add-board-items --query-keyword RIGWORDONE
rigAssert "exit 0; alpha and beta shown, each named, gamma not" "$( cat "$rigTmp/one.rc" ):$( rigHolds one task-20261019T0100Z-rig-alpha ):$( rigHolds one task-20261019T0101Z-rig-beta ):$( rigHolds one task-20261019T0102Z-rig-gamma )" "0:yes:yes:no"
rigAssert "the snippet is the text that holds the word"         "$( rigHolds one 'Only the RIGWORDONE stands here.' )" "yes"
echo "-- 2. two keywords: AND --"
rigQuery two --add-board-items --query-keyword RIGWORDONE --query-keyword RIGWORDTWO
rigAssert "only alpha, which holds both"                        "$( cat "$rigTmp/two.rc" ):$( rigHolds two task-20261019T0100Z-rig-alpha ):$( rigHolds two task-20261019T0101Z-rig-beta )" "0:yes:no"
echo "-- 3. inbox items --"
rigQuery inbox --add-inbox-items --query-keyword RIGINBOXWORD
rigAssert "the note shown, named"                               "$( cat "$rigTmp/inbox.rc" ):$( rigHolds inbox note-20261019T0103Z-rig-note )" "0:yes"
echo "-- 4. JSON under --mdat-output-format json --"
rigQuery json --mdat-output-format json --add-board-items --query-keyword RIGWORDTWO
rigAssert "JSON, each entry with its source"                    "$( cat "$rigTmp/json.rc" ):$( python3 -I -c 'import json, sys
try:
	jsonData = json.load( open( sys.argv[1] ) )
except Exception:
	print( "no-json" ) ; sys.exit( 0 )
jsonText = json.dumps( jsonData )
print( "json" if "task-20261019T0100Z-rig-alpha" in jsonText else "json-without-source" )' "$rigTmp/json.out" 2> /dev/null )" "0:json"
echo "-- 5. the vault is kept: taken as a source, and read once it has content --"
rigQuery vault --add-vault-items --query-keyword RIGWORDONE
rigAssert "no vault/ yet: accepted, rc 0, nothing shown"                 "$( cat "$rigTmp/vault.rc" ):$( rigHolds vault RIGWORDONE ):$( LC_ALL=C grep -c . "$rigTmp/vault.out" || : )" "0:no:0"
rigItem "vault verbatim-20261019T0200Z-rig-vault.md" "$( printf -- '---\ntype: verbatim-note\n---\n\n# Rig vault item\n\nThe RIGVAULTWORD of a document.\n' )"
rigQuery vault2 --add-vault-items --query-keyword RIGVAULTWORD
rigAssert "a text file under vault/: shown, named"                       "$( cat "$rigTmp/vault2.rc" ):$( rigHolds vault2 verbatim-20261019T0200Z-rig-vault ):$( rigHolds vault2 'The RIGVAULTWORD of a document.' )" "0:yes:yes"

echo "-- 6. the grammar: groups, pattern, glob, any case --"
rigQuery or --add-board-items --add-inbox-items --query-open-or --query-keyword RIGWORDTWO --query-keyword RIGINBOXWORD --query-close
rigAssert "open-or: the item with the one word and the note with the other, not the item with neither" "$( rigHolds or task-20261019T0100Z-rig-alpha ):$( rigHolds or note-20261019T0103Z-rig-note ):$( rigHolds or task-20261019T0101Z-rig-beta ):$( rigHolds or task-20261019T0102Z-rig-gamma )" "yes:yes:no:no"
rigQuery and --add-board-items --query-open-and --query-keyword RIGWORDONE --query-keyword RIGWORDTWO --query-close
rigAssert "open-and: both words, as two keywords at the top"             "$( rigHolds and task-20261019T0100Z-rig-alpha ):$( rigHolds and task-20261019T0101Z-rig-beta )" "yes:no"
rigQuery nested --add-board-items --query-keyword RIGWORDONE --query-open-or --query-keyword RIGWORDTWO --query-keyword gamma --query-close
rigAssert "a group inside the top AND: RIGWORDONE and (RIGWORDTWO or gamma)" "$( rigHolds nested task-20261019T0100Z-rig-alpha ):$( rigHolds nested task-20261019T0101Z-rig-beta ):$( rigHolds nested task-20261019T0102Z-rig-gamma )" "yes:no:no"
rigQuery case --add-board-items --query-keyword rigwordtwo
rigAssert "a keyword in any case"                                        "$( rigHolds case task-20261019T0100Z-rig-alpha )" "yes"
rigQuery pattern --add-board-items --query-pattern '^Only the RIG[A-Z]+ stands'
rigAssert "a pattern is an extended regular expression on a line"        "$( rigHolds pattern task-20261019T0101Z-rig-beta ):$( rigHolds pattern task-20261019T0100Z-rig-alpha )" "yes:no"
rigQuery glob --add-board-items --query-glob '*stand here together*'
rigAssert "a glob is shell-style on a whole line"                        "$( rigHolds glob task-20261019T0100Z-rig-alpha ):$( rigHolds glob task-20261019T0101Z-rig-beta )" "yes:no"

echo "-- 7. the inbox is the acting member's own; the console reads every member's --"
rigStoreItem "$rigTmp" "$rigData" "$rigWs" magic-coordinator "inbox-processed keeper-rig note-20261019T0104Z-rig-done.md" "$( rigStoreBody "$( printf -- '---\ntype: note\nfrom: magic-coordinator\n---\n\nThe RIGPROCWORD of a note done.\n' )" )" \
	|| rigRefuse "could not build the processed inbox item note-20261019T0104Z-rig-done.md"
rigStoreItem "$rigTmp" "$rigData" "$rigWs" magic-coordinator "inbox keeper-other note-20261019T0105Z-rig-other.md" "$( rigStoreBody "$( printf -- '---\ntype: note\nfrom: magic-coordinator\n---\n\nThe RIGOTHERWORD of another member.\n' )" )" \
	|| rigRefuse "could not build the inbox item note-20261019T0105Z-rig-other.md"
rigQuery own --add-inbox-items --query-keyword RIGPROCWORD
rigQuery other --add-inbox-items --query-keyword RIGOTHERWORD
rigAssert "keeper-rig: its processed/ note shown, another member's note not" "$( rigHolds own note-20261019T0104Z-rig-done ):$( rigHolds other note-20261019T0105Z-rig-other )" "yes:no"
rigConsole console --add-inbox-items --query-keyword RIGOTHERWORD
rigAssert "the console: another member's note shown too"                 "$( cat "$rigTmp/console.rc" ):$( rigHolds console note-20261019T0105Z-rig-other )" "0:yes"

echo "-- 8. the markdown is the nesting engine's --"
rigQuery shape --add-board-items --query-keyword RIGWORDONE
rigAssert "the source is a section and the section that answers is under it" "$( grep -c -x -F '# board/backlog/task-20261019T0101Z-rig-beta.md' "$rigTmp/shape.out" || : ):$( grep -c -x -F '## Rig task beta' "$rigTmp/shape.out" || : )" "1:1"
rigAssert "the front matter is not carried, and a section that does not answer is not there" "$( rigHolds shape 'owner: keeper-rig' ):$( rigHolds shape 'Rig task gamma' )" "no:no"
rigQuery shapejson --mdat-output-format json --add-board-items --query-keyword RIGWORDONE
rigAssert "JSON: an entry for each section, with its store and section"  "$( python3 -I -c 'import json, sys
jsonData = json.load( open( sys.argv[1] ) )
print( ",".join( sorted( entryRow["source"].split("/")[-1] + ":" + entryRow["store"] + ":" + entryRow["section"] for entryRow in jsonData["entries"] ) ) )' "$rigTmp/shapejson.out" 2> /dev/null )" "task-20261019T0100Z-rig-alpha.md:board:Rig task alpha,task-20261019T0101Z-rig-beta.md:board:Rig task beta"

echo "-- 9. the project docs, over a rig distro workspace --"
rigDws="$rigTmp/dws"
. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-distro-workspace.include.sh" || { echo "⛔ ERROR: the distro workspace fixture is missing -- refusing to report a result" >&2 ; exit 1 ; }
if rigDistroPath > /dev/null && rigDistroWorkspace "$rigDws" rig && rigDistroProject "$rigDws" rig rig.alpha $'Requires: \\\n\trig/rig.beta \\\n\n' && rigDistroProject "$rigDws" rig rig.beta "" && rigDistroProject "$rigDws" rig util.workspace-rig "" && rigDistroProject "$rigDws" rig util.repository-rig "" ; then
	mkdir -p "$rigDws/source/rig/rig.alpha/docs/sub"
	printf '# Alpha\n\n## Alpha rules\n\nThe RIGDOCWORD in a rule.\n\n## Other\n\nNothing.\n' > "$rigDws/source/rig/rig.alpha/MAGIC.md"
	printf 'The RIGDOCWORD of a readme, ahead of its first heading.\n\n# Alpha readme\n\nMore.\n' > "$rigDws/source/rig/rig.alpha/README.md"
	printf '# Guide\n\nThe RIGDOCWORD in a guide.\n' > "$rigDws/source/rig/rig.alpha/docs/guide.md"
	printf '# Deep\n\nThe RIGDOCWORD deep down.\n' > "$rigDws/source/rig/rig.alpha/docs/sub/deep.md"
	printf '# Beta\n\nThe RIGDOCWORD of beta.\n' > "$rigDws/source/rig/rig.beta/README.md"
	printf '# Workspace\n\nThe RIGDOCWORD of the workspace.\n' > "$rigDws/source/rig/util.workspace-rig/README.md"
	printf '# Repository\n\nThe RIGDOCWORD of the repository.\n' > "$rigDws/source/rig/util.repository-rig/README.md"
	rigDocs(){ ## result name, words...
		local docsName="$1" docsRc=0
		shift
		( cd "$rigDws" && env -i HOME="$rigTmp/home" PATH="$( rigDistroPath )" MMDAPP="$rigDws" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
			python3 -I -B "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-exec.py" --alarm 300 -- bash "$rigKnowledge" "$@" ) > "$rigTmp/$docsName.out" 2> "$rigTmp/$docsName.err" < /dev/null || docsRc=$?
		printf '%s' "$docsRc" > "$rigTmp/$docsName.rc"
	}
	rigDocs docs --add-source-docs --query-keyword RIGDOCWORD
	rigAssert "no selector: every project's MAGIC.md, README.md and docs/**.md, the repository's and the workspace's" "$( cat "$rigTmp/docs.rc" ):$( for rigSrc in rig.alpha/MAGIC.md rig.alpha/README.md rig.alpha/docs/guide.md rig.alpha/docs/sub/deep.md rig.beta/README.md util.workspace-rig/README.md util.repository-rig/README.md ; do rigHolds docs "# source/rig/$rigSrc" ; done | LC_ALL=C tr '\n' ' ' )" "0:yesyesyesyesyesyesyes"
	rigAssert "the MAGIC.md section that answers is under its source; the one that does not is not there" "$( grep -c -x -F '### Alpha rules' "$rigTmp/docs.out" || : ):$( rigHolds docs 'Nothing.' )" "1:no"
	rigAssert "the lines ahead of a README's first heading answer too"      "$( rigHolds docs 'The RIGDOCWORD of a readme, ahead of its first heading.' ):$( rigHolds docs 'More.' )" "yes:no"
	rigDocs one --select-one-project rig/rig.alpha --add-source-docs --query-keyword RIGDOCWORD
	rigAssert "a selector: that project's docs, and the workspace's and its repository's still, not another project's" "$( cat "$rigTmp/one.rc" ):$( rigHolds one '# source/rig/rig.alpha/MAGIC.md' ):$( rigHolds one '# source/rig/rig.beta/README.md' ):$( rigHolds one '# source/rig/util.workspace-rig/README.md' ):$( rigHolds one '# source/rig/util.repository-rig/README.md' )" "0:yes:no:yes:yes"
	rigDocs req --select-one-project rig/rig.alpha --select-required --add-source-docs --query-keyword RIGDOCWORD
	rigAssert "--select-required, as ListDistroProjects reads it: the selected project's required project's docs are searched, only with it" "$( cat "$rigTmp/req.rc" ):$( rigHolds req '# source/rig/rig.beta/README.md' ):$( rigHolds req '# source/rig/rig.alpha/MAGIC.md' ):$( rigHolds one '# source/rig/rig.beta/README.md' )" "0:yes:yes:no"
	rigDocsEnv(){ ## result name, one NAME=value for the clean environment (empty for none), words... -- as rigDocs, with that variable set
		local docsEnvName="$1" docsEnvSet="$2" docsEnvRc=0
		shift 2
		local docsEnvRun=( env -i HOME="$rigTmp/home" PATH="$( rigDistroPath )" MMDAPP="$rigDws" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" )
		[ -z "$docsEnvSet" ] || docsEnvRun+=( "$docsEnvSet" )
		( cd "$rigDws" && "${docsEnvRun[@]}" \
			python3 -I -B "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-exec.py" --alarm 300 -- bash "$rigKnowledge" "$@" ) > "$rigTmp/$docsEnvName.out" 2> "$rigTmp/$docsEnvName.err" < /dev/null || docsEnvRc=$?
		printf '%s' "$docsEnvRc" > "$rigTmp/$docsEnvName.rc"
	}
	rigDocsEnv envsel MDSC_SELECT_PROJECTS=rig/rig.alpha --select-from-env --add-source-docs --query-keyword RIGDOCWORD
	rigAssert "--select-from-env with MDSC_SELECT_PROJECTS set: that project's docs, the workspace's and its repository's, not another project's" "$( cat "$rigTmp/envsel.rc" ):$( rigHolds envsel '# source/rig/rig.alpha/MAGIC.md' ):$( rigHolds envsel '# source/rig/rig.beta/README.md' ):$( rigHolds envsel '# source/rig/util.workspace-rig/README.md' ):$( rigHolds envsel '# source/rig/util.repository-rig/README.md' )" "0:yes:no:yes:yes"
	rigAssert "--select-from-env eats no word after it: the source added answers" "$( rigHolds envsel '# source/rig/rig.alpha/docs/guide.md' )" "yes"
	rigDocsEnv envnone MDSC_SELECT_PROJECTS= --select-from-env --add-source-docs --query-keyword RIGDOCWORD
	rigAssert "--select-from-env with MDSC_SELECT_PROJECTS empty: rc 1, the refusal on stderr, nothing on stdout" "$( cat "$rigTmp/envnone.rc" ):$( LC_ALL=C grep -c . "$rigTmp/envnone.out" || : ):$( grep -c -F -e 'no projects selected!' "$rigTmp/envnone.err" || : )" "1:0:1"
	rigEnvsrcRc=0
	( cd "$rigDws" && env -i HOME="$rigTmp/home" PATH="$( rigDistroPath )" MMDAPP="$rigDws" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
		MDAT_DATA_ROOT="$rigData" MDSC_SELECT_PROJECTS="rig/rig.alpha" \
		python3 -I -B "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-exec.py" --alarm 300 -- bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/knowledge/AgentsTools.Knowledge.decl.include" ; AgentsToolsKnowledgeRun md "$@"' -- --select-from-env --add-source-docs --query-keyword RIGDOCWORD ) > "$rigTmp/envsrc.out" 2> "$rigTmp/envsrc.err" < /dev/null || rigEnvsrcRc=$?
	printf '%s' "$rigEnvsrcRc" > "$rigTmp/envsrc.rc"
	rigAssert "the same call from a shell that has sourced the Knowledge include answers the same" "$( cat "$rigTmp/envsrc.rc" ):$( cmp -s "$rigTmp/envsrc.out" "$rigTmp/envsel.out" && printf same || printf differs )" "0:same"
	rigSesReg(){ ## session, words... -- a registration in the rig distro workspace, one line of words, written by the store's own writer
		mkdir -p "$rigDws/.local/agents/sessions/$1"
		( MMDAPP="$rigDws" MDLT_ORIGIN="$rigOrigin" ; . "$rigOrigin/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionProjects.decl.include" && AgentsToolsSessionProjectsAppend "$1" "${@:2}" ) || rigRefuse "the registration of session $1 could not be written by the store's writer"
	}
	rigSesReg rig-docs-reg --select-projects rig/rig.alpha
	rigDocsEnv sess-reg MDAT_SPAWN_SESSION_ID=rig-docs-reg --add-source-docs --query-keyword RIGDOCWORD
	rigAssert "a bare query with a session registration answers the registered project's docs, and the workspace's and its repository's" "$( cat "$rigTmp/sess-reg.rc" ):$( rigHolds sess-reg '# source/rig/rig.alpha/MAGIC.md' ):$( rigHolds sess-reg '# source/rig/rig.beta/README.md' ):$( rigHolds sess-reg '# source/rig/util.workspace-rig/README.md' ):$( rigHolds sess-reg '# source/rig/util.repository-rig/README.md' )" "0:yes:no:yes:yes"
	rigAssert "CONTROL: the same session's registered project's docs do answer, so the absent beta is the selection, not a broken run" "$( rigHolds sess-reg 'The RIGDOCWORD in a rule.' )" "yes"
	rigDocsEnv sess-none MDAT_SPAWN_SESSION_ID=rig-no-reg-session --add-source-docs --query-keyword RIGDOCWORD
	rigAssert "a session with no registration answers with every project, as before" "$( cat "$rigTmp/sess-none.rc" ):$( rigHolds sess-none '# source/rig/rig.alpha/MAGIC.md' ):$( rigHolds sess-none '# source/rig/rig.beta/README.md' ):$( rigHolds sess-none '# source/rig/util.workspace-rig/README.md' ):$( rigHolds sess-none '# source/rig/util.repository-rig/README.md' )" "0:yes:yes:yes:yes"
	rigDocsEnv sess-mdsid MDAT_SESSION_ID=rig-docs-reg --add-source-docs --query-keyword RIGDOCWORD
	rigAssert "a session named by MDAT_SESSION_ID reads its registration, as a spawned one does" "$( cat "$rigTmp/sess-mdsid.rc" ):$( rigHolds sess-mdsid '# source/rig/rig.alpha/MAGIC.md' ):$( rigHolds sess-mdsid '# source/rig/rig.beta/README.md' ):$( rigHolds sess-mdsid '# source/rig/util.workspace-rig/README.md' ):$( rigHolds sess-mdsid '# source/rig/util.repository-rig/README.md' )" "0:yes:no:yes:yes"
	rigDocsEnv sess-hsid harnessSessionId=rig-docs-reg --add-source-docs --query-keyword RIGDOCWORD
	rigAssert "a session named by harnessSessionId reads its registration, as a spawned one does" "$( cat "$rigTmp/sess-hsid.rc" ):$( rigHolds sess-hsid '# source/rig/rig.alpha/MAGIC.md' ):$( rigHolds sess-hsid '# source/rig/rig.beta/README.md' ):$( rigHolds sess-hsid '# source/rig/util.workspace-rig/README.md' ):$( rigHolds sess-hsid '# source/rig/util.repository-rig/README.md' )" "0:yes:no:yes:yes"
	rigDocsEnv sess-ccid CLAUDE_CODE_SESSION_ID=rig-docs-reg --add-source-docs --query-keyword RIGDOCWORD
	rigAssert "a session named by CLAUDE_CODE_SESSION_ID reads its registration, as a spawned one does" "$( cat "$rigTmp/sess-ccid.rc" ):$( rigHolds sess-ccid '# source/rig/rig.alpha/MAGIC.md' ):$( rigHolds sess-ccid '# source/rig/rig.beta/README.md' ):$( rigHolds sess-ccid '# source/rig/util.workspace-rig/README.md' ):$( rigHolds sess-ccid '# source/rig/util.repository-rig/README.md' )" "0:yes:no:yes:yes"
	rigHelperRc=0
	( cd "$rigDws" && env -i HOME="$rigTmp/home" PATH="$( rigDistroPath )" MMDAPP="$rigDws" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
		MDAT_SPAWN_SESSION_ID=rig-docs-reg \
		python3 -I -B "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-exec.py" --alarm 300 -- bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/knowledge/AgentsTools.Knowledge.decl.include" ; AgentsToolsKnowledge' ) > "$rigTmp/sess-helper.out" 2> "$rigTmp/sess-helper.err" < /dev/null || rigHelperRc=$?
	rigAssert "the selector helper with no words names every project, so the index build keeps every project for a registered session" "$rigHelperRc:$( rigHolds sess-helper 'rig/rig.alpha' ):$( rigHolds sess-helper 'rig/rig.beta' )" "0:yes:yes"
	rigDocsEnv sess-own MDAT_SPAWN_SESSION_ID=rig-docs-reg --select-one-project rig/rig.beta --add-source-docs --query-keyword RIGDOCWORD
	rigAssert "a call with its own selector words ignores the registration" "$( cat "$rigTmp/sess-own.rc" ):$( rigHolds sess-own '# source/rig/rig.beta/MAGIC.md' ):$( rigHolds sess-own '# source/rig/rig.beta/README.md' ):$( rigHolds sess-own '# source/rig/rig.alpha/MAGIC.md' ):$( rigHolds sess-own '# source/rig/util.workspace-rig/README.md' )" "0:no:yes:no:yes"
	mkdir -p "$rigDws/rig" && : > "$rigDws/rig/rig.alpha"
	rigSesReg rig-glob-reg --select-projects 'rig/rig.alph?'
	rigAssert "CONTROL: an unprotected split would glob-expand the registered word in the working directory into the project's id" "$( cd "$rigDws" && set -- rig/rig.alph? && printf '%s' "$1" )" "rig/rig.alpha"
	rigDocsEnv sess-glob MDAT_SPAWN_SESSION_ID=rig-glob-reg --add-source-docs --query-keyword RIGDOCWORD
	rigAssert "a registered word with a glob character reaches the selection as given: it selects no project, so the project its expansion names answers nothing" "$( cat "$rigTmp/sess-glob.rc" ):$( rigHolds sess-glob '# source/rig/rig.alpha/MAGIC.md' )" "0:no"
	rigDocsEnv sess-noenv "" --add-source-docs --query-keyword RIGDOCWORD
	rigAssert "a call with no session id answers with every project, as before" "$( cat "$rigTmp/sess-noenv.rc" ):$( rigHolds sess-noenv '# source/rig/rig.alpha/MAGIC.md' ):$( rigHolds sess-noenv '# source/rig/rig.beta/README.md' ):$( rigHolds sess-noenv '# source/rig/util.workspace-rig/README.md' ):$( rigHolds sess-noenv '# source/rig/util.repository-rig/README.md' )" "0:yes:yes:yes:yes"
else
	rigAssert "a rig distro workspace could be made (myx.common on PATH, the fixture)" "no" "yes"
fi

echo "-- 10. refused, rc 1, nothing on stdout --"
rigQuery r1 --query-keyword RIGWORDONE
rigQuery r2 --add-board-items
rigQuery r3 --add-board-items --query-open-or --query-keyword RIGWORDONE
rigQuery r4 --add-board-items --query-keyword RIGWORDONE --query-close
rigQuery r5 --add-board-items --query-keyword RIGWORDONE --bogus
rigAssert "no source, no term, a group not closed, a close that closes none, an unknown option" "$( for rigN in r1 r2 r3 r4 r5 ; do printf '%s:%s ' "$( cat "$rigTmp/$rigN.rc" )" "$( LC_ALL=C grep -c . "$rigTmp/$rigN.out" || : )" ; done )" "1:0 1:0 1:0 1:0 1:0 "
rigAssert "each says what is wrong"                                      "$( grep -c -F -e 'no source added' "$rigTmp/r1.err" ):$( grep -c -F -e 'no query term' "$rigTmp/r2.err" ):$( grep -c -F -e 'not closed' "$rigTmp/r3.err" ):$( grep -c -F -e 'closes no group' "$rigTmp/r4.err" ):$( grep -c -F -e 'invalid option: --bogus' "$rigTmp/r5.err" )" "1:1:1:1:1"
rigQuery r6 --add-board-items --query-pattern '(?i)RIGWORDONE'
rigQuery r7 --add-board-items --query-glob '*[]*'
rigAssert "a pattern and a glob the scan cannot compile: rc 1, nothing on stdout, the term named" "$( for rigN in r6:'(?i)RIGWORDONE' r7:'*[]*' ; do printf '%s:%s:%s ' "$( cat "$rigTmp/${rigN%%:*}.rc" )" "$( LC_ALL=C grep -c . "$rigTmp/${rigN%%:*}.out" || : )" "$( grep -c -F -e "${rigN#*:}" "$rigTmp/${rigN%%:*}.err" || : )" ; done )" "1:0:1 1:0:1 "

echo "-- 11. the index: fused, the fallback, the read set, and the one resolver --"
## A rig workspace of its own: the store's Python standing, an index built at the resolver's root, a vault of two documents and a note in another member's inbox; the model stand-in gives a paraphrase and the words it answers one vector axis.
rigIx="$rigTmp/ix" rigIxData="$rigTmp/ixdata"
rigPythonDir="$( dirname "$( command -v python3 )" )"
rigIxPackage="$rigOrigin/myx/myx.distro-agents"
rigIxLib="$rigTmp/ixlib"
mkdir -p "$rigIx/.local/lancedb/venv/bin" "$rigIx/.local/lancedb/model/potion-base-8M" "$rigIx/.local/agents" "$rigIxLib"
cp "$rigIxPackage/sh-test/check-fixtures/knowledge-store.python.stub.sh" "$rigIx/.local/lancedb/venv/bin/python" || rigRefuse "the Python stand-in is missing"
chmod +x "$rigIx/.local/lancedb/venv/bin/python"
printf 'LANCEDB_MODEL_NAME=potion-base-8M\nLANCEDB_MODEL_REVISION=rig111\nLANCEDB_MODEL_DIM=2\n' > "$rigIx/.local/lancedb/lancedb.env"
cp -R "$rigIxPackage/sh-test/check-fixtures/knowledge-store-lancedb.stub/lancedb" "$rigIxLib/lancedb" || rigRefuse "cannot stage the lancedb stand-in"
cp -R "$rigIxPackage/sh-test/check-fixtures/knowledge-store-model2vec.stub/model2vec" "$rigIxLib/model2vec" || rigRefuse "cannot stage the model2vec stand-in"
rigStoreItem "$rigTmp" "$rigIxData" "$rigWs" keeper-rig "vault note-20260101T0000Z-deploy.md" "$( rigStoreBody "$( printf -- '---\ntype: note\n---\n\n# A deployment\n\nA failed deployment goes back to the earlier build.\n' )" )" \
	|| rigRefuse "could not build the index fixture note-20260101T0000Z-deploy.md"
rigStoreItem "$rigTmp" "$rigIxData" "$rigWs" keeper-rig "vault note-20260101T0001Z-exact.md" "$( rigStoreBody "$( printf -- '---\ntype: note\n---\n\n# An exact term\n\nThe RIGIXEXACTWORD stands here.\n' )" )" \
	|| rigRefuse "could not build the index fixture note-20260101T0001Z-exact.md"
rigStoreItem "$rigTmp" "$rigIxData" "$rigWs" magic-coordinator "inbox keeper-other note-20260101T0002Z-secret.md" "$( rigStoreBody "$( printf -- '---\ntype: note\n---\n\n# A secret\n\nA failed release returns to the previous build.\n' )" )" \
	|| rigRefuse "could not build the index fixture note-20260101T0002Z-secret.md"
rigIxSecret="$( find "$rigIxData/inboxes/keeper-other" -type f -name note-20260101T0002Z-secret.md 2> /dev/null | sed -n 1p )"
[ -n "$rigIxSecret" ] || rigRefuse "the index fixture note-20260101T0002Z-secret.md is not in keeper-other's inbox"
rigIxSections="$( printf '%s\n' "$rigIxData/vault/note-20260101T0000Z-deploy.md" "$rigIxData/vault/note-20260101T0001Z-exact.md" "$rigIxSecret" | LC_ALL=C awk -v queryFormat=index -v dataRoot="${rigIxData%/}/" -f "$rigIxPackage/sh-lib/knowledge/AgentsKnowledgeScan.awk" )"
if printf '%s' "$rigIxSections" | env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin:$rigPythonDir" RIG_LANCEDB_STUB="$rigIxLib" \
	"$rigIx/.local/lancedb/venv/bin/python" "$rigIxPackage/sh-lib/knowledge/AgentsKnowledgeStore.py" build --index "$rigIx/.local/knowledge-index" \
	--model-dir "$rigIx/.local/lancedb/model/potion-base-8M" --model-stamp 'potion-base-8M@rig111@2' > "$rigTmp/ixbuild.out" 2> "$rigTmp/ixbuild.err" ; then
	rigIxQuery(){ ## result name, words... -- a query as keeper-rig's run, over the index rig
		local ixName="$1" ixRc=0
		shift
		( cd "$rigIx" && env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin:$rigPythonDir" MMDAPP="$rigIx" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
			MDAT_DATA_ROOT="$rigIxData" MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_SPAWN_AGENT=keeper-rig MDAT_SPAWN_SESSION_ID=rig-index-run \
			RIG_LANCEDB_STUB="$rigIxLib" \
			bash "$rigKnowledge" "$@" ) > "$rigTmp/$ixName.out" 2> "$rigTmp/$ixName.err" < /dev/null || ixRc=$?
		printf '%s' "$ixRc" > "$rigTmp/$ixName.rc"
	}
	rigIxQuery fused --add-vault-items --query-keyword 'undo the last release'
	rigAssert "a fused query answers a section whose words the query does not share, naming its file and heading path" "$( cat "$rigTmp/fused.rc" ):$( rigHolds fused 'A failed deployment goes back to the earlier build.' ):$( rigHolds fused 'undo' ):$( grep -c -x -F '# vault/note-20260101T0000Z-deploy.md' "$rigTmp/fused.out" || : ):$( grep -c -x -F '## A deployment' "$rigTmp/fused.out" || : )" "0:yes:no:1:1"
	rigIxQuery exact --add-vault-items --query-keyword RIGIXEXACTWORD
	rigAssert "an exact term is answered by the section that holds it, named by its heading path" "$( cat "$rigTmp/exact.rc" ):$( rigHolds exact 'The RIGIXEXACTWORD stands here.' )" "0:yes"
	## A query of words no section holds: the vector leg ranks every row it is shown, so without the floor the index answers with the vault's sections anyway; the stand-in's baseline vector reaches that.
	rigIxQuery nohit --add-vault-items --query-keyword RIGIXNOHITWORD
	rigAssert "a query of words no section holds answers nothing, and says so" "$( cat "$rigTmp/nohit.rc" ):$( LC_ALL=C grep -c . "$rigTmp/nohit.out" || : ):$( grep -c -F 'no section answers the query' "$rigTmp/nohit.err" || : )" "0:0:1"
	rigIxQuery nohitjson --mdat-output-format json --add-vault-items --query-keyword RIGIXNOHITWORD
	rigAssert "and its JSON carries no entry" "$( python3 -I -c 'import json, sys
jsonData = json.load( open( sys.argv[1] ) )
print( "empty" if not jsonData["entries"] else "entries" )' "$rigTmp/nohitjson.out" 2> /dev/null )" "empty"
	rigIxQuery nohitcontrol --add-vault-items --query-keyword 'RIGIXNOHITWORD RIGIXEXACTWORD'
	rigAssert "CONTROL: the same query with one word a section holds answers that section" "$( cat "$rigTmp/nohitcontrol.rc" ):$( rigHolds nohitcontrol 'The RIGIXEXACTWORD stands here.' )" "0:yes"
	## Not installed is the store's Python moved aside: the install is the whole switch, with no setting.
	mv "$rigIx/.local/lancedb" "$rigIx/.local/lancedb.aside"
	rigIxQuery keptoff --add-vault-items --query-keyword RIGIXEXACTWORD
	mv "$rigIx/.local/lancedb.aside" "$rigIx/.local/lancedb"
	mv "$rigIx/.local/knowledge-index" "$rigIx/.local/knowledge-index.aside"
	rigIxQuery keptgone --add-vault-items --query-keyword RIGIXEXACTWORD
	mv "$rigIx/.local/knowledge-index.aside" "$rigIx/.local/knowledge-index"
	rigAssert "with the store not installed, or the index not standing, the answer is today's text search" "$( cat "$rigTmp/keptoff.rc" ):$( cat "$rigTmp/keptgone.rc" ):$( cmp -s "$rigTmp/keptoff.out" "$rigTmp/keptgone.out" && printf same || printf differs ):$( rigHolds keptgone RIGIXEXACTWORD )" "0:0:same:yes"
	## A file the call may not read is filtered before the limit: a row of another member's inbox is never handed to the drop test, so it cannot spend the limit (section 12).
	rigIxQuery dropped --add-vault-items --add-inbox-items --query-keyword 'undo the last release'
	rigAssert "a file outside the sources added does not answer, and no row is dropped after the limit" "$( cat "$rigTmp/dropped.rc" ):$( rigHolds dropped 'A failed release returns to the previous build.' ):$( grep -c -F -e 'section(s) of the index were left out' "$rigTmp/dropped.err" || : )" "0:no:0"
	rigAssert "CONTROL: the same query answers the vault's own sections, so the empty drop count is not an empty answer" "$( rigHolds dropped 'A failed deployment goes back to the earlier build.' ):$( rigHolds dropped 'The RIGIXEXACTWORD stands here.' )" "yes:yes"
	rigIxQuery fusedjson --mdat-output-format json --add-vault-items --query-keyword 'undo the last release'
	rigAssert "the JSON shape is unchanged on the fused path: its source, its store and its heading path" "$( python3 -I -c 'import json, sys
jsonData = json.load( open( sys.argv[1] ) )
print( ",".join( sorted( entryRow["source"] + ":" + entryRow["store"] + ":" + entryRow["section"] for entryRow in jsonData["entries"] ) ) )' "$rigTmp/fusedjson.out" 2> /dev/null )" "vault/note-20260101T0000Z-deploy.md:vault:A deployment,vault/note-20260101T0001Z-exact.md:vault:An exact term"
	rigAssert "the one resolver answers the path the index was built at, and nothing else names it" "$( env -i MMDAPP="$rigIx" MDLT_ORIGIN="$rigOrigin" bash -c '. "'"$rigOrigin"'/myx/myx.distro-agents/sh-lib/knowledge/AgentsTools.KnowledgeIndexPlace.decl.include" ; AgentsToolsKnowledgeIndexPlace' ):$( [ -f "$rigIx/.local/knowledge-index/sections.json" ] && printf built || printf absent ):$( grep -c -F -e '.local/knowledge-index' "$rigIxPackage/sh-lib/knowledge/AgentsTools.KnowledgeIndexPlace.decl.include" || : )" "$rigIx/.local/knowledge-index:built:1"
	rigAssert "the store include names no index path of its own: the place include is the one place" "$( grep -c -F -e '.local/knowledge-index' "$rigIxPackage/sh-lib/knowledge/AgentsTools.KnowledgeStore.decl.include" || : )" 0
else
	rigAssert "the rig index could be built (the store's Python and the two stand-ins)" "$( head -2 "$rigTmp/ixbuild.err" | LC_ALL=C tr '\n' ' ' )" "built"
fi

echo "-- 12. the limit is spent on the files the call may read, not on rows it would drop --"
## The index holds every member's inbox where a call reads its own: 24 rows of another member's inbox outrank one of the acting member's own, and the limit must not let them hide it.
rigLx="$rigTmp/ixlimit" rigLxData="$rigTmp/ixlimitdata" rigLxLib="$rigTmp/ixlimitlib"
mkdir -p "$rigLx/.local/lancedb/venv/bin" "$rigLx/.local/lancedb/model/potion-base-8M" "$rigLx/.local/agents" "$rigLxLib"
cp "$rigIxPackage/sh-test/check-fixtures/knowledge-store.python.stub.sh" "$rigLx/.local/lancedb/venv/bin/python" || rigRefuse "the Python stand-in is missing"
chmod +x "$rigLx/.local/lancedb/venv/bin/python"
printf 'LANCEDB_MODEL_NAME=potion-base-8M\nLANCEDB_MODEL_REVISION=rig111\nLANCEDB_MODEL_DIM=2\n' > "$rigLx/.local/lancedb/lancedb.env"
cp -R "$rigIxPackage/sh-test/check-fixtures/knowledge-store-lancedb.stub/lancedb" "$rigLxLib/lancedb" || rigRefuse "cannot stage the lancedb stand-in"
cp -R "$rigIxPackage/sh-test/check-fixtures/knowledge-store-model2vec.stub/model2vec" "$rigLxLib/model2vec" || rigRefuse "cannot stage the model2vec stand-in"
rigLxAt=0
while [ "$rigLxAt" -lt 24 ] ; do
	rigLxAt=$(( rigLxAt + 1 ))
	rigStoreItem "$rigTmp" "$rigLxData" "$rigLx" magic-coordinator "inbox keeper-other note-20260101T0100Z-other$rigLxAt.md" \
		"$( rigStoreBody "$( printf -- '---\ntype: note\n---\n\n# Another member %s\n\nA failed release returns to the previous build.\n' "$rigLxAt" )" )" > /dev/null 2>&1 \
		|| rigRefuse "could not build the inbox fixture note-20260101T0100Z-other$rigLxAt.md"
done
rigStoreItem "$rigTmp" "$rigLxData" "$rigLx" keeper-rig "inbox keeper-rig note-20260101T0200Z-own.md" \
	"$( rigStoreBody "$( printf -- '---\ntype: note\n---\n\n# The acting member\n\nA failed release returns to the previous build.\n' )" )" > /dev/null 2>&1 \
	|| rigRefuse "could not build the inbox fixture note-20260101T0200Z-own.md"
rigLxOwn="$( find "$rigLxData/inboxes/keeper-rig" -type f -name note-20260101T0200Z-own.md 2> /dev/null | sed -n 1p )"
[ -n "$rigLxOwn" ] || rigRefuse "the own inbox fixture is not in keeper-rig's inbox"
rigLxFiles="$( find "$rigLxData/inboxes" -type f -name '*.md' 2> /dev/null | LC_ALL=C sort )"
set -- $rigLxFiles
[ "$#" -ge 25 ] || rigRefuse "the limit rig holds $# inbox files, and 25 are wanted"
rigLxSections="$( printf '%s\n' $rigLxFiles | LC_ALL=C awk -v queryFormat=index -v dataRoot="${rigLxData%/}/" -f "$rigIxPackage/sh-lib/knowledge/AgentsKnowledgeScan.awk" )"
if printf '%s' "$rigLxSections" | env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin:$rigPythonDir" RIG_LANCEDB_STUB="$rigLxLib" \
	"$rigLx/.local/lancedb/venv/bin/python" "$rigIxPackage/sh-lib/knowledge/AgentsKnowledgeStore.py" build --index "$rigLx/.local/knowledge-index" \
	--model-dir "$rigLx/.local/lancedb/model/potion-base-8M" --model-stamp 'potion-base-8M@rig111@2' > "$rigTmp/lxbuild.out" 2> "$rigTmp/lxbuild.err" ; then
	( cd "$rigLx" && env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin:$rigPythonDir" MMDAPP="$rigLx" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
		MDAT_DATA_ROOT="$rigLxData" MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_SPAWN_AGENT=keeper-rig MDAT_SPAWN_SESSION_ID=rig-limit-run \
		RIG_LANCEDB_STUB="$rigLxLib" \
		bash "$rigKnowledge" --add-inbox-items --query-keyword 'undo the last release' ) > "$rigTmp/lx.out" 2> "$rigTmp/lx.err" < /dev/null || rigLxRc=$?
	rigAssert "with 24 rows of another member's inbox outranking it, the acting member's own row answers" \
		"${rigLxRc:-0}:$( grep -c -F 'The acting member' "$rigTmp/lx.out" || : ):$( grep -c -F 'Another member' "$rigTmp/lx.out" || : )" "0:1:0"
else
	rigAssert "the limit rig's index could be built (the store's Python and the two stand-ins)" "$( head -2 "$rigTmp/lxbuild.err" | LC_ALL=C tr '\n' ' ' )" "built"
fi

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ KNOWLEDGE QUERY CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'KNOWLEDGE_QUERY: OK (%d assertions, offline)\n' "$rigPassCount"
