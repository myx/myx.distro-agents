#!/usr/bin/env bash
## Offline check on `--intern-op-atlassian-confluence-page-delete` reporting a refusal for want of a
## right: the space key and the right the identity lacks are named, and a page that really does not
## read back still reads not found. The fixture is a fake `curl` that records the method and the
## exact path, and answers per method and path. No socket is opened.
## Red recipe: on the tree before the v1 status=any read-back, a delete refused for a right prints
## one not-found sentence with no space and no right in it, and a restricted 403 read is never made.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigInc="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/atlassian/AgentsTools.InternOpAtlassianCall.include"
rigField="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk"
for rigNeed in "$rigInc" "$rigField" ; do
	[ -f "$rigNeed" ] || { echo "⛔ ERROR: no $rigNeed" >&2 ; exit 1 ; }
done
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsAtlassianPageDeleteRefusalCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigCalls="$rigTmp/calls"

rigPass=0 rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
rigAssertHas(){ ## what is asserted, haystack, needle
	case "$2" in
		*"$3"*) rigAssert "$1" yes yes ;;
		*) rigAssert "$1" "$2" "text holding: $3" ;;
	esac
}
rigAssertLacks(){ ## what is asserted, haystack, needle
	case "$2" in
		*"$3"*) rigAssert "$1" "$2" "text with no: $3" ;;
		*) rigAssert "$1" yes yes ;;
	esac
}

## The gates around the transport are not what is under test: they pass without touching a scope,
## and the three CONFLUENCE_* keys in the environment answer the credential whole.
DistroAgentsTools(){ echo "scope-read reached" >&2 ; return 1 ; }
AgentsToolsAssertBareName(){ return 0 ; }
AgentsToolsCommsOwnSideCheck(){ return 0 ; }
AgentsToolsCommsOwnSettingsApply(){ return 0 ; }
## The fake curl records the method and the exact path, then answers the canned body and status of
## that method and path, the way the real one does under `-w '\n%{http_code}'`. A call the rig did
## not lay out answers 500, so a wrong route reads as a failure rather than as a quiet pass.
curl(){
	local curlArg curlMethod=GET curlPath="" curlBodyFile="" curlBodySaid="none"
	while [ $# -gt 0 ] ; do
		case "$1" in
			-X) curlMethod="$2" ; shift 2 ;;
			--data-binary) curlBodyFile="${2#@}" ; curlBodySaid="body" ; shift 2 ;;
			https://*) curlPath="${1#https://}" ; curlPath="/${curlPath#*/}" ; shift ;;
			@-) cat > /dev/null ; shift ;;
			*) shift ;;
		esac
	done
	printf '%s %s %s\n' "$curlMethod" "$curlPath" "$curlBodySaid" >> "$rigCalls"
	[ -z "$curlBodyFile" ] || cp "$curlBodyFile" "$rigTmp/call.body" 2> /dev/null || :
	case "$curlMethod $curlPath" in
		"DELETE /wiki/api/v2/pages/$rigPage") printf '\n%s\n%s' "$rigDeleteBody" "$rigDeleteStatus" ;;
		"GET /wiki/rest/api/content/$rigPage?status=any&expand=space") printf '\n%s\n%s' "$rigReadBody" "$rigReadStatus" ;;
		*) printf '\n%s\n%s' '{"message":"the rig lays out no call like this"}' 500 ;;
	esac
	return 0
}
rigDeleteAnswer(){ ## status, body
	rigDeleteStatus="$1" rigDeleteBody="$2"
}
rigReadAnswer(){ ## status, body
	rigReadStatus="$1" rigReadBody="$2"
}
## One run of the arm, from the include's own dispatcher: rc in rigRc, stdout in rigOut,
## stderr in rigErr.
rigRun(){
	: > "$rigCalls"
	rigRc=0 rigOut="" rigErr=""
	rigErr="$( (
		set -- "$@" ;
		. "$rigInc"
	) 2>&1 > "$rigTmp/out" )" || rigRc=$?
	rigOut="$( cat "$rigTmp/out" )"
}

export CONFLUENCE_SITE="rig-delete.atlassian.invalid" CONFLUENCE_USER="us@rig.invalid" CONFLUENCE_API_TOKEN="rig-token"
MDSC_CMD='DistroAgentsTools'
rigPage="4930174978"
rigSpace="RIGSPACE"
rigPageBody="{\"id\":\"$rigPage\",\"status\":\"current\",\"space\":{\"id\":327682,\"key\":\"$rigSpace\",\"name\":\"Rig\"}}"
rigRestrictedBody='{"statusCode":403,"data":{"authorized":false,"valid":false,"errors":[{"message":{"key":"confluence.content.restricted.inherited","translation":"Parent page view is restricted","args":[]}}],"successful":false},"message":"com.atlassian.confluence.api.service.exceptions.api.PermissionException: Parent page view is restricted"}'
rigTrashBody='{"statusCode":403,"data":{"authorized":false,"valid":false,"errors":[{"message":{"translation":"Unable to trash content","args":[]}}],"successful":false},"message":"com.atlassian.confluence.api.service.exceptions.api.PermissionException: Unable to trash content"}'

## A delete that lands is one call, and no read-back is made for it.
rigDeleteAnswer 204 ""
rigReadAnswer 200 "$rigPageBody"
rigRun --intern-op-atlassian-confluence-page-delete --member routine-delete --page-id "$rigPage"
rigAssert "a delete that lands exits 0" "$rigRc" "0"
rigAssert "and it is the v2 page route, carrying no body" "$( cat "$rigCalls" )" "DELETE /wiki/api/v2/pages/$rigPage none"

## A 404 on a page that reads back is a refusal for want of a right: the space and the right are named.
rigDeleteAnswer 404 '{"errors":[{"status":404,"code":"NOT_FOUND","title":"Cannot find a page with id [4930174978]","detail":null}]}'
rigReadAnswer 200 "$rigPageBody"
rigRun --intern-op-atlassian-confluence-page-delete --member routine-delete --page-id "$rigPage"
rigAssert "a refused delete is still the missing class, rc 8" "$rigRc" "8"
rigAssert "the read-back is v1 with status=any, which names the space v2 hides" "$( LC_ALL=C sed -n 2p "$rigCalls" )" \
	"GET /wiki/rest/api/content/$rigPage?status=any&expand=space none"
rigAssertHas "the answer says this identity may not delete the page" "$rigErr" "may not delete"
rigAssertHas "and it names the space the page is in" "$rigErr" "space $rigSpace"
rigAssertHas "and it names the right that is missing" "$rigErr" "delete right"
rigAssertHas "and it says the page is not missing" "$rigErr" "not missing"

## A page that exists and this identity may not even view: the right it lacks is the view, and the
## space key is said to be unreadable rather than guessed.
rigDeleteAnswer 404 '{"errors":[{"status":404,"code":"NOT_FOUND","title":"Cannot find a page with id [4930174978]","detail":null}]}'
rigReadAnswer 403 "$rigRestrictedBody"
rigRun --intern-op-atlassian-confluence-page-delete --member routine-delete --page-id "$rigPage"
rigAssert "a page hidden behind a restriction is still rc 8" "$rigRc" "8"
rigAssertHas "the answer names the view right it lacks" "$rigErr" "view right"
rigAssertHas "and it is a refusal, not an absence" "$rigErr" "REFUSED"
rigAssertLacks "and no space key is claimed for a page it cannot read" "$rigErr" "$rigSpace"

## A 403 straight from the delete is the same class: the page is there, the delete right is not.
rigDeleteAnswer 403 "$rigTrashBody"
rigReadAnswer 200 "$rigPageBody"
rigRun --intern-op-atlassian-confluence-page-delete --member routine-delete --page-id "$rigPage"
rigAssert "a 403 from the delete exits 7" "$rigRc" "7"
rigAssertHas "and the answer names the space" "$rigErr" "space $rigSpace"
rigAssertHas "and the delete right it lacks" "$rigErr" "delete right"

## The negative arm: a page that does not read back either is the absence reading, and no right is
## claimed for it.
rigDeleteAnswer 404 '{"errors":[{"status":404,"code":"NOT_FOUND","title":"Cannot find a page with id [4930174978]","detail":null}]}'
rigReadAnswer 404 '{"statusCode":404,"data":{"authorized":true,"valid":true,"errors":[],"successful":true},"message":"com.atlassian.confluence.api.service.exceptions.api.NotFoundException: No content found with id : 4930174978"}'
rigRun --intern-op-atlassian-confluence-page-delete --member routine-delete --page-id "$rigPage"
rigAssert "a page absent on the read-back too is rc 8" "$rigRc" "8"
rigAssertHas "and the answer names the absence reading" "$rigErr" "does not read back either"
rigAssertLacks "and claims no delete right for it" "$rigErr" "delete right"
rigAssertLacks "and claims no space for it" "$rigErr" "$rigSpace"

## A read-back that fails for another reason decides nothing, and the answer says so.
rigReadAnswer 500 '{"message":"throttled"}'
rigRun --intern-op-atlassian-confluence-page-delete --member routine-delete --page-id "$rigPage"
rigAssert "a read-back that fails is UNKNOWN, rc 8" "$rigRc" "8"
rigAssertHas "and whether the page is there is called UNKNOWN" "$rigErr" "UNKNOWN"
rigAssertLacks "and nothing is claimed about a right" "$rigErr" "delete right"

## Refused before anything is sent: the instrument's own control that a refusal leaves no call.
rigRun --intern-op-atlassian-confluence-page-delete --member routine-delete
rigAssert "a call with no --page-id is refused" "$rigRc" "1"
rigAssert "and nothing is sent" "$( cat "$rigCalls" )" ""
rigRun --intern-op-atlassian-confluence-page-delete --member routine-delete --page-id "49x"
rigAssert "a page id that is not a number is refused" "$rigRc" "1"
rigAssert "and nothing is sent for it either" "$( cat "$rigCalls" )" ""

if [ "$rigFail" = 0 ] ; then printf 'ATLASSIAN_PAGE_DELETE_REFUSAL: OK (%s assertions, offline)\n' "$rigPass" ; exit 0 ; fi
printf '⛔ ATLASSIAN PAGE DELETE REFUSAL CHECK FAILED: %s of %s assertion(s)\n' "$rigFail" "$(( rigPass + rigFail ))" ; exit 1
