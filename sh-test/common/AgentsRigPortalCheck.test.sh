#!/usr/bin/env bash
## AgentsRigPortalCheck -- the API of the rig portal and its two carriers, run, not read: the service on the loopback, with stand-ins for the model, the tool and the sign-in programs of a rig.
## The cases are in AgentsRigPortalCheck.py, beside this file. This part makes the stand-ins and the scratch tree, and ends the service with the check. Offline.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalService.py" ] || rigRefuse "the service is not at the origin this workspace resolves"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigPortalCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

## the model stand-in: the file the check writes, or a fault where there is none
printf 'cat "%s/model.json"\n' "$rigTmp" > "$rigTmp/model.sh"
## the tool stand-in: each call is one line in tool.log; `account-save`, `person-keyword` and `person-suspend` answer nothing, `account-key-drop` refuses, `account-keys` breaks, `knowledge-search` is ended by bash itself, `question-words` takes a second, `person-save` and `person-drop` wait for the answer of boss, `look-at` and `look-check` answer the file of the person unless look.refused is there, and the rest answer a frame
cat > "$rigTmp/tool.sh" <<RIG_TOOL
read -r toolInput
printf '%s %s\n' "\$1" "\$toolInput" >> "$rigTmp/tool.log"
case "\$1" in
	account-save|person-keyword|person-suspend) ;;
	person-save|person-drop) case "\$toolInput" in *broken-one*boss=yes*) echo "the address is taken" >&2 ; exit 1 ;; *boss=yes*) sleep 1 ;; *boss=no*) echo '{"command":"person-request","arguments":{"state":"refused","stamp":"7"}}' ;; *) echo '{"command":"person-request","arguments":{"state":"open","stamp":"7"}}' ;; esac ;;
	look-at|look-check) toolLooked="\${toolInput#*\"arguments\": {\"person\": \"}" ; [ ! -e "$rigTmp/look.refused" ] || { echo "no such person" >&2 ; exit 1 ; } ; printf '{"command":"look-person","arguments":%s}\n' "\$( cat "$rigTmp/person-\${toolLooked%%\"*}.json" )" ;;
	account-key-drop) echo "the last key stays" >&2 ; exit 1 ;;
	account-keys) echo "secret inner path" >&2 ; exit 7 ;;
	knowledge-search) set -u ; echo "\$notSet" ;;
	question-words) sleep 1 ; echo '{"command":"words-found","arguments":{"words":["lamp"]}}' ;;
	tasks-read) case "\$toolInput" in *'"before"'*) cat "$rigTmp/tasks-older.json" ;; *) cat "$rigTmp/tasks.json" ;; esac ;;
	parts-read) cat "$rigTmp/parts.json" ;;
	asks-read) echo '{"command":"asks","arguments":{"items":[],"more":false}}' ;;
	product-read) echo '{"command":"product-card","arguments":{"id":"product:p1","people":[{"account":"cal"}],"counts":{"dispatch":[],"sessions":2,"stuck":1}}}' ;;
	schedule-read) echo '{"command":"schedule-record","arguments":{"flags":[{"name":"overtime","by":"boss"}],"away":[{"member":"cal","by":"boss"},{"member":"nobody-shown","by":"boss"}]}}' ;;
	part-call) cat "$rigTmp/nodes.json" ;;
	task-output) toolPosition="\${toolInput#*\"position\": }" ; cat "$rigTmp/output-\${toolPosition%%[!0-9]*}.json" 2> /dev/null || { echo "no such task" >&2 ; exit 1 ; } ;;
	*) printf '{"command":"management-start","arguments":{"device":"s1"}}\n' ;;
esac
RIG_TOOL
## the runner stand-in: each call is one line in runner.log, and it refuses the age `9`
printf 'echo "$*" >> "%s/runner.log" ; [ "$2" != 9 ] || { echo "no such age" >&2 ; exit 10 ; }\n' "$rigTmp" > "$rigTmp/runner.sh"
## the sign-in stand-in: the person is the file named by the word sent, and removing the file revokes the person. A word with an `@` is an address it proved
cat > "$rigTmp/sign-in.sh" <<RIG_SIGN
read -r signInput
[ ! -e "$rigTmp/sign-in.broken" ] || exit 9
case "\$1" in
	challenge) printf '{"nonce":"%s"}\n' "\$2" ;;
	verify) signName="\${signInput#*\"word\": \"}" ; cat "$rigTmp/person-\${signName%%\"*}.json" 2> /dev/null || { signName="\${signName%%\"*}" ; case "\$signName" in *@*) echo "\$signName" ;; esac ; echo "no file for \$signName" >&2 ; exit 1 ; } ;;
	check) signName="\${signInput#*\"account\": \"}" ; cat "$rigTmp/person-\${signName%%\"*}.json" 2> /dev/null || exit 1 ;;
esac
RIG_SIGN
python3 "${0%/*}/AgentsRigPortalCheck.py" "$rigPackage/sh-lib/rig" "$rigTmp"
