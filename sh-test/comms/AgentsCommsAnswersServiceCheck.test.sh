#!/usr/bin/env bash
## AgentsCommsAnswersServiceCheck -- an answer goes out by the service its communication-channel-id names, through that
## service's own driver, from the one SendMessage call, so no model picks a tool by service. Held, offline:
##   0. THE RECORDER: a call reaches the record and an absent call does not, so a silence a scenario shows is the
##      answer's own and never the instrument being blind.
##   1. THE ARM, one scenario a service: each answers value is handed on by its service word -- slack and printback to
##      the send the harness already makes, the thread's own address and the channel-id as it stands -- and email and
##      telegram to the comms dispatch, with the body riding the pipe. Each makes exactly one call, so the answer lands
##      in that service alone.
##   2. THE DISPATCH: the comms dispatch reaches the driver of the channel's service with the thread's own parts: email
##      gets the mail's message id as the reply target, telegram gets its chat, and no other driver is reached.
##   3. THE REFUSAL: a service with no driver is refused naming that service, and no driver is reached.
## The rig is a seam rather than a copy: the two functions the arm would load are stand-ins defined before it runs, so
## each is observed at the call the arm makes. Nothing reaches a network, and the rig tree is this run's own.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRunLib="$rigPackage/sh-lib/harness/AgentsHarnessRun.include"
rigChannelLib="$rigPackage/sh-lib/comms/AgentsTools.CommsAnswerSend.include"
[ -f "$rigRunLib" ] || { echo "⛔ ERROR: the harness run include is not in the package: $rigRunLib -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigChannelLib" ] || { echo "⛔ ERROR: the comms channel include is not in the package: $rigChannelLib -- refusing to report a result" >&2 ; exit 1 ; }
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsCommsAnswersServiceCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

## THE ARM, RUN AS THE HARNESS RUNS IT: the run include's own SendMessage arm, with the two handlers it reaches replaced
## by stand-ins that record the call they get. The record is three fields: the handler's name, its own first argument,
## and all its arguments. Prints the arm's result.
rigArm(){ ## answers value, message
	: > "$rigTmp/arm.record" ; : > "$rigTmp/arm.stdin"
	env -i PATH="/usr/bin:/bin" HOME="$rigTmp/home" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		RIG_RUN_LIB="$rigRunLib" RIG_RECORD="$rigTmp/arm.record" RIG_STDIN="$rigTmp/arm.stdin" \
		RIG_ANSWERS="$1" RIG_MESSAGE="$2" RIG_SCRATCH="$rigTmp/scratch" \
		bash -c '
			harnessHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
			harnessAgent=keeper-rig ; harnessScratch="$RIG_SCRATCH" ; harnessCurrentName="" ; harnessParentName=""
			harnessArgParsed="" ; harnessArgRaw="" ; harnessResult=""
			AgentsHarnessToolSendMessage(){ printf "send\t%s\t%s\n" "$1" "$*" >> "$RIG_RECORD" ; printf "%s" "$2" > "$RIG_STDIN" ; printf "the send took it\n" ; }
			## The dispatch stands in for the real one and, like a driver that reports nothing on success, prints nothing.
			AgentsToolsCommsChannelAnswerSend(){ printf "dispatch\t%s\t%s\n" "$1" "$*" >> "$RIG_RECORD" ; cat > "$RIG_STDIN" ; }
			. "$RIG_RUN_LIB"
			AgentsHarnessRunToolNow SendMessage "{\"answers\":\"$RIG_ANSWERS\",\"message\":\"$RIG_MESSAGE\"}"
			printf "%s\n" "$harnessResult"
		'
}
rigRecord(){ ## the handler's name in the record, or nothing
	LC_ALL=C awk -F'\t' 'NR == 1 { print $1 ; }' "$rigTmp/arm.record" 2> /dev/null
}
rigRecordFirst(){ ## the handler's own first argument, or nothing
	LC_ALL=C awk -F'\t' 'NR == 1 { print $2 ; }' "$rigTmp/arm.record" 2> /dev/null
}
rigRecordArgs(){ ## every argument the handler recorded, or nothing
	LC_ALL=C awk -F'\t' 'NR == 1 { print $3 ; }' "$rigTmp/arm.record" 2> /dev/null
}
rigRecordCount(){ ## how many handler calls the record holds
	LC_ALL=C awk 'END { print NR ; }' "$rigTmp/arm.record" 2> /dev/null
}

echo "-- 0. the recorder tells a call from no call --"
## The instrument's own control: the same read over a record holding one call and over one holding none must differ.
: > "$rigTmp/control.record"
rigControlEmpty="$( LC_ALL=C awk 'END { print NR ; }' "$rigTmp/control.record" )"
printf 'send\tC0RIG\tthe call\n' > "$rigTmp/control.record"
rigControlHeld="$( LC_ALL=C awk 'END { print NR ; }' "$rigTmp/control.record" )"
rigAssert "the recorder answers both ways, so a silence it shows is the answer's" "$rigControlEmpty/$rigControlHeld" '0/1'

echo "-- 1. the arm hands each answers value on by its service --"
rigArm 'slack:C0RIG01:1700000000.000100' 'the answer' > /dev/null 2>&1
rigAssert "slack reaches the send the harness already makes" "$( rigRecord )" send
rigAssert "with the thread's address, the service word taken off" "$( rigRecordFirst )" 'C0RIG01:1700000000.000100'
rigAssert "and the message as given" "$( cat "$rigTmp/arm.stdin" )" 'the answer'
rigAssert "and the answer lands in slack alone" "$( rigRecordCount )" 1
rigArm 'printback:sessionRig' 'the answer' > /dev/null 2>&1
rigAssert "printback reaches that same send" "$( rigRecord )" send
rigAssert "with the channel-id as it stands, its driver's own target" "$( rigRecordFirst )" 'printback:sessionRig'
rigAssert "and the answer lands in printback alone" "$( rigRecordCount )" 1
rigArm 'email:rig@rig.invalid:17' 'the answer' > /dev/null 2>&1
rigAssert "email reaches the comms dispatch" "$( rigRecord )" dispatch
rigAssert "named by the channel-id and the acting member" "$( rigRecordArgs )" 'email:rig@rig.invalid:17 keeper-rig'
rigAssert "and the body rides the pipe" "$( cat "$rigTmp/arm.stdin" )" 'the answer'
rigAssert "and the answer lands in email alone" "$( rigRecordCount )" 1
rigArm 'telegram:100200' 'the answer' > /dev/null 2>&1
rigAssert "telegram reaches that same dispatch" "$( rigRecord )" dispatch
rigAssert "named the same way" "$( rigRecordArgs )" 'telegram:100200 keeper-rig'
rigAssert "and the answer lands in telegram alone" "$( rigRecordCount )" 1

echo "-- 2. the dispatch reaches the driver of the channel's service --"
rigDriver(){ ## channel-id, member, body -- prints what the dispatch printed, leaving the driver's call in the record
	: > "$rigTmp/driver.record" ; : > "$rigTmp/driver.stdin"
	env -i PATH="/usr/bin:/bin" HOME="$rigTmp/home" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		RIG_CHANNEL_LIB="$rigChannelLib" RIG_RECORD="$rigTmp/driver.record" RIG_STDIN="$rigTmp/driver.stdin" \
		RIG_CHANNEL="$1" RIG_MEMBER="$2" RIG_BODY="$3" \
		bash -c '
			MDSC_CMD=rig
			AgentsToolsCommsEmailSend(){ printf "email\t%s\n" "$*" >> "$RIG_RECORD" ; cat > "$RIG_STDIN" ; }
			AgentsToolsCommsTelegramSend(){ printf "telegram\t%s\n" "$*" >> "$RIG_RECORD" ; cat > "$RIG_STDIN" ; }
			. "$RIG_CHANNEL_LIB"
			printf "%s" "$RIG_BODY" | AgentsToolsCommsChannelAnswerSend "$RIG_CHANNEL" "$RIG_MEMBER"
		'
}
rigDriverRecord(){ ## the driver the dispatch reached, or nothing
	LC_ALL=C awk -F'\t' 'NR == 1 { print $1 ; }' "$rigTmp/driver.record" 2> /dev/null
}
rigDriverArgs(){ ## every argument the driver was given, or nothing
	LC_ALL=C awk -F'\t' 'NR == 1 { print $2 ; }' "$rigTmp/driver.record" 2> /dev/null
}
rigDriverCount(){ ## how many driver calls the record holds
	LC_ALL=C awk 'END { print NR ; }' "$rigTmp/driver.record" 2> /dev/null
}
rigDriver 'email:rig@rig.invalid:17' keeper-rig 'the answer' > /dev/null 2>&1
rigAssert "an email answer reaches the email driver" "$( rigDriverRecord )" email
case "$( rigDriverArgs )" in
	'keeper-rig rig@rig.invalid the answer 17') rigEmailArgs=as-wanted ;;
	*) rigEmailArgs="$( rigDriverArgs )" ;;
esac
rigAssert "to the address the thread names, with the mail's id as the reply target" "$rigEmailArgs" as-wanted
rigAssert "and the answer as the body" "$( cat "$rigTmp/driver.stdin" )" 'the answer'
rigAssert "and no other driver is reached" "$( rigDriverCount )" 1
rigDriver 'telegram:100200' keeper-rig 'the answer' > /dev/null 2>&1
rigAssert "a telegram answer reaches the telegram driver" "$( rigDriverRecord )" telegram
rigAssert "with the chat the thread names" "$( rigDriverArgs )" 'keeper-rig telegram:100200'
rigAssert "and the answer as its text" "$( cat "$rigTmp/driver.stdin" )" 'the answer'
rigAssert "and no other driver is reached" "$( rigDriverCount )" 1

echo "-- 3. a service with no driver is refused, and no driver is reached --"
rigRefused="$( rigDriver 'signal:42' keeper-rig 'the answer' 2>&1 )"
case "$rigRefused" in
	*signal*) rigRefusedName=named ;;
	*) rigRefusedName=unnamed ;;
esac
rigAssert "the refusal names the service that has none" "$rigRefusedName" named
rigAssert "and no driver was reached" "$( rigDriverRecord )" ''

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ COMMS ANSWERS SERVICE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'COMMS_ANSWERS_SERVICE: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
