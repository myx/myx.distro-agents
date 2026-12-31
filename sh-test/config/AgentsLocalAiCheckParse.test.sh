#!/usr/bin/env bash
## Check of setup.feature-local-ai: its key: value forms, check fragments, service setup and ollama models, in a rig. See MAGIC.md.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigFeature="$MDLT_ORIGIN/myx/mdci-packages-myx/setup.feature-local-ai"
rigLancedb="$MDLT_ORIGIN/myx/mdci-packages-myx/setup.feature-lancedb"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
for rigFile in "$rigFeature/data/local-ai/mdci-local-ai" "$rigFeature/host/install/feature-local-ai.2.check.txt" "$rigLancedb/host/install/feature-lancedb.check.txt" ; do
	[ -f "$rigFile" ] || rigRefuse "not in the origin this workspace resolves: $rigFile"
done
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsLocalAiCheckParse )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+rwX -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigPasses=0 rigFails=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}

## the rig: the command with its data folder in the rig, beside a manifest and an rc.d so that it reads its source there
rigData="$rigTmp/data" rigFiles="$rigTmp/files" rigStubs="$rigTmp/stubs" rigProc="$rigTmp/proc-file" rigFstab="$rigTmp/fstab"
rigTool="$rigFiles/local-ai/mdci-local-ai"
mkdir -p "$rigFiles/local-ai/rc.d" "$rigStubs" "$rigData/models" "$rigData/stt" "$rigData/state" "$rigData/run" "$rigData/cache" "$rigData/ollama" "$rigTmp/rc.d"
cp "$rigFeature/data/local-ai/rc.d/"* "$rigFiles/local-ai/rc.d/" || rigRefuse "the rc scripts of the feature are not copied"
## the copy differs from the command in five constants: the data folder, the installed command, the rc folder, the fstab and the procfs file the router needs
LC_ALL=C sed -e "s|^LAI_DATA=.*|LAI_DATA=$rigData|" -e "s|^LAI_BIN=.*|LAI_BIN=$rigTmp/sbin/mdci-local-ai|" -e "s|^LAI_RCDIR=.*|LAI_RCDIR=$rigTmp/rc.d|" -e "s|^LAI_FSTAB=.*|LAI_FSTAB=$rigFstab|" -e "s|/proc/curproc/file|$rigProc|" "$rigFeature/data/local-ai/mdci-local-ai" > "$rigTool"
chmod +x "$rigTool"
[ "$( LC_ALL=C grep -c -x "LAI_DATA=$rigData" "$rigTool" )" = 1 ] || rigRefuse "the command has no line LAI_DATA= to point into the rig"
[ "$( LC_ALL=C grep -c -x "LAI_RCDIR=$rigTmp/rc.d" "$rigTool" )" = 1 ] || rigRefuse "the command has no line LAI_RCDIR= to point into the rig"
[ "$( grep -c -F /etc/fstab "$rigTool" || : )" = 0 ] || rigRefuse "the copy of the command still names the real /etc/fstab, so a setup would write it"
{
	printf '# id\tpart\tfamily\tparams\tquant\tprofiles\tfile\tsize_bytes\tsha256\turl\n'
	printf 'chat-a\tchat\tqwen3\t4B\tq4\tshared-cpu*\tchat-a.gguf\t100\t%s\thttps://rig.invalid/chat-a\n' "$( printf 'a%.0s' $(seq 1 64) )"
	printf 'chat-b\tchat\tqwen3\t8B\tq4\tbig-cpu*\tchat-b.gguf\t200\t%s\thttps://rig.invalid/chat-b\n' "$( printf 'b%.0s' $(seq 1 64) )"
	printf 'stt-a\tstt\twhisper\tsmall\tq5\tall*\tstt-a.bin\t50\t%s\thttps://rig.invalid/stt-a\n' "$( printf 'c%.0s' $(seq 1 64) )"
	printf 'huge\tchat\tqwen3\t99B\tq4\tgpu\thuge.gguf\t4000000000000000000\t%s\thttps://rig.invalid/huge\n' "$( printf 'd%.0s' $(seq 1 64) )"
} > "$rigFiles/local-ai/models.tsv"
## stand-ins: curl logs its arguments and its standard input, and answers by the address; the servers are present or not by being on the PATH
cat > "$rigStubs/curl" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >> "$RIG_LOG/curl.args"
[ "${RIG_CURL_FAIL:-}" != 1 ] || exit 7
case "$*" in
	*--data-binary*) cat > "$RIG_LOG/curl.body" ;;
esac
case "$*" in
	*/v1/chat/completions*) printf '{"choices":[{"message":{"content":"pong"}}]}' ;;
	*/inference*) printf '{"text":" hello"}' ;;
esac
exit 0
EOF
## ollama logs every subcommand and keeps its models in a list; the host stand-ins answer as FreeBSD only where RIG_OS says so
cat > "$rigStubs/ollama" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >> "$RIG_LOG/ollama.calls"
printf 'ollama %s\n' "$*" >> "$RIG_LOG/order.calls"
case "${1:-}" in
	serve)
		printf '%s\n' "$PATH" > "$RIG_LOG/ollama.path"
		printf 'HOME=%s\nPWD=%s\nOLLAMA_HOST=%s\nOLLAMA_MODELS=%s\nOLLAMA_KEEP_ALIVE=%s\nOLLAMA_NUM_PARALLEL=%s\nOLLAMA_MAX_LOADED_MODELS=%s\n' "$HOME" "$( pwd -P )" "${OLLAMA_HOST:-}" "${OLLAMA_MODELS:-}" "${OLLAMA_KEEP_ALIVE:-}" "${OLLAMA_NUM_PARALLEL:-}" "${OLLAMA_MAX_LOADED_MODELS:-}" > "$RIG_LOG/ollama.env"
		printf '%s\n' "$*" > "$RIG_LOG/ollama.args"
		;;
	list)
		printf 'NAME ID SIZE MODIFIED\n'
		[ ! -f "$RIG_LOG/ollama.models" ] || while read -r ollamaId ; do printf '%s:latest abc123 1 GB now\n' "$ollamaId" ; done < "$RIG_LOG/ollama.models"
		;;
	create)
		printf 'HOME=%s\nPWD=%s\nOLLAMA_HOST=%s\nOLLAMA_MODELS=%s\n' "$HOME" "$( pwd -P )" "${OLLAMA_HOST:-}" "${OLLAMA_MODELS:-}" > "$RIG_LOG/ollama.createenv"
		cat "$4" > "$RIG_LOG/ollama.modelfile.$2"
		{ grep -v -x -F -e "$2" "$RIG_LOG/ollama.models" 2> /dev/null ; printf '%s\n' "$2" ; } > "$RIG_LOG/ollama.models.new"
		mv "$RIG_LOG/ollama.models.new" "$RIG_LOG/ollama.models"
		;;
	rm)
		{ grep -v -x -F -e "$2" "$RIG_LOG/ollama.models" 2> /dev/null ; : ; } > "$RIG_LOG/ollama.models.new"
		mv "$RIG_LOG/ollama.models.new" "$RIG_LOG/ollama.models"
		;;
esac
exit 0
EOF
## su as the service user is asked: the user and the command are logged, and the command runs in the rig, as su -m leaves the environment
cat > "$rigStubs/su" <<'EOF'
#!/bin/sh
printf '%s\n' "$2" >> "$RIG_LOG/su.users"
[ "$1" = -m ] && [ "$3" = -c ] || exit 64
exec sh -c "$4"
EOF
cat > "$rigStubs/pkg" <<'EOF'
#!/bin/sh
printf 'pkg %s\n' "$*" >> "$RIG_LOG/order.calls"
exit 0
EOF
cat > "$rigStubs/uname" <<'EOF'
#!/bin/sh
[ -z "${RIG_OS:-}" ] || { echo "$RIG_OS" ; exit 0 ; }
exec /usr/bin/uname "$@"
EOF
cat > "$rigStubs/id" <<'EOF'
#!/bin/sh
[ -z "${RIG_UID:-}" ] || [ "$1" != -u ] || { echo "$RIG_UID" ; exit 0 ; }
exec /usr/bin/id "$@"
EOF
cat > "$rigStubs/sysctl" <<'EOF'
#!/bin/sh
[ "${RIG_OS:-}" != FreeBSD ] || [ "$2" != hw.physmem ] || { echo 4294967296 ; exit 0 ; }
for sysctlReal in /usr/sbin/sysctl /sbin/sysctl ; do [ ! -x "$sysctlReal" ] || exec "$sysctlReal" "$@" ; done
exit 1
EOF
## a start that fails leaves the model list stale, which removing it stands for: install must write it again after the failure
cat > "$rigStubs/service" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >> "$RIG_LOG/service.calls"
[ "${RIG_SERVICE_FAIL:-}" != 1 ] || { rm -f "$RIG_DATA/models.json" ; exit 1 ; }
exit 0
EOF
cat > "$rigStubs/chown" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >> "$RIG_LOG/chown.args"
EOF
## a mount of procfs makes the procfs file of the rig readable, as the real one makes /proc/curproc/file; RIG_MOUNT_FAIL=1 refuses it
cat > "$rigStubs/mount" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >> "$RIG_LOG/mount.calls"
[ "${RIG_MOUNT_FAIL:-}" != 1 ] || exit 1
: > "$RIG_PROC"
EOF
printf '#!/bin/sh\nexit 0\n' > "$rigStubs/pw"
printf '#!/bin/sh\nexit 0\n' > "$rigStubs/sysrc"
chmod +x "$rigStubs"/*
rigLog="$rigTmp/log" ; mkdir -p "$rigLog"
rigRun(){ ## input file, command and arguments... -- its status, with the rig PATH; standard output in out, standard error in err
	local runInput="$1" ; shift
	env -i HOME="$rigTmp" PATH="$rigPath" RIG_LOG="$rigLog" RIG_DATA="$rigData" RIG_PROC="$rigProc" MDCI_FILES_PATH="$rigFiles" "$@" > "$rigTmp/out" 2> "$rigTmp/err" < "$runInput"
}
rigPath="$rigStubs:/usr/bin:/bin:/usr/sbin:/sbin"
rigNoEngines="/usr/bin:/bin:/usr/sbin:/sbin"
rigKv(){ ## key -- the value of that key in the last standard output
	LC_ALL=C awk -v wantedKey="$1" '{ colonAt = index( $0, ": " ) ; if ( colonAt > 0 && substr( $0, 1, colonAt - 1 ) == wantedKey ) { print substr( $0, colonAt + 2 ) ; exit ; } ; }' "$rigTmp/out"
}
rigTree(){ ## -- every file under the data folder with its size, sorted: what a read must leave as it is
	( cd "$rigData" && find . -type f -exec wc -c {} + | LC_ALL=C sort | LC_ALL=C tr -s ' ' )
}
printf '%0100d' 0 > "$rigData/models/chat-a.gguf" ; printf 'a' > "$rigData/state/chat-a.ok"
head -c 150 /dev/zero > "$rigData/models/chat-b.gguf" ; printf 'b' > "$rigData/state/chat-b.ok"

echo "-- 1. check --parse --"
rigTreeBefore="$( rigTree )"
rigRun /dev/null "$rigTool" check --parse && rigRc=0 || rigRc=$?
rigAssert "a model of the wrong size: the feature is broken, and the exit says so" "$rigRc $( sed -n 1p "$rigTmp/out" )" "1 local-ai: broken"
rigAssert "chat-a is whole: installed, its bytes on disk and expected, the memory a chat model takes (its file and a sixth), and running, the chat server being up" "$( rigKv part.chat-a.state ) $( rigKv part.chat-a.disk_bytes ) $( rigKv part.chat-a.expected_bytes ) $( rigKv part.chat-a.memory_bytes ) $( rigKv part.chat-a.running ) $( rigKv part.chat-a.part )" "installed 100 100 116 yes chat"
rigAssert "chat-b is not: broken, with its reason, the file it has and the file it should have, and it does not run" "$( rigKv part.chat-b.state ) | $( rigKv part.chat-b.why ) | $( rigKv part.chat-b.disk_bytes ) $( rigKv part.chat-b.expected_bytes ) $( rigKv part.chat-b.running )" "broken | the file size differs from the manifest | 150 200 no"
rigAssert "stt-a is not there: not installed, nothing on disk, the memory it would take (its file), not running" "$( rigKv part.stt-a.state ) $( rigKv part.stt-a.disk_bytes ) $( rigKv part.stt-a.memory_bytes ) $( rigKv part.stt-a.running )" "not installed 0 50 no"
rigAssert "every model of the manifest has its six keys, and the engines say what they are" "$( LC_ALL=C grep -c '^part\.[a-z0-9-]*\.\(part\|state\|disk_bytes\|expected_bytes\|memory_bytes\|running\): ' "$rigTmp/out" ) $( rigKv engine.chat.state ) $( rigKv engine.stt.state ) $( rigKv engine.stt.path )" "24 running absent none"
rigAssert "the host and the data folder: the folder is the rig's, set up, with the profile and the bytes free" "$( rigKv host.data | LC_ALL=C sed "s|^$rigData\$|rig|" ) $( rigKv setup ) $( rigKv host.profile ) $( rigKv host.free_bytes | awk '{ print ( $1 > 0 ) ? "free" : "none" ; }' )" "rig yes shared-cpu free"
rigAssert "every line is key: value, and nothing but them is on standard output" "$( LC_ALL=C grep -c -v '^[A-Za-z0-9._-]*: ' "$rigTmp/out" || : )" "0"
rigAssert "a check changes nothing" "$( rigTree | cksum )" "$( printf '%s\n' "$rigTreeBefore" | cksum )"
rm -f "$rigData/models/chat-b.gguf" "$rigData/state/chat-b.ok" "$rigData/state/chat-a.ok"
rigRun /dev/null "$rigTool" check --parse && rigRc=0 || rigRc=$?
rigAssert "a file with no verified marker is broken, and says so; the marker is what makes it installed" "$rigRc $( sed -n 1p "$rigTmp/out" ) | $( rigKv part.chat-a.state ): $( rigKv part.chat-a.why ) | $( rigKv part.chat-b.state )" "1 local-ai: broken | broken: the file has no verified marker | not installed"
printf 'a' > "$rigData/state/chat-a.ok"
rigRun /dev/null "$rigTool" check --parse && rigRc=0 || rigRc=$?
rigAssert "whole, and its server up: the feature is installed and the exit is 0" "$rigRc $( sed -n 1p "$rigTmp/out" )" "0 local-ai: installed"
rigPath="$rigNoEngines"
rigRun /dev/null "$rigTool" check --parse && rigRc=0 || rigRc=$?
rigAssert "a model whole and no server on the host: installed, not running, and no exit for it (the human check does not fail it either)" "$rigRc $( sed -n 1p "$rigTmp/out" ) $( rigKv part.chat-a.running ) $( rigKv engine.chat.state )" "0 local-ai: installed no absent"
rm -f "$rigData/models/chat-a.gguf" "$rigData/state/chat-a.ok"
rigRun /dev/null "$rigTool" check --parse && rigRc=0 || rigRc=$?
rigAssert "nothing installed and no engine: not installed, and the exit is 0" "$rigRc $( sed -n 1p "$rigTmp/out" )" "0 local-ai: not installed"
rigPath="$rigStubs:/usr/bin:/bin:/usr/sbin:/sbin"
rigRun /dev/null env LAI_NOTHING=1 "$rigTool" check --parse --no-such && rigRc=0 || rigRc=$?
rigAssert "an option it does not know is refused in one line" "$rigRc $( grep -c -F -- '⛔ ERROR: local-ai: check: unknown option --no-such' "$rigTmp/err" ) $( wc -c < "$rigTmp/out" | LC_ALL=C tr -d ' ' )" "1 1 0"
printf '%0100d' 0 > "$rigData/models/chat-a.gguf" ; printf 'a' > "$rigData/state/chat-a.ok"

echo "-- 2. the human check is as it was --"
rigRun /dev/null "$rigTool" check && rigRc=0 || rigRc=$?
rigAssert "the report: the host, the part, the model with its size and the verdict, the endpoint; not one key: value line" "$rigRc $( grep -c -x -e '== host' -e '== chat' -e '  model:    chat-a  0 MB  size-ok' "$rigTmp/out" ) $( LC_ALL=C grep -c '^[a-z.-]*: ' "$rigTmp/out" || : )" "0 3 0"

echo "-- 3. the plans --"
rigTreeBefore="$( rigTree )"
rigRun /dev/null "$rigTool" install --dry-run --parse chat-engine chat-b && rigRc=0 || rigRc=$?
rigAssert "install: the engine that is there, the model that is not, the download, the memory the model wants (its file and a sixth), the space and the memory of the host, not blocked" "$rigRc | $( rigKv plan.present ) | $( rigKv plan.model ) | $( rigKv plan.download_bytes ) $( rigKv plan.ram_need_bytes ) $( rigKv plan.blocked )" "0 | engine chat | chat-b 200 | 200 233 no"
rigAssert "and the free space and the memory are numbers" "$( rigKv plan.free_bytes | awk '{ print ( $1 > 0 ) ? "n" : "x" ; }' )$( rigKv plan.ram_bytes | awk '{ print ( $1 > 0 ) ? "n" : "x" ; }' )" "nn"
rigRun /dev/null "$rigTool" install --parse chat-a chat-b && rigRc=0 || rigRc=$?
rigAssert "a model that is installed is said to be there and not fetched again: --parse is a plan and implies --dry-run" "$( rigKv plan.present ) | $( rigKv plan.model ) | $( rigKv plan.download_bytes )" "model chat-a | chat-b 200 | 200"
rigRun /dev/null "$rigTool" install --dry-run --parse huge && rigRc=0 || rigRc=$?
rigAssert "more than the host has free: blocked, with the reason, and the exit is still 0 (the plan is the answer)" "$rigRc $( rigKv plan.blocked ) | $( rigKv plan.why )" "0 yes | not enough free space in $rigData"
rigRun /dev/null "$rigTool" install --dry-run --parse nothing && rigRc=0 || rigRc=$?
rigAssert "a model that is none: blocked, and said" "$( rigKv plan.blocked ) | $( rigKv plan.why )" "yes | unknown model nothing"
rigRun /dev/null "$rigTool" uninstall --dry-run chat-a && rigRc=0 || rigRc=$?
rigAssert "uninstall: the file that would go with its bytes, what is freed, nothing blocked" "$rigRc | $( rigKv plan.remove ) | $( rigKv plan.reclaim_bytes ) $( rigKv plan.blocked )" "0 | chat-a 100 | 100 no"
rigRun /dev/null "$rigTool" uninstall --parse chat-b && rigRc=0 || rigRc=$?
rigAssert "a model that is not there frees nothing, and removes nothing" "$( rigKv plan.reclaim_bytes ) $( grep -c '^plan.remove' "$rigTmp/out" || : )" "0 0"
rigRun /dev/null "$rigTool" uninstall --dry-run nothing && rigRc=0 || rigRc=$?
rigAssert "a name that is none is refused" "$rigRc $( grep -c -F -- 'unknown part or model nothing' "$rigTmp/err" )" "1 1"
rigAssert "no plan changes a file" "$( rigTree | cksum )" "$( printf '%s\n' "$rigTreeBefore" | cksum )"

echo "-- 4. ask, transcribe --"
: > "$rigLog/curl.args"
printf 'say "hello"\nsecond \\ line\twith a tab\n' > "$rigTmp/prompt"
rigRun "$rigTmp/prompt" "$rigTool" ask chat-a 64 && rigRc=0 || rigRc=$?
rigAssert "ask: the answer of the server as it is, on standard output" "$rigRc $( cat "$rigTmp/out" )" '0 {"choices":[{"message":{"content":"pong"}}]}'
rigAssert "the body went on standard input of curl, escaped: the model, the token limit, the quote, the newline, the backslash and the tab" "$( cat "$rigLog/curl.body" )" '{"model":"chat-a","max_tokens":64,"messages":[{"role":"user","content":"say \"hello\"\nsecond \\ line\twith a tab"}]}'
rigAssert "and nothing of the prompt is on any command line, where every user of the host reads it" "$( LC_ALL=C grep -c -e hello -e second "$rigLog/curl.args" || : )" "0"
rigRun "$rigTmp/prompt" "$rigTool" ask stt-a && rigRc=0 || rigRc=$?
rigAssert "a model that is not an installed chat model is refused" "$rigRc $( grep -c -F -- '⛔ ERROR: local-ai: ask: stt-a is not an installed chat model' "$rigTmp/err" ) $( wc -c < "$rigTmp/out" | LC_ALL=C tr -d ' ' )" "1 1 0"
rigRun /dev/null "$rigTool" ask chat-a && rigRc=0 || rigRc=$?
rigAssert "an empty prompt is refused" "$rigRc $( grep -c -F -- '⛔ ERROR: local-ai: ask: the prompt is empty' "$rigTmp/err" )" "1 1"
rigRun /dev/null "$rigTool" transcribe && rigRc=0 || rigRc=$?
rigAssert "transcribe with no speech server: refused, said, and no silence left in the run folder" "$rigRc $( grep -c -F -- 'transcribe: the speech endpoint' "$rigTmp/err" ) $( ls "$rigData/run" | grep -c . || : )" "1 1 0"
printf '#!/bin/sh\nexit 0\n' > "$rigStubs/whisper-server" ; chmod +x "$rigStubs/whisper-server"
: > "$rigLog/curl.args"
rigRun /dev/null "$rigTool" transcribe && rigRc=0 || rigRc=$?
rigAssert "transcribe with the speech server up: one second of silence is sent and removed, the answer is the server's, and the wait is 900 seconds" "$rigRc $( cat "$rigTmp/out" ) $( grep -c -F -- 'file=@' "$rigLog/curl.args" || : ) $( ls "$rigData/run" | grep -c . || : ) $( grep -c -F -- '--max-time 900' "$rigLog/curl.args" || : )" '0 {"text":" hello"} 1 0 1'
printf 'RIFFrig' > "$rigTmp/speech.wav"
: > "$rigLog/curl.args"
rigRun /dev/null "$rigTool" transcribe "$rigTmp/speech.wav" && rigRc=0 || rigRc=$?
rigAssert "a file is sent as it is, and kept" "$rigRc $( grep -c -F -- "file=@$rigTmp/speech.wav" "$rigLog/curl.args" || : ) $( [ -f "$rigTmp/speech.wav" ] && echo kept )" "0 1 kept"
rigRun /dev/null "$rigTool" transcribe "$rigTmp/no-such.wav" && rigRc=0 || rigRc=$?
rigAssert "a file that is none is refused" "$rigRc $( grep -c -F -- 'transcribe: not a file' "$rigTmp/err" )" "1 1"

echo "-- 5. the check fragment --"
rigFragment="$rigFeature/host/install/feature-local-ai.2.check.txt"
rigRun /dev/null env MDCI_CHECK_PARSE=1 sh "$rigFragment" && rigRc=0 || rigRc=$?
rigAssert "MDCI_CHECK_PARSE=1: the key: value lines on standard output, the first the feature, and the status of the check" "$rigRc $( sed -n 1p "$rigTmp/out" ) $( rigKv part.chat-a.state ) $( LC_ALL=C grep -c -v '^[A-Za-z0-9._-]*: ' "$rigTmp/out" || : )" "0 local-ai: installed installed 0"
rigRun /dev/null sh "$rigFragment" && rigRc=0 || rigRc=$?
rigAssert "without it, as it was: nothing on standard output, the report on standard error, and 0" "$rigRc $( wc -c < "$rigTmp/out" | LC_ALL=C tr -d ' ' ) $( grep -c -x -e 'local-ai:check: report' -e '== host' "$rigTmp/err" )" "0 0 2"
rigRun /dev/null env MDCI_CHECK_PARSE=1 MDCI_FILES_PATH="$rigTmp/nowhere" sh "$rigFragment" && rigRc=0 || rigRc=$?
rigAssert "the command not deployed: the first line still says what the feature is, and the status is 1" "$rigRc $( sed -n 1p "$rigTmp/out" )" "1 local-ai: not installed"
rigAssert "the comments of the fragment hold no apostrophe (the generated installer passes through bash 3.2)" "$( LC_ALL=C grep '^[[:space:]]*#' "$rigFragment" | grep -c "'" || : )" "0"

echo "-- 6. the check fragment of LanceDB --"
rigRun /dev/null env LANCEDB_HOME="$rigTmp/lancedb-home" sh "$rigLancedb/host/install/feature-lancedb.check.txt" && rigRc=0 || rigRc=$?
rigAssert "no home: the first line says what the feature is (not installed, or not supported where the machine is not covered), key: value all through, nothing created" "$( sed -n 1p "$rigTmp/out" | sed -e 's/^lancedb: not installed$/lancedb: ok/' -e 's/^lancedb: not supported here$/lancedb: ok/' ) $( LC_ALL=C grep -c -v '^[A-Za-z0-9._-]*: ' "$rigTmp/out" || : ) $( [ -e "$rigTmp/lancedb-home" ] && echo made )" "lancedb: ok 0 "

echo "-- 7. the rc scripts --"
cat > "$rigTmp/rc.subr" <<'EOF'
load_rc_config() { : ; }
run_rc_command() { eval "rigUser=\${${name}_user:-}" ; printf 'pidfile=%s\nargs=%s\nuser=%s\n' "$pidfile" "$command_args" "$rigUser" ; }
EOF
for rigName in mdci_ai_chat mdci_ai_stt ; do
	LC_ALL=C sed -e "s|^\. /etc/rc.subr\$|. $rigTmp/rc.subr|" "$rigFeature/data/local-ai/rc.d/$rigName" > "$rigTmp/$rigName.rc"
	[ "$( LC_ALL=C grep -c -x ". $rigTmp/rc.subr" "$rigTmp/$rigName.rc" )" = 1 ] || rigRefuse "$rigName does not load /etc/rc.subr on a line of its own"
	rigRun /dev/null sh "$rigTmp/$rigName.rc" start && rigRc=0 || rigRc=$?
	rigAssert "$rigName: the pid file is in the run folder of the service user, not in /var/run, and daemon -P is given that same path" "$rigRc $( sed -n 's/^pidfile=//p' "$rigTmp/out" ) $( grep -c -F -e "args=-P /var/db/mdci-local-ai/run/$rigName.pid " "$rigTmp/out" )" "0 /var/db/mdci-local-ai/run/$rigName.pid 1"
	rigAssert "$rigName: rc.subr runs it as the service user, and daemon is given no -u, so a restart of its child can set the user" "$( sed -n 's/^user=//p' "$rigTmp/out" ) $( grep -c -e '^args=.* -u ' "$rigTmp/out" )" "mdci-ai 0"
done

echo "-- 8. serve chat: ollama serve, everything in the data folder --"
rigServeChat(){ ## environment... -- serve chat as a FreeBSD host: rc, the arguments ollama was started with, and the environment and working folder it was given
	: > "$rigLog/ollama.args" ; : > "$rigLog/ollama.env"
	local serveRc=0
	rigRun /dev/null env RIG_OS=FreeBSD "$@" "$rigTool" serve chat || serveRc=$?
	printf '%s | %s | %s\n' "$serveRc" "$( cat "$rigLog/ollama.args" )" "$( LC_ALL=C paste -s -d ' ' "$rigLog/ollama.env" )"
	return "$serveRc"
}
rigAssert "serve chat: ollama serve with no thread or context flag; its address, model folder, keep-alive and one request at a time; its home and working folder in the data folder" "$( rigServeChat )" "0 | serve | HOME=$rigData/cache PWD=$rigData/cache OLLAMA_HOST=127.0.0.1:8181 OLLAMA_MODELS=$rigData/ollama OLLAMA_KEEP_ALIVE=24h OLLAMA_NUM_PARALLEL=1 OLLAMA_MAX_LOADED_MODELS=1"
rigAssert "the server is started with the package folders on its PATH, as rc.subr gives a service the base PATH alone" "$( case ":$( cat "$rigLog/ollama.path" ):" in (*:/usr/local/bin:*) printf yes ;; (*) printf no ;; esac )" yes
rigLoaded=
for rigProfile in shared-cpu big-cpu gpu ; do
	printf 'LAI_PROFILE="%s"\n' "$rigProfile" > "$rigData/local-ai.conf"
	rigServeChat > /dev/null || :
	rigLoaded="$rigLoaded $( sed -n 's/^OLLAMA_MAX_LOADED_MODELS=//p' "$rigLog/ollama.env" )"
done
rigAssert "the models kept loaded at once: one on shared-cpu, two on big-cpu and on gpu" "$rigLoaded" " 1 2 2"
printf 'LAI_CHAT_ADDR="127.0.0.1:9191"\n' > "$rigData/local-ai.conf"
rigAssert "the chat address of the configuration is the one ollama listens on" "$( rigServeChat | sed 's/.*OLLAMA_HOST=\([^ ]*\) .*/\1/' )" "127.0.0.1:9191"
rm -f "$rigData/local-ai.conf" "$rigData/state/chat-a.ok"
rigServeChat > /dev/null && rigRc=0 || rigRc=$?
rigAssert "no chat model installed: nothing is started, and the exit is 78 so the service retries and does not spin" "$rigRc $( wc -c < "$rigLog/ollama.args" | LC_ALL=C tr -d ' ' )" "78 0"
printf 'a' > "$rigData/state/chat-a.ok"
rigPath="$rigNoEngines"
rigServeChat > /dev/null && rigRc=0 || rigRc=$?
rigAssert "no ollama on the host: the exit is 78 and the reason is said" "$rigRc $( grep -c -F -- 'serve:chat: ollama not installed' "$rigTmp/err" )" "78 1"
rigPath="$rigStubs:/usr/bin:/bin:/usr/sbin:/sbin"
mv "$rigData/cache" "$rigData/cache.away"
rigServeChat > /dev/null && rigRc=0 || rigRc=$?
rigAssert "the cache folder, where the working folder must be, is missing: the exit is 78, it is said, and nothing is started" "$rigRc $( grep -c -F -- 'serve:chat: ' "$rigTmp/err" ) $( wc -c < "$rigLog/ollama.args" | LC_ALL=C tr -d ' ' )" "78 1 0"
mv "$rigData/cache.away" "$rigData/cache"

echo "-- 9. the manifest as shipped --"
mkdir -p "$rigTmp/real/rc.d"
cp "$rigTool" "$rigTmp/real/mdci-local-ai" && cp "$rigFeature/data/local-ai/models.tsv" "$rigTmp/real/models.tsv" || rigRefuse "the shipped manifest is not copied"
rigDefaults=
for rigProfile in shared-cpu big-cpu gpu ; do
	printf 'LAI_PROFILE="%s"\n' "$rigProfile" > "$rigData/local-ai.conf"
	rigRun /dev/null "$rigTmp/real/mdci-local-ai" install --parse chat && rigRc=0 || rigRc=$?
	rigDefaults="$rigDefaults $rigProfile=$( rigKv plan.model | awk '{ print $1 ; }' )"
	[ "$rigProfile" != shared-cpu ] || rigSharedNeed="$( rigKv plan.ram_need_bytes )"
done
rm -f "$rigData/local-ai.conf"
rigAssert "the default chat model of each profile" "$rigDefaults" " shared-cpu=qwen3.5-4b-q4_k_m big-cpu=qwen3.5-9b-q8_0 gpu=qwen3.8-27b-q8_0"
rigAssert "the shared-cpu default needs memory to run, by the install check, with 512 MiB of a 4 GiB host left for the system" "$( awk -v needBytes="$rigSharedNeed" 'BEGIN { print ( needBytes > 0 && needBytes <= 4294967296 - 536870912 ) ? "fits" : "too big" ; }' )" "fits"
rigAssert "one default for each profile of the manifest, and one for the speech model" "$( LC_ALL=C awk -F'\t' '$0 !~ /^#/ { entryCount = split( $6, profileEntries, "," ) ; for ( entryAt = 1 ; entryAt <= entryCount ; entryAt++ ) if ( profileEntries[entryAt] ~ /\*$/ ) defaultCount[profileEntries[entryAt]]++ ; } END { print defaultCount["shared-cpu*"], defaultCount["big-cpu*"], defaultCount["gpu*"], defaultCount["all*"] ; }' "$rigTmp/real/models.tsv" )" "1 1 1 1"
rigRun /dev/null "$rigTmp/real/mdci-local-ai" list --available && rigRc=0 || rigRc=$?
rigAssert "the q8_0 row of shared-cpu stays, and is no default" "$( awk '$1 == "qwen3.5-4b-q8_0" { print $NF ; }' "$rigTmp/out" )" "shared-cpu"

echo "-- 10. install: a service that should start and does not --"
rm -f "$rigData/models.json" "$rigLog/service.calls" "$rigLog/chown.args"
rigRun /dev/null env RIG_OS=FreeBSD RIG_UID=0 RIG_SERVICE_FAIL=1 "$rigTool" install chat-engine stt-engine && rigRc=0 || rigRc=$?
rigAssert "chat starts and fails, stt has no model: the exit is 1, the error names chat, stt is a warning, the model list is written again after the failure" "$rigRc $( grep -c -F -- '⛔ ERROR: local-ai: install: service did not start: chat' "$rigTmp/err" ) $( grep -c -F -- '🙋 WARNING: local-ai: install:stt: no model installed yet, service not started' "$rigTmp/err" ) $( [ -f "$rigData/models.json" ] && echo refreshed )" "1 1 1 refreshed"
rigAssert "setup gives the run folder, where the pid file is written, and the model folder of ollama to the service user" "$( grep -c -x -F "mdci-ai:mdci-ai $rigData/cache $rigData/run $rigData/ollama" "$rigLog/chown.args" | awk '{ print ( $1 > 0 ) ? "given" : "not given" ; }' )" "given"
rigRun /dev/null env RIG_OS=FreeBSD RIG_UID=0 RIG_SERVICE_FAIL=1 "$rigTool" install stt-engine && rigRc=0 || rigRc=$?
rigAssert "a part with no model yet is a warning only: the exit is 0" "$rigRc $( grep -c -F -- '⛔ ERROR' "$rigTmp/err" || : )" "0 0"
: > "$rigLog/service.calls"
rigRun /dev/null env RIG_OS=FreeBSD RIG_UID=0 "$rigTool" install chat-engine stt-engine && rigRc=0 || rigRc=$?
rigAssert "every service starts: the exit is 0, no error, chat is restarted once and stt not at all" "$rigRc $( grep -c -F -- '⛔ ERROR' "$rigTmp/err" || : ) $( grep -c -x 'mdci_ai_chat restart' "$rigLog/service.calls" ) $( LC_ALL=C grep -c -e stt "$rigLog/service.calls" || : )" "0 0 1 0"

echo "-- 11. setup: procfs on FreeBSD --"
rigSetup(){ ## environment... -- setup as root on FreeBSD: rc, how often mount was called, the lines of the fstab, and of them the lines that mount procfs on /proc
	local setupRc=0
	rigRun /dev/null env RIG_OS=FreeBSD RIG_UID=0 "$@" "$rigTool" setup || setupRc=$?
	printf '%s\n' "$setupRc $( grep -c -x -F -e '-t procfs proc /proc' "$rigLog/mount.calls" || : ) $( LC_ALL=C grep -c . "$rigFstab" || : ) $( awk '$1 !~ /^#/ && $2 == "/proc" && $3 == "procfs" { procCount++ ; } END { print procCount + 0 ; }' "$rigFstab" )"
}
rm -f "$rigProc" ; : > "$rigLog/mount.calls"
printf '%s\n' '/dev/ada0p2 / ufs rw 1 1' '#proc /proc procfs rw 0 0' > "$rigFstab"
rigAssert "no procfs: mount is called once with -t procfs proc /proc, and the fstab gains one line, the commented procfs line not counting" "$( rigSetup )" "0 1 3 1"
rigAssert "the line is the one asked for" "$( grep -c -x -F 'proc /proc procfs rw 0 0' "$rigFstab" )" "1"
: > "$rigLog/mount.calls"
rigAssert "a second setup: procfs is there, so no second mount call and no second fstab line" "$( rigSetup )" "0 0 3 1"
rm -f "$rigProc" ; : > "$rigLog/mount.calls"
printf '%s\n' '/dev/ada0p2 / ufs rw 1 1' $'proc\t/proc\tprocfs\trw,nosuid\t0\t0' > "$rigFstab"
rigAssert "an fstab that already mounts procfs on /proc, in its own spelling: mounted, and no line added" "$( rigSetup )" "0 1 2 1"
rm -f "$rigProc" ; : > "$rigLog/mount.calls"
printf '%s\n' '/dev/ada0p2 / ufs rw 1 1' > "$rigFstab"
rigAssert "the mount fails: setup exits 1, names procfs in its error, and writes nothing to the fstab" "$( rigSetup RIG_MOUNT_FAIL=1 ) $( grep -c -F -- '⛔ ERROR: local-ai: setup: mounting procfs' "$rigTmp/err" )" "1 1 1 0 1"

echo "-- 12. the ollama model of every installed chat model --"
rigChatA(){ ## -- chat-a is installed, whole and marked
	printf '%0100d' 0 > "$rigData/models/chat-a.gguf" ; printf 'a' > "$rigData/state/chat-a.ok"
}
rigCreates(){ ## -- how often ollama was asked to create a model
	grep -c '^create ' "$rigLog/ollama.calls" || :
}
rigChatA
rm -f "$rigLog/ollama.models" "$rigLog/ollama.calls" "$rigLog/su.users" "$rigData/ollama/Modelfile."* "$rigData/local-ai.conf"
rigRun /dev/null env RIG_OS=FreeBSD RIG_UID=0 "$rigTool" refresh && rigRc=0 || rigRc=$?
rigAssert "refresh with the chat endpoint up: one ollama model, named by the id, from the file, with the context of the profile" "$rigRc $( rigCreates ) $( grep -c -x -F "create chat-a -f $rigData/ollama/Modelfile.chat-a" "$rigLog/ollama.calls" ) | $( LC_ALL=C paste -s -d '|' "$rigData/ollama/Modelfile.chat-a" )" "0 1 1 | FROM $rigData/models/chat-a.gguf|PARAMETER num_ctx 8192"
rigAssert "it is made by the service user, with its home and working folder and its model folder in the data folder, against the chat address" "$( LC_ALL=C sort -u "$rigLog/su.users" ) $( LC_ALL=C paste -s -d ' ' "$rigLog/ollama.createenv" )" "mdci-ai HOME=$rigData/cache PWD=$rigData/cache OLLAMA_HOST=127.0.0.1:8181 OLLAMA_MODELS=$rigData/ollama"
rigRun /dev/null env RIG_OS=FreeBSD RIG_UID=0 "$rigTool" refresh && rigRc=0 || rigRc=$?
rigAssert "a second refresh finds it listed, with the same Modelfile: nothing is made again" "$( rigCreates )" "1"
printf 'LAI_CHAT_CTX="4096"\n' > "$rigData/local-ai.conf"
rigRun /dev/null env RIG_OS=FreeBSD RIG_UID=0 "$rigTool" refresh && rigRc=0 || rigRc=$?
rigAssert "LAI_CHAT_CTX set: the model is made again with that context" "$( rigCreates ) $( sed -n 's/^PARAMETER num_ctx //p' "$rigData/ollama/Modelfile.chat-a" )" "2 4096"
rigCtx=
for rigProfile in big-cpu gpu shared-cpu ; do
	printf 'LAI_PROFILE="%s"\n' "$rigProfile" > "$rigData/local-ai.conf"
	rigRun /dev/null env RIG_OS=FreeBSD RIG_UID=0 "$rigTool" refresh && rigRc=0 || rigRc=$?
	rigCtx="$rigCtx $( sed -n 's/^PARAMETER num_ctx //p' "$rigData/ollama/Modelfile.chat-a" )"
done
rigAssert "LAI_CHAT_CTX empty: the context follows the profile, 16384 on big-cpu, 32768 on gpu, 8192 on shared-cpu" "$rigCtx" " 16384 32768 8192"
printf 'LAI_CHAT_CTX="12x"\n' > "$rigData/local-ai.conf"
rigRun /dev/null env RIG_OS=FreeBSD RIG_UID=0 "$rigTool" setup && rigRc=0 || rigRc=$?
rigAssert "setup refuses a context that is not a number of tokens, in one line" "$rigRc $( grep -c -F -- '⛔ ERROR: local-ai: LAI_CHAT_CTX must be empty or a number of tokens' "$rigTmp/err" )" "1 1"
rm -f "$rigData/local-ai.conf" "$rigLog/ollama.models"
rigCreatesBefore="$( rigCreates )"
rigRun /dev/null env RIG_OS=FreeBSD RIG_UID=0 "$rigTool" refresh && rigRc=0 || rigRc=$?
rigAssert "the server has lost the model, the Modelfile is as it was: it is made again" "$(( $( rigCreates ) - rigCreatesBefore ))" "1"
rm -f "$rigLog/ollama.models" ; : > "$rigLog/ollama.calls"
rigRun /dev/null env RIG_OS=FreeBSD RIG_UID=0 RIG_CURL_FAIL=1 "$rigTool" refresh && rigRc=0 || rigRc=$?
rigAssert "the chat endpoint is down: no call to ollama, and refresh still exits 0" "$rigRc $( wc -c < "$rigLog/ollama.calls" | LC_ALL=C tr -d ' ' )" "0 0"
rm -f "$rigLog/su.users" ; : > "$rigLog/ollama.calls"
rigRun /dev/null env RIG_OS=Darwin "$rigTool" refresh && rigRc=0 || rigRc=$?
rigAssert "on Darwin the client runs directly, not through su, with the same folders" "$( rigCreates ) $( [ -f "$rigLog/su.users" ] && echo su || echo direct ) $( LC_ALL=C paste -s -d ' ' "$rigLog/ollama.createenv" )" "1 direct HOME=$rigData/cache PWD=$rigData/cache OLLAMA_HOST=127.0.0.1:8181 OLLAMA_MODELS=$rigData/ollama"
rigAssert "models.ini is still written for readers of it, one section for the installed chat model" "$( LC_ALL=C paste -s -d '|' "$rigData/models.ini" )" "[chat-a]|model = $rigData/models/chat-a.gguf|"

echo "-- 13. the chat endpoint is probed on /api/version --"
: > "$rigLog/curl.args"
rigRun /dev/null env RIG_OS=FreeBSD "$rigTool" check --parse && rigRc=0 || rigRc=$?
rigAssert "the probe asks /api/version of the chat address, and never /health" "$( grep -c -F -- 'http://127.0.0.1:8181/api/version' "$rigLog/curl.args" | awk '{ print ( $1 > 0 ) ? "probed" : "not probed" ; }' ) $( grep -c -F -- '/health' "$rigLog/curl.args" || : )" "probed 0"
rigAssert "the model list names /api/version as the liveness URL of the chat endpoint" "$( sed -n 's/.*"health":"\([^"]*\)".*/\1/p' "$rigData/models.json" )" "http://127.0.0.1:8181/api/version"

echo "-- 14. uninstall: the ollama model goes before the engine --"
rigChatA ; printf 'chat-a\n' > "$rigLog/ollama.models" ; : > "$rigLog/ollama.calls"
rigRun /dev/null env RIG_OS=FreeBSD RIG_UID=0 "$rigTool" uninstall chat-a && rigRc=0 || rigRc=$?
rigAssert "a model id: its ollama model is removed and its file goes" "$rigRc $( grep -c -x 'rm chat-a' "$rigLog/ollama.calls" ) $( [ -f "$rigData/models/chat-a.gguf" ] && echo file || echo gone ) $( wc -l < "$rigLog/ollama.models" | LC_ALL=C tr -d ' ' )" "0 1 gone 0"
for rigToken in chat all ; do
	rigChatA ; printf 'chat-a\n' > "$rigLog/ollama.models" ; : > "$rigLog/order.calls"
	rigRun /dev/null env RIG_OS=FreeBSD RIG_UID=0 "$rigTool" uninstall "$rigToken" && rigRc=0 || rigRc=$?
	rigAssert "$rigToken: the ollama model is removed before the package ollama is" "$rigRc $( awk '/^ollama rm chat-a$/ { removeAt = NR ; } /^pkg delete -y ollama$/ { packageAt = NR ; } END { print ( removeAt > 0 && packageAt > removeAt ) ? "model first" : "wrong order " removeAt " " packageAt ; }' "$rigLog/order.calls" )" "0 model first"
done
rigChatA ; printf 'chat-a\n' > "$rigLog/ollama.models" ; : > "$rigLog/ollama.calls"
rigRun /dev/null env RIG_OS=FreeBSD RIG_UID=0 RIG_CURL_FAIL=1 "$rigTool" uninstall chat-a && rigRc=0 || rigRc=$?
rigAssert "the chat endpoint down: the file goes, no rm is made, and the ollama model left is said" "$rigRc $( grep -c '^rm ' "$rigLog/ollama.calls" || : ) $( grep -c -F -- 'ollama model chat-a not removed' "$rigTmp/err" ) $( [ -f "$rigData/models/chat-a.gguf" ] && echo file || echo gone )" "0 0 1 gone"

echo "-- 15. the chat package is ollama --"
rigPath="$rigNoEngines"
rigPackages=
for rigHost in FreeBSD Darwin ; do
	rigRun /dev/null env RIG_OS="$rigHost" "$rigTool" install --dry-run --parse chat-engine && rigRc=0 || rigRc=$?
	rigPackages="$rigPackages $rigHost=$( rigKv plan.package )"
done
rigPath="$rigStubs:/usr/bin:/bin:/usr/sbin:/sbin"
rigAssert "chat-engine installs the package ollama, on FreeBSD and on Darwin" "$rigPackages" " FreeBSD=ollama Darwin=ollama"
mv "$rigStubs/ollama" "$rigStubs/ollama.away"
rigChatA ; : > "$rigLog/order.calls"
rigRun /dev/null env RIG_OS=FreeBSD RIG_UID=0 "$rigTool" install chat-engine && rigRc=0 || rigRc=$?
rigAssert "install on FreeBSD asks pkg for ollama, and for no other chat package" "$rigRc $( grep -c -x 'pkg install -y ollama' "$rigLog/order.calls" ) $( grep -c -e 'llama-cpp' -e 'llama\.cpp' "$rigLog/order.calls" || : )" "0 1 0"
mv "$rigStubs/ollama.away" "$rigStubs/ollama"

echo "-- 16. the package's sh-scripts commands use the installed local AI --"
rigCommandFiles="$rigTmp/command-files"
rigCommandLog="$rigTmp/command.calls"
rigCommandStdin="$rigTmp/command.stdin"
mkdir -p "$rigCommandFiles/local-ai"
cat > "$rigCommandFiles/local-ai/mdci-local-ai" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >> "$RIG_CMD_LOG"
case "$1" in
	list) printf 'chat-a\n' ;;
	ask) cat > "$RIG_CMD_STDIN" ; printf '{"choices":[{"message":{"content":"answer for chat-a"}}]}\n' ;;
	transcribe) printf '{"text":"hello from speech"}\n' ;;
	check) printf 'local-ai: installed\n' ;;
	start|stop|restart|status) printf 'local-ai: %s %s\n' "$1" "${2:-}" ;;
	install|uninstall) printf 'local-ai: %s %s\n' "$1" "${2:-}" ;;
esac
EOF
chmod +x "$rigCommandFiles/local-ai/mdci-local-ai"
: > "$rigCommandLog" ; : > "$rigCommandStdin"
printf 'say hello\n' > "$rigTmp/prompt.txt"
: > "$rigTmp/prompt.wav"
rigAssert "the package declares its PascalCase sh-scripts commands" "$( grep -c -F 'custom-commands-path:sh-scripts' "$rigFeature/project.inf" )" "1"

rigRun /dev/null env MDCI_FILES_PATH="$rigCommandFiles" RIG_CMD_LOG="$rigCommandLog" RIG_CMD_STDIN="$rigCommandStdin" "$rigFeature/sh-scripts/LocalAiList.fn.sh" && rigRc=0 || rigRc=$?
rigAssert "LocalAiList prints the installed model list" "$rigRc $( cat "$rigTmp/out" ) $( cat "$rigCommandLog" )" "0 chat-a list"

rigRun "$rigTmp/prompt.txt" env MDCI_FILES_PATH="$rigCommandFiles" RIG_CMD_LOG="$rigCommandLog" RIG_CMD_STDIN="$rigCommandStdin" "$rigFeature/sh-scripts/LocalAiAsk.fn.sh" chat-a && rigRc=0 || rigRc=$?
rigAssert "LocalAiAsk takes the prompt on stdin and prints the answer" "$rigRc $( cat "$rigTmp/out" ) $( LC_ALL=C grep -c -F 'say hello' "$rigCommandLog" || : ) $( cat "$rigCommandStdin" )" "0 answer for chat-a 0 say hello"

rigRun /dev/null env MDCI_FILES_PATH="$rigCommandFiles" RIG_CMD_LOG="$rigCommandLog" RIG_CMD_STDIN="$rigCommandStdin" "$rigFeature/sh-scripts/LocalAiAsk.fn.sh" chat-a --from-file "$rigTmp/prompt.txt" && rigRc=0 || rigRc=$?
rigAssert "LocalAiAsk --from-file reads the prompt from the file" "$rigRc $( cat "$rigTmp/out" )" "0 answer for chat-a"

rigRun /dev/null env MDCI_FILES_PATH="$rigCommandFiles" RIG_CMD_LOG="$rigCommandLog" RIG_CMD_STDIN="$rigCommandStdin" "$rigFeature/sh-scripts/LocalAiAsk.fn.sh" chat-a --from-file "$rigTmp/prompt.txt" --json && rigRc=0 || rigRc=$?
rigAssert "LocalAiAsk --json leaves the server's object as it is" "$rigRc $( grep -c -F '"choices"' "$rigTmp/out" )" "0 1"

rigRun /dev/null env MDCI_FILES_PATH="$rigCommandFiles" RIG_CMD_LOG="$rigCommandLog" RIG_CMD_STDIN="$rigCommandStdin" "$rigFeature/sh-scripts/LocalAiTranscribe.fn.sh" "$rigTmp/prompt.wav" && rigRc=0 || rigRc=$?
rigAssert "LocalAiTranscribe sends the given file and prints the transcript" "$rigRc $( cat "$rigTmp/out" ) $( tail -n 1 "$rigCommandLog" )" "0 hello from speech transcribe $rigTmp/prompt.wav"

rigRun /dev/null env MDCI_FILES_PATH="$rigCommandFiles" RIG_CMD_LOG="$rigCommandLog" RIG_CMD_STDIN="$rigCommandStdin" "$rigFeature/sh-scripts/LocalAiCheck.fn.sh" --run && rigRc=0 || rigRc=$?
rigAssert "LocalAiCheck passes its check options to the installed model command" \
	"$rigRc $( sed -n 1p "$rigTmp/out" ) $( tail -n 1 "$rigCommandLog" )" "0 local-ai: installed check --run"

rigRun /dev/null env MDCI_FILES_PATH="$rigCommandFiles" RIG_CMD_LOG="$rigCommandLog" RIG_CMD_STDIN="$rigCommandStdin" "$rigFeature/sh-scripts/LocalAiService.fn.sh" status stt && rigRc=0 || rigRc=$?
rigAssert "LocalAiService passes a service action and part to the installed command" \
	"$rigRc $( sed -n 1p "$rigTmp/out" ) $( tail -n 1 "$rigCommandLog" )" "0 local-ai: status stt status stt"

: > "$rigCommandLog"
rigRun /dev/null env MDCI_FILES_PATH="$rigCommandFiles" RIG_CMD_LOG="$rigCommandLog" RIG_CMD_STDIN="$rigCommandStdin" "$rigFeature/sh-scripts/LocalAiService.fn.sh" restart nowhere && rigRc=0 || rigRc=$?
rigAssert "LocalAiService refuses an unknown part before calling the installed command" \
	"$rigRc $( grep -c '⛔ ERROR:' "$rigTmp/err" ) $( wc -l < "$rigCommandLog" | LC_ALL=C tr -d ' ' )" "1 1 0"

rigRun /dev/null env MDCI_FILES_PATH="$rigCommandFiles" RIG_CMD_LOG="$rigCommandLog" RIG_CMD_STDIN="$rigCommandStdin" "$rigFeature/sh-scripts/LocalAiInstall.fn.sh" chat-a && rigRc=0 || rigRc=$?
rigAssert "LocalAiInstall passes a part to the installed command" \
	"$rigRc $( sed -n 1p "$rigTmp/out" ) $( tail -n 1 "$rigCommandLog" )" "0 local-ai: install chat-a install chat-a"

rigRun /dev/null env MDCI_FILES_PATH="$rigCommandFiles" RIG_CMD_LOG="$rigCommandLog" RIG_CMD_STDIN="$rigCommandStdin" "$rigFeature/sh-scripts/LocalAiUninstall.fn.sh" chat-a && rigRc=0 || rigRc=$?
rigAssert "LocalAiUninstall passes a part to the installed command" \
	"$rigRc $( sed -n 1p "$rigTmp/out" ) $( tail -n 1 "$rigCommandLog" )" "0 local-ai: uninstall chat-a uninstall chat-a"

rigRun /dev/null env MDCI_FILES_PATH="$rigTmp/no-command" "$rigFeature/sh-scripts/LocalAiAsk.fn.sh" chat-a && rigRc=0 || rigRc=$?
rigAssert "a missing installed tool is one error line and exit 1" "$rigRc $( grep -c '⛔ ERROR:' "$rigTmp/err" )" "1 1"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ LOCAL AI CHECK PARSE FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'LOCAL_AI_CHECK_PARSE: OK (%d assertions, offline, rig tree only)\n' "$rigPasses"
