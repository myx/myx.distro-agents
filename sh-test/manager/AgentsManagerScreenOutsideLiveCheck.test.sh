#!/usr/bin/env bash
## Behavioural check on the root Jira and Confluence of the console’s Magic Team block, run rather than read, through the real dispatcher: its two operations and its page.
## Held: before a search it says what to press; one line of words is looked up in both sites, and a site that cannot be asked says why in its place;
## a find selected shows its facts, its address, its text and its comments, by the same steps as the rig portal; a search of two letters is refused.
## Offline: a rig workspace and team-data store of this check’s own, a stand-in curl that answers for the two sites, and no session of this machine.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenOutsideLiveCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
export TZ=UTC
. "$rigPackage/sh-test/check-fixtures/manager-screen.live-rig.include.sh" || exit 1
rigLiveSetup
trap 'rigLiveEnd ; rm -rf -- "$rigTmp"' EXIT

## the account of the sites is the coordinator's
rigLiveSkill magic-coordinator SKILL.md <<< $'---\nname: magic-coordinator\ndescription: rig member\n---'
rigLiveSkill magic-coordinator magic-coordinator.basic.md <<< $'---\nname: magic-coordinator\n---\nrig identity'

## stands in for the two sites: what it answers is told by the address asked
cat > "$rigTmp/bin/curl" <<'RIGCURL'
#!/bin/sh
cat > /dev/null
siteAddress=""
for curlWord in "$@" ; do case "$curlWord" in https://*) siteAddress="$curlWord" ;; esac ; done
printf '%s\n' "$siteAddress" >> "${0%/bin/curl}/asked"
case "$siteAddress" in
	*broken*|*/wiki/*halfway*) printf '{}\n500' ;;
	*/rest/api/3/issue/RMM-7*) cat "${0%/bin/curl}/issue" ;;
	*/rest/api/3/issue/RMM-9*) printf '[]\n200' ;;
	*/rest/api/3/search*nothing*) printf '{"isLast":true,"issues":[]}\n200' ;;
	*/rest/api/3/search*) cat "${0%/bin/curl}/issues" ;;
	*/wiki/api/v2/pages/42*) cat "${0%/bin/curl}/page" ;;
	*/wiki/rest/api/search*nothing*) printf '{"results":[]}\n200' ;;
	*/wiki/rest/api/search*) cat "${0%/bin/curl}/pages" ;;
	*) printf '{}\n404' ;;
esac
RIGCURL
chmod +x "$rigTmp/bin/curl" || exit 1
printf '%s\n200' '{"isLast":true,"issues":[{"key":"RMM-7","fields":{"summary":"The \"lamp\" of the hall","status":{"name":"In Progress"},"issuetype":{"name":"Bug"},"assignee":null,"updated":"2026-12-20T10:00:00.000+0000"}}]}' > "$rigTmp/issues"
printf '%s\n200' '{"key":"RMM-7","fields":{"summary":"The \"lamp\" of the hall","status":{"name":"In Progress"},"issuetype":{"name":"Bug"},"assignee":{"displayName":"Ada One"},"updated":"2026-12-20T10:00:00.000+0000","comment":{"total":1,"comments":[{"id":"9","author":{"displayName":"Ben Two"},"created":"2026-12-21T10:00:00.000+0000"}]}},"renderedFields":{"description":"<p>It is <b>dark</b> since noon.</p>","comment":{"comments":[{"id":"9","body":"<p>The fuse is fine.</p>"}]}}}' > "$rigTmp/issue"
printf '%s\n200' '{"results":[{"content":{"id":"42","type":"page"},"title":"Lamps","lastModified":"2026-12-21T10:00:00.000Z","url":"/spaces/HALL/pages/42/Lamps"}]}' > "$rigTmp/pages"
printf '%s\n200' '{"id":"42","title":"Lamps","version":{"number":3,"createdAt":"2026-12-21T10:00:00.000Z"},"body":{"storage":{"value":"<h2>Where they hang</h2><p>In the hall.</p>"}},"_links":{"webui":"/spaces/HALL/pages/42/Lamps"}}' > "$rigTmp/page"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	[ $# = 3 ] || rigRefuse "an assertion of $# words: $1"
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigHold(){ ## what is asserted, drive, the words the frame holds...
	local holdName="$1" holdDrive="$2" holdWord holdMissing=""
	shift 2
	for holdWord in "$@" ; do
		[ "$( rigLiveHolds "$holdDrive" "$holdWord" )" = yes ] || holdMissing+="[$holdWord]"
	done
	rigAssert "$holdName" "$holdMissing" ""
}
rigIds(){ ## drive, tag -- the ids the driver printed on its `<tag>=` line of that drive
	LC_ALL=C sed -n "s/^$2=//p" "$rigTmp/screen-$1.out" | sed -n 1p
}
rigEnv=( env -i HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MDAT_WORKSPACE_MODE=team-rig MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigStore" MDAT_SKILLSET_ROOT="$rigHome/skills" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" )
rigCall(){ ## the words of the operation... -- what it printed, its errors too, then its exit status on a line
	local callStatus=0
	( cd "$rigWs" && "${rigEnv[@]}" bash "$rigFn" "$@" ) 2>&1 < /dev/null || callStatus=$?
	printf '%s\n' "$callStatus"
}
rigDrive(){ ## tag, the rest of the script as printf text -- the screen in the root
	rigLiveWhere "$1"
	printf '%b' "size 130 40\nturn\nwait list 20\nat @outside\nturn 2\n$2" | rigLiveDrive
}
## the keys that open the form on the first row, type the words given and search
rigTyped(){ ## the keys of the words
	printf 'select ask\\nturn\\nkeys ENTER\\nturn\\nkeys %s ENTER\\nturn 2\\nwait list 60\\nturn 2\\n' "$1"
}

echo "-- 1. a rig with no account there --"
rigLiveWhere home
printf 'turn\nwait list 20\nat magic-team\nturn\nrowids IDS\n' | rigLiveDrive
rigAssert "Jira and Confluence stands after Products and before Tools" "$( rigIds home IDS )" ".. activity launch team teamdata contacts rigclients products outside search tools routines planning schedule"
rigDrive before 'rowids IDS\nshow PAGE\n'
rigAssert "before a search the page holds the line that starts one" "$( rigIds before IDS )" ".. ask"
rigHold "and says that nothing was searched yet, and what to press" before "Nothing was searched yet" "Enter"
rigAssert "no search is sent before the words are typed" "$( rigLiveCalls '^--manager-outside-search' before )" "0"
rigDrive bare "$( rigTyped 'l a m p' )rowids IDS\nshow PAGE\n"
rigAssert "with no account each site says so in a row of its own" "$( rigIds bare IDS )" ".. ask jira confluence"
rigHold "in words" bare "this rig has no account there"

( cd "$rigWs" && for rigKey in JIRA CONFLUENCE ; do
	printf '%s_SITE=acme.example.org\n%s_USER=bot@example.org\n%s_API_TOKEN=none\n' "$rigKey" "$rigKey" "$rigKey"
done ) > "$rigWs/.local/.agents/magic-coordinator.agent.env" || rigRefuse "the account could not be written"

echo "-- 2. the operations --"
rigFound="$( rigCall --manager-outside-search 'the "lamp"' )"
rigAssert "a search answers a line for each site, as the rig portal gets it" "$( printf '%s\n' "$rigFound" | LC_ALL=C sed -E 's/^(found.\{"command":"outside-found","arguments":\{"source":"[a-z]*").*"id":"([^"]*)".*$/\1 \2/' )" \
	"$( printf 'found\t{"command":"outside-found","arguments":{"source":"jira" RMM-7\nfound\t{"command":"outside-found","arguments":{"source":"confluence" 42\n0' )"
rigAssert "two letters are refused, once" "$( rigCall --manager-outside-search ab | grep -c 'takes 3 to 200 characters' )" "1"
rigAssert "and that is a failure" "$( rigCall --manager-outside-search ab | tail -n 1 )" "1"
rigAssert "a document of another source, and one with no source, is refused with the form it takes" "$( { rigCall --manager-outside-read trello/7 ; rigCall --manager-outside-read jira ; } | grep -c 'a document is jira/<key> or confluence/<id>' )" "2"
rigAssert "so is one the site has not" "$( rigCall --manager-outside-read jira/RMM-8 | grep -c 'jira has no RMM-8' )" "1"
rigAssert "an answer that is no document is told in one line" "$( rigCall --manager-outside-read jira/RMM-9 )" "$( printf 'DistroAgentsTools: ⛔ ERROR: --manager-outside-read: jira did not answer\n1' )"
rigAssert "and a call with no words" "$( rigCall --manager-outside-search | tail -n 1 )" "1"

echo "-- 3. the page --"
rigDrive found "$( rigTyped 'l a m p' )rowids IDS\nshow PAGE\n"
rigAssert "the finds of both sites stand under the line of the search" "$( rigIds found IDS )" ".. ask jira/RMM-7 confluence/42"
rigHold "each by its name and its site, and the page says what was searched" found 'The "lamp" of the hall' "Lamps" "Jira" "Confluence" "lamp"
rigDrive none "$( rigTyped 'n o t h i n g' )rowids IDS\nshow PAGE\n"
rigAssert "a site that has nothing says so in its place" "$( rigIds none IDS )" ".. ask jira confluence"
rigHold "in words" none "nothing found"
rigDrive half "$( rigTyped 'h a l f w a y' )rowids IDS\nshow PAGE\n"
rigAssert "a site that refuses leaves the finds of the other" "$( rigIds half IDS )" ".. ask jira/RMM-7 confluence"
rigHold "and says why in its place" half "Confluence: did not answer"
rigDrive again "$( rigTyped 'l a m p' )select ask\nturn\nkeys ENTER\nturn\nkeys b r o k e n ENTER\nturn\nrowids IDS\nshow PAGE\nwait list 60\nturn 2\nkeys ENTER\nturn\nshow LAST\n"
rigAssert "a new search takes the finds of the old one away at once" "$( rigIds again IDS )" ".. ask"
rigAssert "and says what is searched" "$( grep '^PAGE' "$rigTmp/screen-again.out" | grep -c 'Searching: lampbroken' )" "1"
rigAssert "where no site answers the page says so" "$( grep '^LAST' "$rigTmp/screen-again.out" | grep -c 'Not searched: lampbroken' )" "1"
rigDrive short "$( rigTyped 'a b' )get SHORT\nshow PAGE\n"
rigHold "a search of two letters says what it takes" short "3 to 200 characters"
rigAssert "is not sent" "$( rigLiveCalls '^--manager-outside-search' short )" "0"
rigAssert "and stays in its form" "$( rigDialog short SHORT ; printf '%s' "$rigDialogKind" )" "opened"
## the screen of a drive runs in the time of this computer: ten in the morning UTC of the twentieth and of the day after, there
rigTimes="$( env -u TZ "$rigPython" -I -c 'import time ; print(*(time.strftime("%Y-%m-%d %H:%M", time.localtime(rigEpoch)) for rigEpoch in (1797760800, 1797847200)), sep="|")' )" || rigRefuse "the times could not be written"
rigDrive issue "$( rigTyped 'l a m p' )select jira/RMM-7\nturn 8\nwait view 60\nturn 2\nshow PAGE\n"
rigHold "a task shows its facts and its address" issue "Bug" "In Progress" "Ada One" "${rigTimes%|*}" "https://acme.example.org/browse/RMM-7"
rigHold "its text, drawn and not as marks" issue "It is dark since noon."
rigHold "and its comments, with who wrote them" issue "Comments" "Ben Two, ${rigTimes#*|}" "The fuse is fine."
rigDrive page "$( rigTyped 'l a m p' )select confluence/42\nturn 8\nwait view 60\nturn 2\nshow PAGE\n"
rigHold "a page shows its version, its address and its text" page "version" "https://acme.example.org/wiki/spaces/HALL/pages/42/Lamps" "Where they hang" "In the hall."
rigAssert "a page has no comments to show" "$( rigLiveHolds page "Comments" )" "no"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN OUTSIDE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_SCREEN_OUTSIDE: OK (%d assertions, offline, the real dispatcher)\n' "$rigPassCount"
