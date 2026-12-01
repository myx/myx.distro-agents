#!/usr/bin/env bash
## Behavioural check on the key: value forms of setup.feature-local-ai (mdci-packages-myx): `mdci-local-ai check --parse`, `install --dry-run --parse`,
## `uninstall --dry-run`, `ask` and `transcribe`, and the check fragment host/install/feature-local-ai.2.check.txt with MDCI_CHECK_PARSE=1, which the console's
## optional features read (--manager-feature-list). The command is the real one, a copy of it with its one fixed data folder pointed into the rig (the constant stays
## a constant in the package; only the copy is changed), a manifest of three small models beside it, and stand-ins for curl, llama-server and whisper-server on a PATH of
## the rig. Nothing is installed, downloaded or served, no request leaves the rig, and no file of the package is written. Held:
##   1. check --parse: the first line is the feature (broken while a model is of the wrong size, installed when it is whole, not installed where nothing is there);
##      each model of the manifest has its part, state, bytes on disk, bytes expected, memory and whether it runs; a broken one says why; the exit is the human check's
##   2. the human check is as it was: the same report, no key: value line in it
##   3. install --dry-run --parse says the packages, the models, the download, the free space and the memory, and whether it is blocked and why; uninstall --dry-run says
##      what would be removed and how much is freed; neither changes a file
##   4. ask puts the prompt on the standard input of curl and never on its command line, escapes it, and refuses a model that is not an installed chat model;
##      transcribe sends a file, or the one second of silence it makes and removes
##   5. the check fragment: with MDCI_CHECK_PARSE=1 the key: value lines on standard output and the status of the check; without it the human report on standard error and 0
##   6. the check fragment of setup.feature-lancedb prints `lancedb:` first, in a home that is not there
##   7. the rc scripts keep their pid file where the service user can write it, and pass that same path to daemon -P
##   8. serve chat uses the router preset only where the router can spawn its children (not FreeBSD without procfs), else the profile default model by -m; LAI_CHAT_ARGS comes last
##   9. the manifest as shipped: the default chat model of each profile, and the shared-cpu default fits a 4 GiB host
##  10. install exits non-zero, after its refresh, and names the part whose service did not start; a part with no model yet stays a warning
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigFeature="$MDLT_ORIGIN/myx/mdci-packages-myx/setup.feature-local-ai"
rigLancedb="$MDLT_ORIGIN/myx/mdci-packages-myx/setup.feature-lancedb"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
for rigFile in "$rigFeature/data/local-ai/mdci-local-ai" "$rigFeature/host/install/feature-local-ai.2.check.txt" "$rigLancedb/host/install/feature-lancedb.check.txt" ; do
	[ -f "$rigFile" ] || rigRefuse "not in the origin this workspace resolves: $rigFile"
done
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsLocalAiCheckParse )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+rwX -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigPasses=0 rigFails=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}

## THE RIG: the command with its data folder in the rig, in a folder of its own with a manifest and an rc.d (so it reads its source there), as the staged copy stands.
rigData="$rigTmp/data" rigFiles="$rigTmp/files" rigStubs="$rigTmp/stubs" rigProc="$rigTmp/proc-file"
rigTool="$rigFiles/local-ai/mdci-local-ai"
mkdir -p "$rigFiles/local-ai/rc.d" "$rigStubs" "$rigData/models" "$rigData/stt" "$rigData/state" "$rigData/run" "$rigTmp/rc.d"
cp "$rigFeature/data/local-ai/rc.d/"* "$rigFiles/local-ai/rc.d/" || rigRefuse "the rc scripts of the feature are not copied"
## the copy differs from the command in four constants: the data folder, the installed command, the rc folder and the procfs file the router needs
LC_ALL=C sed -e "s|^LAI_DATA=.*|LAI_DATA=$rigData|" -e "s|^LAI_BIN=.*|LAI_BIN=$rigTmp/sbin/mdci-local-ai|" -e "s|^LAI_RCDIR=.*|LAI_RCDIR=$rigTmp/rc.d|" -e "s|/proc/curproc/file|$rigProc|" "$rigFeature/data/local-ai/mdci-local-ai" > "$rigTool"
chmod +x "$rigTool"
[ "$( LC_ALL=C grep -c -x "LAI_DATA=$rigData" "$rigTool" )" = 1 ] || rigRefuse "the command has no line LAI_DATA= to point into the rig"
[ "$( LC_ALL=C grep -c -x "LAI_RCDIR=$rigTmp/rc.d" "$rigTool" )" = 1 ] || rigRefuse "the command has no line LAI_RCDIR= to point into the rig"
rigTab="$( printf '\t' )"
{
	printf '# id\tpart\tfamily\tparams\tquant\tprofiles\tfile\tsize_bytes\tsha256\turl\n'
	printf 'chat-a\tchat\tqwen3\t4B\tq4\tshared-cpu*\tchat-a.gguf\t100\t%s\thttps://rig.invalid/chat-a\n' "$( printf 'a%.0s' $(seq 1 64) )"
	printf 'chat-b\tchat\tqwen3\t8B\tq4\tbig-cpu*\tchat-b.gguf\t200\t%s\thttps://rig.invalid/chat-b\n' "$( printf 'b%.0s' $(seq 1 64) )"
	printf 'stt-a\tstt\twhisper\tsmall\tq5\tall*\tstt-a.bin\t50\t%s\thttps://rig.invalid/stt-a\n' "$( printf 'c%.0s' $(seq 1 64) )"
	printf 'huge\tchat\tqwen3\t99B\tq4\tgpu\thuge.gguf\t4000000000000000000\t%s\thttps://rig.invalid/huge\n' "$( printf 'd%.0s' $(seq 1 64) )"
} > "$rigFiles/local-ai/models.tsv"
## stand-ins: curl logs its arguments and its standard input, and answers by the address; the servers are present or not by being on the PATH
cat > "$rigStubs/curl" <<- 'EOF'
	#!/bin/sh
	printf '%s\n' "$*" >> "$RIG_LOG/curl.args"
	case "$*" in
		*--data-binary*) cat > "$RIG_LOG/curl.body" ;;
	esac
	case "$*" in
		*/v1/chat/completions*) printf '{"choices":[{"message":{"content":"pong"}}]}' ;;
		*/inference*) printf '{"text":" hello"}' ;;
	esac
	exit 0
EOF
## llama-server lists the flags the command asks for and logs the arguments it is started with; the host stand-ins answer for a FreeBSD host only where RIG_OS says so
cat > "$rigStubs/llama-server" <<- 'EOF'
	#!/bin/sh
	case "$*" in
		*--help*) printf '%s\n' '--cache-reuse N' '--slot-save-path PATH' '--models-preset PATH' ;;
		*) printf '%s\n' "$*" > "$RIG_LOG/llama.args" ;;
	esac
	exit 0
EOF
cat > "$rigStubs/uname" <<- 'EOF'
	#!/bin/sh
	[ -z "${RIG_OS:-}" ] || { echo "$RIG_OS" ; exit 0 ; }
	exec /usr/bin/uname "$@"
EOF
cat > "$rigStubs/id" <<- 'EOF'
	#!/bin/sh
	[ -z "${RIG_UID:-}" ] || [ "$1" != -u ] || { echo "$RIG_UID" ; exit 0 ; }
	exec /usr/bin/id "$@"
EOF
cat > "$rigStubs/sysctl" <<- 'EOF'
	#!/bin/sh
	[ "${RIG_OS:-}" != FreeBSD ] || [ "$2" != hw.physmem ] || { echo 4294967296 ; exit 0 ; }
	for sysctlReal in /usr/sbin/sysctl /sbin/sysctl ; do [ ! -x "$sysctlReal" ] || exec "$sysctlReal" "$@" ; done
	exit 1
EOF
## a start that fails leaves the model list stale, which removing it stands for: install must write it again after the failure
cat > "$rigStubs/service" <<- 'EOF'
	#!/bin/sh
	printf '%s\n' "$*" >> "$RIG_LOG/service.calls"
	[ "${RIG_SERVICE_FAIL:-}" != 1 ] || { rm -f "$RIG_DATA/models.json" ; exit 1 ; }
	exit 0
EOF
cat > "$rigStubs/chown" <<- 'EOF'
	#!/bin/sh
	printf '%s\n' "$*" >> "$RIG_LOG/chown.args"
EOF
printf '#!/bin/sh\nexit 0\n' > "$rigStubs/pw"
printf '#!/bin/sh\nexit 0\n' > "$rigStubs/sysrc"
chmod +x "$rigStubs"/*
rigLog="$rigTmp/log" ; mkdir -p "$rigLog"
rigRun(){ ## input file, command and arguments... -- the command with the rig PATH; rc in rigRc, standard output in out, standard error in err
	local runInput="$1" ; shift
	rigRc=0
	env -i HOME="$rigTmp" PATH="$rigPath" RIG_LOG="$rigLog" RIG_DATA="$rigData" MDCI_FILES_PATH="$rigFiles" "$@" > "$rigTmp/out" 2> "$rigTmp/err" < "$runInput" || rigRc=$?
}
rigPath="$rigStubs:/usr/bin:/bin:/usr/sbin:/sbin"
rigNoEngines="/usr/bin:/bin:/usr/sbin:/sbin"
rigKv(){ ## key -- the value of that key in the last standard output
	LC_ALL=C awk -v wanted="$1" '{ at = index( $0, ": " ) ; if ( at > 0 && substr( $0, 1, at - 1 ) == wanted ) { print substr( $0, at + 2 ) ; exit ; } ; }' "$rigTmp/out"
}
rigTree(){ ## -- every file under the data folder with its size, sorted: what a read must leave as it is
	( cd "$rigData" && find . -type f -exec wc -c {} + | LC_ALL=C sort | LC_ALL=C tr -s ' ' )
}
printf '%0100d' 0 > "$rigData/models/chat-a.gguf" ; printf 'a' > "$rigData/state/chat-a.ok"
head -c 150 /dev/zero > "$rigData/models/chat-b.gguf" ; printf 'b' > "$rigData/state/chat-b.ok"

echo "-- 1. check --parse --"
rigTreeBefore="$( rigTree )"
rigRun /dev/null "$rigTool" check --parse
rigAssert "a model of the wrong size: the feature is broken, and the exit says so" "$rigRc $( sed -n 1p "$rigTmp/out" )" "1 local-ai: broken"
rigAssert "chat-a is whole: installed, its bytes on disk and expected, the memory a chat model takes (its file and a sixth), and running, the chat server being up" "$( rigKv part.chat-a.state ) $( rigKv part.chat-a.disk_bytes ) $( rigKv part.chat-a.expected_bytes ) $( rigKv part.chat-a.memory_bytes ) $( rigKv part.chat-a.running ) $( rigKv part.chat-a.part )" "installed 100 100 116 yes chat"
rigAssert "chat-b is not: broken, with its reason, the file it has and the file it should have, and it does not run" "$( rigKv part.chat-b.state ) | $( rigKv part.chat-b.why ) | $( rigKv part.chat-b.disk_bytes ) $( rigKv part.chat-b.expected_bytes ) $( rigKv part.chat-b.running )" "broken | the file size differs from the manifest | 150 200 no"
rigAssert "stt-a is not there: not installed, nothing on disk, the memory it would take (its file), not running" "$( rigKv part.stt-a.state ) $( rigKv part.stt-a.disk_bytes ) $( rigKv part.stt-a.memory_bytes ) $( rigKv part.stt-a.running )" "not installed 0 50 no"
rigAssert "every model of the manifest has its six keys, and the engines say what they are" "$( LC_ALL=C grep -c '^part\.[a-z0-9-]*\.\(part\|state\|disk_bytes\|expected_bytes\|memory_bytes\|running\): ' "$rigTmp/out" ) $( rigKv engine.chat.state ) $( rigKv engine.stt.state ) $( rigKv engine.stt.path )" "24 running absent none"
rigAssert "the host and the data folder: the folder is the rig's, set up, with the profile and the bytes free" "$( rigKv host.data | LC_ALL=C sed "s|^$rigData\$|rig|" ) $( rigKv setup ) $( rigKv host.profile ) $( rigKv host.free_bytes | LC_ALL=C awk '{ print ( $1 > 0 ) ? "free" : "none" ; }' )" "rig yes shared-cpu free"
rigAssert "every line is key: value, and nothing but them is on standard output" "$( LC_ALL=C grep -c -v '^[A-Za-z0-9._-]*: ' "$rigTmp/out" || : )" "0"
rigAssert "a check changes nothing" "$( rigTree | LC_ALL=C cksum )" "$( printf '%s\n' "$rigTreeBefore" | LC_ALL=C cksum )"
rm -f "$rigData/models/chat-b.gguf" "$rigData/state/chat-b.ok" "$rigData/state/chat-a.ok"
rigRun /dev/null "$rigTool" check --parse
rigAssert "a file with no verified marker is broken, and says so; the marker is what makes it installed" "$rigRc $( sed -n 1p "$rigTmp/out" ) | $( rigKv part.chat-a.state ): $( rigKv part.chat-a.why ) | $( rigKv part.chat-b.state )" "1 local-ai: broken | broken: the file has no verified marker | not installed"
printf 'a' > "$rigData/state/chat-a.ok"
rigRun /dev/null "$rigTool" check --parse
rigAssert "whole, and its server up: the feature is installed and the exit is 0" "$rigRc $( sed -n 1p "$rigTmp/out" )" "0 local-ai: installed"
rigPath="$rigNoEngines"
rigRun /dev/null "$rigTool" check --parse
rigAssert "a model whole and no server on the host: installed, not running, and no exit for it (the human check does not fail it either)" "$rigRc $( sed -n 1p "$rigTmp/out" ) $( rigKv part.chat-a.running ) $( rigKv engine.chat.state )" "0 local-ai: installed no absent"
rm -f "$rigData/models/chat-a.gguf" "$rigData/state/chat-a.ok"
rigRun /dev/null "$rigTool" check --parse
rigAssert "nothing installed and no engine: not installed, and the exit is 0" "$rigRc $( sed -n 1p "$rigTmp/out" )" "0 local-ai: not installed"
rigPath="$rigStubs:/usr/bin:/bin:/usr/sbin:/sbin"
rigRun /dev/null env LAI_NOTHING=1 "$rigTool" check --parse --no-such
rigAssert "an option it does not know is refused in one line" "$rigRc $( LC_ALL=C grep -c -F -- '⛔ ERROR: local-ai: check: unknown option --no-such' "$rigTmp/err" ) $( wc -c < "$rigTmp/out" | LC_ALL=C tr -d ' ' )" "1 1 0"
printf '%0100d' 0 > "$rigData/models/chat-a.gguf" ; printf 'a' > "$rigData/state/chat-a.ok"

echo "-- 2. the human check is as it was --"
rigRun /dev/null "$rigTool" check
rigAssert "the report: the host, the part, the model with its size and the verdict, the endpoint; not one key: value line" "$rigRc $( LC_ALL=C grep -c -x -e '== host' -e '== chat' -e '  model:    chat-a  0 MB  size-ok' "$rigTmp/out" ) $( LC_ALL=C grep -c '^[a-z.-]*: ' "$rigTmp/out" || : )" "0 3 0"

echo "-- 3. the plans --"
rigTreeBefore="$( rigTree )"
rigRun /dev/null "$rigTool" install --dry-run --parse chat-engine chat-b
rigAssert "install: the engine that is there, the model that is not, the download, the memory the model wants (its file and a sixth), the space and the memory of the host, not blocked" "$rigRc | $( rigKv plan.present ) | $( rigKv plan.model ) | $( rigKv plan.download_bytes ) $( rigKv plan.ram_need_bytes ) $( rigKv plan.blocked )" "0 | engine chat | chat-b 200 | 200 233 no"
rigAssert "and the free space and the memory are numbers" "$( rigKv plan.free_bytes | LC_ALL=C awk '{ print ( $1 > 0 ) ? "n" : "x" ; }' )$( rigKv plan.ram_bytes | LC_ALL=C awk '{ print ( $1 > 0 ) ? "n" : "x" ; }' )" "nn"
rigRun /dev/null "$rigTool" install --parse chat-a chat-b
rigAssert "a model that is installed is said to be there and not fetched again: --parse is a plan and implies --dry-run" "$( rigKv plan.present ) | $( rigKv plan.model ) | $( rigKv plan.download_bytes )" "model chat-a | chat-b 200 | 200"
rigRun /dev/null "$rigTool" install --dry-run --parse huge
rigAssert "more than the host has free: blocked, with the reason, and the exit is still 0 (the plan is the answer)" "$rigRc $( rigKv plan.blocked ) | $( rigKv plan.why )" "0 yes | not enough free space in $rigData"
rigRun /dev/null "$rigTool" install --dry-run --parse nothing
rigAssert "a model that is none: blocked, and said" "$( rigKv plan.blocked ) | $( rigKv plan.why )" "yes | unknown model nothing"
rigRun /dev/null "$rigTool" uninstall --dry-run chat-a
rigAssert "uninstall: the file that would go with its bytes, what is freed, nothing blocked" "$rigRc | $( rigKv plan.remove ) | $( rigKv plan.reclaim_bytes ) $( rigKv plan.blocked )" "0 | chat-a 100 | 100 no"
rigRun /dev/null "$rigTool" uninstall --parse chat-b
rigAssert "a model that is not there frees nothing, and removes nothing" "$( rigKv plan.reclaim_bytes ) $( LC_ALL=C grep -c '^plan.remove' "$rigTmp/out" || : )" "0 0"
rigRun /dev/null "$rigTool" uninstall --dry-run nothing
rigAssert "a name that is none is refused" "$rigRc $( LC_ALL=C grep -c -F -- 'unknown part or model nothing' "$rigTmp/err" )" "1 1"
rigAssert "no plan changes a file" "$( rigTree | LC_ALL=C cksum )" "$( printf '%s\n' "$rigTreeBefore" | LC_ALL=C cksum )"

echo "-- 4. ask, transcribe --"
: > "$rigLog/curl.args"
printf 'say "hello"\nsecond \\ line\twith a tab\n' > "$rigTmp/prompt"
rigRun "$rigTmp/prompt" "$rigTool" ask chat-a 64
rigAssert "ask: the answer of the server as it is, on standard output" "$rigRc $( cat "$rigTmp/out" )" '0 {"choices":[{"message":{"content":"pong"}}]}'
rigAssert "the body went on standard input of curl, escaped: the model, the token limit, the quote, the newline, the backslash and the tab" "$( cat "$rigLog/curl.body" )" '{"model":"chat-a","max_tokens":64,"messages":[{"role":"user","content":"say \"hello\"\nsecond \\ line\twith a tab"}]}'
rigAssert "and nothing of the prompt is on any command line, where every user of the host reads it" "$( LC_ALL=C grep -c -e hello -e second "$rigLog/curl.args" || : )" "0"
rigRun "$rigTmp/prompt" "$rigTool" ask stt-a
rigAssert "a model that is not an installed chat model is refused" "$rigRc $( LC_ALL=C grep -c -F -- '⛔ ERROR: local-ai: ask: stt-a is not an installed chat model' "$rigTmp/err" ) $( wc -c < "$rigTmp/out" | LC_ALL=C tr -d ' ' )" "1 1 0"
rigRun /dev/null "$rigTool" ask chat-a
rigAssert "an empty prompt is refused" "$rigRc $( LC_ALL=C grep -c -F -- '⛔ ERROR: local-ai: ask: the prompt is empty' "$rigTmp/err" )" "1 1"
rigRun /dev/null "$rigTool" transcribe
rigAssert "transcribe with no speech server: refused, said, and no silence left in the run folder" "$rigRc $( LC_ALL=C grep -c -F -- 'transcribe: the speech endpoint' "$rigTmp/err" ) $( ls "$rigData/run" | LC_ALL=C grep -c . || : )" "1 1 0"
printf '#!/bin/sh\nexit 0\n' > "$rigStubs/whisper-server" ; chmod +x "$rigStubs/whisper-server"
: > "$rigLog/curl.args"
rigRun /dev/null "$rigTool" transcribe
rigAssert "transcribe with the speech server up: one second of silence is sent and removed, and the answer is the server's" "$rigRc $( cat "$rigTmp/out" ) $( LC_ALL=C grep -c -F -- 'file=@' "$rigLog/curl.args" || : ) $( ls "$rigData/run" | LC_ALL=C grep -c . || : )" '0 {"text":" hello"} 1 0'
printf 'RIFFrig' > "$rigTmp/speech.wav"
: > "$rigLog/curl.args"
rigRun /dev/null "$rigTool" transcribe "$rigTmp/speech.wav"
rigAssert "a file is sent as it is, and kept" "$rigRc $( LC_ALL=C grep -c -F -- "file=@$rigTmp/speech.wav" "$rigLog/curl.args" || : ) $( [ -f "$rigTmp/speech.wav" ] && echo kept )" "0 1 kept"
rigRun /dev/null "$rigTool" transcribe "$rigTmp/no-such.wav"
rigAssert "a file that is none is refused" "$rigRc $( LC_ALL=C grep -c -F -- 'transcribe: not a file' "$rigTmp/err" )" "1 1"

echo "-- 5. the check fragment --"
rigFragment="$rigFeature/host/install/feature-local-ai.2.check.txt"
rigRun /dev/null env MDCI_CHECK_PARSE=1 sh "$rigFragment"
rigAssert "MDCI_CHECK_PARSE=1: the key: value lines on standard output, the first the feature, and the status of the check" "$rigRc $( sed -n 1p "$rigTmp/out" ) $( rigKv part.chat-a.state ) $( LC_ALL=C grep -c -v '^[A-Za-z0-9._-]*: ' "$rigTmp/out" || : )" "0 local-ai: installed installed 0"
rigRun /dev/null sh "$rigFragment"
rigAssert "without it, as it was: nothing on standard output, the report on standard error, and 0" "$rigRc $( wc -c < "$rigTmp/out" | LC_ALL=C tr -d ' ' ) $( LC_ALL=C grep -c -x -e 'local-ai:check: report' -e '== host' "$rigTmp/err" )" "0 0 2"
rigRun /dev/null env MDCI_CHECK_PARSE=1 MDCI_FILES_PATH="$rigTmp/nowhere" sh "$rigFragment"
rigAssert "the command not deployed: the first line still says what the feature is, and the status is 1" "$rigRc $( sed -n 1p "$rigTmp/out" )" "1 local-ai: not installed"
rigAssert "the comments of the fragment hold no apostrophe (the generated installer passes through bash 3.2)" "$( LC_ALL=C grep '^[[:space:]]*#' "$rigFragment" | LC_ALL=C grep -c "'" || : )" "0"

echo "-- 6. the check fragment of LanceDB --"
rigRun /dev/null env LANCEDB_HOME="$rigTmp/lancedb-home" sh "$rigLancedb/host/install/feature-lancedb.check.txt"
rigAssert "no home: the first line says what the feature is (not installed, or not supported where the machine is not covered), key: value all through, nothing created" "$( sed -n 1p "$rigTmp/out" | LC_ALL=C sed -e 's/^lancedb: not installed$/lancedb: ok/' -e 's/^lancedb: not supported here$/lancedb: ok/' ) $( LC_ALL=C grep -c -v '^[A-Za-z0-9._-]*: ' "$rigTmp/out" || : ) $( [ -e "$rigTmp/lancedb-home" ] && echo made )" "lancedb: ok 0 "

echo "-- 7. the rc scripts --"
cat > "$rigTmp/rc.subr" <<- 'EOF'
	load_rc_config() { : ; }
	run_rc_command() { printf 'pidfile=%s\nargs=%s\n' "$pidfile" "$command_args" ; }
EOF
for rigName in mdci_ai_chat mdci_ai_stt ; do
	LC_ALL=C sed -e "s|^\. /etc/rc.subr\$|. $rigTmp/rc.subr|" "$rigFeature/data/local-ai/rc.d/$rigName" > "$rigTmp/$rigName.rc"
	[ "$( LC_ALL=C grep -c -x ". $rigTmp/rc.subr" "$rigTmp/$rigName.rc" )" = 1 ] || rigRefuse "$rigName does not load /etc/rc.subr on a line of its own"
	rigRun /dev/null sh "$rigTmp/$rigName.rc" start
	rigAssert "$rigName: the pid file is in the run folder of the service user, not in /var/run, and daemon -P is given that same path" "$rigRc $( sed -n 's/^pidfile=//p' "$rigTmp/out" ) $( LC_ALL=C grep -c -F -e "args=-P /var/db/mdci-local-ai/run/$rigName.pid " "$rigTmp/out" )" "0 /var/db/mdci-local-ai/run/$rigName.pid 1"
done

echo "-- 8. serve: the router only where it can spawn --"
rigServe(){ ## host -- serve chat as that host: rc, how often the router preset is among the arguments llama-server was started with, and how often the default model is by -m
	: > "$rigLog/llama.args"
	rigRun /dev/null env RIG_OS="$1" "$rigTool" serve chat
	printf '%s\n' "$rigRc $( LC_ALL=C grep -c -F -e '--models-preset' "$rigLog/llama.args" || : ) $( LC_ALL=C grep -c -F -e " -m $rigData/models/chat-a.gguf " "$rigLog/llama.args" || : )"
}
rm -f "$rigProc"
rigAssert "FreeBSD with no procfs: one model by -m, the default of the profile, and no router preset" "$( rigServe FreeBSD )" "0 0 1"
: > "$rigProc"
rigAssert "FreeBSD with procfs: the router preset" "$( rigServe FreeBSD )" "0 1 0"
rm -f "$rigProc"
rigAssert "another host, which has no such procfs file: the router preset" "$( rigServe Darwin )" "0 1 0"
: > "$rigLog/llama.args"
rigRun /dev/null env RIG_OS=FreeBSD "$rigTool" serve chat
rigAssert "the context of the profile is passed once" "$( LC_ALL=C awk '{ for ( i = 1 ; i <= NF ; i++ ) if ( $i == "-c" ) { n++ ; last = $( i + 1 ) ; } ; print n, last ; }' "$rigLog/llama.args" )" "1 8192"
printf 'LAI_CHAT_ARGS="-c 2048"\n' > "$rigData/local-ai.conf"
: > "$rigLog/llama.args"
rigRun /dev/null env RIG_OS=FreeBSD "$rigTool" serve chat
rigAssert "LAI_CHAT_ARGS comes after the profile, so its last -c is the one the server is given" "$( LC_ALL=C awk '{ for ( i = 1 ; i <= NF ; i++ ) if ( $i == "-c" ) { n++ ; last = $( i + 1 ) ; } ; print n, last, $NF ; }' "$rigLog/llama.args" )" "2 2048 2048"
rm -f "$rigData/local-ai.conf"

echo "-- 9. the manifest as shipped --"
mkdir -p "$rigTmp/real/rc.d"
cp "$rigTool" "$rigTmp/real/mdci-local-ai" && cp "$rigFeature/data/local-ai/models.tsv" "$rigTmp/real/models.tsv" || rigRefuse "the shipped manifest is not copied"
rigDefaults=
for rigProfile in shared-cpu big-cpu gpu ; do
	printf 'LAI_PROFILE="%s"\n' "$rigProfile" > "$rigData/local-ai.conf"
	rigRun /dev/null "$rigTmp/real/mdci-local-ai" install --parse chat
	rigDefaults="$rigDefaults $rigProfile=$( rigKv plan.model | LC_ALL=C awk '{ print $1 ; }' )"
	[ "$rigProfile" != shared-cpu ] || rigSharedNeed="$( rigKv plan.ram_need_bytes )"
done
rm -f "$rigData/local-ai.conf"
rigAssert "the default chat model of each profile" "$rigDefaults" " shared-cpu=qwen3.5-4b-q4_k_m big-cpu=qwen3.5-9b-q8_0 gpu=qwen3.8-27b-q8_0"
rigAssert "the shared-cpu default needs memory to run, by the install check, with 512 MiB of a 4 GiB host left for the system" "$( LC_ALL=C awk -v need="$rigSharedNeed" 'BEGIN { print ( need > 0 && need <= 4294967296 - 536870912 ) ? "fits" : "too big" ; }' )" "fits"
rigAssert "one default for each profile of the manifest, and one for the speech model" "$( LC_ALL=C awk -F'\t' '$0 !~ /^#/ { n = split( $6, a, "," ) ; for ( i = 1 ; i <= n ; i++ ) if ( a[i] ~ /\*$/ ) c[a[i]]++ ; } END { print c["shared-cpu*"], c["big-cpu*"], c["gpu*"], c["all*"] ; }' "$rigTmp/real/models.tsv" )" "1 1 1 1"
rigRun /dev/null "$rigTmp/real/mdci-local-ai" list --available
rigAssert "the q8_0 row of shared-cpu stays, and is no default" "$( LC_ALL=C awk '$1 == "qwen3.5-4b-q8_0" { print $NF ; }' "$rigTmp/out" )" "shared-cpu"

echo "-- 10. install: a service that should start and does not --"
rm -f "$rigData/models.json" "$rigLog/service.calls" "$rigLog/chown.args"
rigRun /dev/null env RIG_OS=FreeBSD RIG_UID=0 RIG_SERVICE_FAIL=1 "$rigTool" install chat-engine stt-engine
rigAssert "chat starts and fails, stt has no model: the exit is 1, the error names chat, stt is a warning, the model list is written again after the failure" "$rigRc $( LC_ALL=C grep -c -F -- '⛔ ERROR: local-ai: install: service did not start: chat' "$rigTmp/err" ) $( LC_ALL=C grep -c -F -- '🙋 WARNING: local-ai: install:stt: no model installed yet, service not started' "$rigTmp/err" ) $( [ -f "$rigData/models.json" ] && echo refreshed )" "1 1 1 refreshed"
rigAssert "setup gives the run folder to the service user, where the pid file is written" "$( LC_ALL=C grep -c -x -F "mdci-ai:mdci-ai $rigData/cache $rigData/run" "$rigLog/chown.args" | LC_ALL=C awk '{ print ( $1 > 0 ) ? "given" : "not given" ; }' )" "given"
rigRun /dev/null env RIG_OS=FreeBSD RIG_UID=0 RIG_SERVICE_FAIL=1 "$rigTool" install stt-engine
rigAssert "a part with no model yet is a warning only: the exit is 0" "$rigRc $( LC_ALL=C grep -c -F -- '⛔ ERROR' "$rigTmp/err" || : )" "0 0"
: > "$rigLog/service.calls"
rigRun /dev/null env RIG_OS=FreeBSD RIG_UID=0 "$rigTool" install chat-engine stt-engine
rigAssert "every service starts: the exit is 0, no error, chat is restarted once and stt not at all" "$rigRc $( LC_ALL=C grep -c -F -- '⛔ ERROR' "$rigTmp/err" || : ) $( LC_ALL=C grep -c -x 'mdci_ai_chat restart' "$rigLog/service.calls" ) $( LC_ALL=C grep -c -e stt "$rigLog/service.calls" || : )" "0 0 1 0"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ LOCAL AI CHECK PARSE FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'LOCAL_AI_CHECK_PARSE: OK (%d assertions, offline, rig tree only)\n' "$rigPasses"
