---
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
---
# Shell / AWK portability: the two standards, POSIX `sh` and bash 3.2

Read this whole before writing shell or awk, and hold every changed script against it in review. It is for a script that must run unmodified on Linux, FreeBSD and Darwin, whatever project it is for. [code-craft.md](code-craft.md) applies on top of it: this file gives the shell and awk forms of those rules, and the shell's own pitfalls.

Each rule has a name to cite, says what to do, and says what breaks otherwise. The sections are sorted by the damage a breach does, worst first, after the one that settles which standard a file is held to. A project's own names, paths and checks are in that project's document.

## Contents

- Two shell standards, and which one a file is held to
  - The bash 3.2 baseline, and what follows from it
  - Shell features and external tools are different constraints
  - Which language a piece of tooling is written in
- The call path in shell
- A status that is lost
- Sourcing, `return` and `exit`
- Quoting, heredocs and substitutions
- A scratch file is the most expensive name in a shell script
- A command that changes a disk refuses by default
- Tests, patterns and locale
- Tools that differ across the three platforms
- A probe that reports nothing
- Processes, locks and signals
- AWK mechanics that read as something else

## Two shell standards, and which one a file is held to

The three platforms produce two standards, and a file is held to exactly one. What the file requires settles which, before any code is written.

- `bash-file-is-bash-32`: a `bash` script is written to bash 3.2, the baseline across Darwin, FreeBSD and Linux. It uses that version's own features, and is not contorted into POSIX.
- `sh-file-has-no-bashism`: an `sh` script has no bash-ism at all, even one that works on Linux, because all three platforms' own `sh` must run it. Test it under `dash`, never under `bash --posix`, which still accepts `<<<`, `[[ ]]` and arrays.
- `darwin-sh-is-bash`: macOS `/bin/sh` is bash 3.2, so a test there proves nothing about POSIX behaviour. An include written with `done < <(...)` cannot be sourced under dash, so a dash check of one function cuts that function's text out and runs only that.
- `runner-settles-standard`: what executes a file settles its standard, not its shebang. A body embedded into a larger script, or passed as an argument to an interpreter, runs under whatever runs it, and its own first line is inert text. Read the mechanism that runs a file before deciding.
- `three-platforms-equal`: all three platforms are fully supported, in their current versions: the latest LTS Linux, the latest RELEASE FreeBSD, a modern Darwin. A test on one proves nothing about the other two. Write no shim for a version outside that set, and reject no clean construct because an old version lacked it.

### The bash 3.2 baseline, and what follows from it

- `baseline-not-a-ban-list`: the baseline is the rule, and the exclusions follow from it. Available: process substitution `<( )`, herestrings `<<<`, indexed arrays with `+=( )`, `[[ ]]`, `${var//x/y}`, `local`, `$'...'`. Excluded, as is everything bash 4 or later added: `mapfile`/`readarray`, associative arrays (`declare -A`), `${var^^}`/`${var,,}`, `declare -g`.
- `three-part-test`: availability is no reason to use a construct. It goes in only where the result is better on all three counts, and any one failing leaves the plain form standing:
  - **faster**: less CPU time and less total time, both. Fewer lines is evidence of neither.
  - **readable**: understood, and scanned by eye without stopping to decode.
  - **simpler**: a less elaborate solution to the problem, not only tidier code. A capture, a second capture from it and a file of the same rows is a three-stage answer to a one-stage problem, however clean each line reads.

### Shell features and external tools are different constraints

- `features-versus-tools`: the version floor grants the shell's own syntax. External utilities differ per platform, which rules out `grep -P` and in-place `sed -i`. Never write POSIX-only shell inside a bash script to satisfy a constraint that is really about `sed` and `grep`.

### Which language a piece of tooling is written in

- `tooling-language-order`: take the first that does the job well.
  - **bash 3.2+**, where bash is efficient for the task. A transform that forks a process per line is not, so it is awk.
  - **awk**, wherever possible over Python.
  - **Python**, only where awk won't do it or would be utterly inefficient. A JSON-shaped task tries `jq` first.
  - **Perl** is not used. Python is the chosen one of the two, and a switch needs proof that Perl is universally better, put to the human-owner.
- `tool-for-the-grown-file`: no choice adds a runtime dependency. Choose for the file the tool will grow into: edge cases, error handling, new options. The call site says why a later tool was needed.
- `no-language-conversion`: the order applies when a file is written, or when a task already changes it for its own reason. It is never a reason to convert working code. Working code is kept until it is clearly too slow or blocks needed work.

## The call path in shell

These forms matter most. A breach passes every test, and the system then runs thousands of times slower. The rules are in `code-craft.md`, "Each call runs only its own path" and "Loads and contracts".

The form to refuse, and the form that replaces it:

```
# bad: every turn parses the whole include and scans the whole registry
for wantedName in $wantedNames ; do
	. "$libRoot/Registry.include"
	grep -F -- "$wantedName" "$registryFile"
done

# good: one process, one pass, one lookup a name
awk 'NR == FNR { wantedNames[$0] ; next ; } $1 in wantedNames' "$wantedFile" "$registryFile"
```

- `guarded-load-form`: a call into another file loads it at the call, as `type Gate > /dev/null 2>&1 || . "<file>"`, in the calling function or before the statement in an operation body. `Gate` is the main function of a `*.decl.include`, named as the file with its dots and that ending left out: `Tools.BoardStates.decl.include` gives `ToolsBoardStates`. The guard never names another function of the file. `type` is a builtin, so the guard costs no fork, and the file parses once a process. An unguarded source parses the whole file on every call.
- `guard-ends-with-its-code`: the code a guarded load serves ends at the end of its function, or of its case arm (`;;`).
- `loud-load-form`: no `2> /dev/null` on a load, and no silent fallback after it: `|| :`, `|| true`, `|| return 0`, `|| exit 0`, `|| continue`. An explicit `|| return 1` is fine.
- `no-optional-call-form`: never `type F && F`, `if type F`, or `! type F > /dev/null 2>&1 || F` for a function the code depends on. Each turns a broken load into stale data while the checks stay green.
- `call-path-no-process`: a call path starts no subshell and no process per call: no `$( )`, no pipeline, no background job where a builtin does the work. `printf -v` fills a named variable. An array grows by `+=( "$x" )` in a loop fed by a redirection, never by a command substitution.
- `builtin-over-fork`: use parameter expansion (`${var%%pattern}`, `${var#pattern}`) and `$'...'` inline. Not a variable declared and then matched in `case`, and not a forked `printf`, `awk` or `head`.
- `read-field-with-builtin`: read a one-line file with `IFS= read -r v < f`, not `v="$( cat f )"`: the fork is the whole difference. `read` returns 1 at a missing file and at a last line with no newline, so it needs `|| :` where either is possible. Use `cat` only where the value can hold a newline.
- `whole-file-read-no-inner-redirect`: read a whole file — a value that holds newlines — with `x="$( < f )"`, the no-fork form of `cat`. An extra redirect inside the substitution, `x="$( < f 2>/dev/null )"`, leaves the redirection-only command emitting nothing, so `x` is empty, and it does not silence the missing-file error either: the input redirect is opened first. Put a needed redirect outside the substitution, or read a file that is guaranteed to exist.
- `insert-own-file-form`: the shell form of `insert-short-or-own-file`. Put its five questions to every awk program, heredoc body and JSON, XML or SQL text in a script. An apostrophe inside the text is question 1. A text that stays inline is written at its call and repeated at each site; the scan never reports copies of a program of ten lines or fewer. Any other awk program is a `.awk` file beside the include that calls it, run with `-f`, under `insert-file-is-a-real-file`. Running a program from its file costs no more than running it inline.
- `one-awk-pass`: a per-record transform is one awk pass, never a shell loop forking per line.
- `no-rescan-in-loop`: a membership test inside the loop that grows its collection is quadratic: `case "$seen" in *" $item "*)`, `grep -F -- "$item" "$list"`, `[ "$x" = "$item" ]`. So is `for x in $all ; do grep -F -- "$x" "$big" ; done`. Keep the index in an awk array, or read the set once. Bash 3.2 has no associative array.
- `one-operation-not-two`: two operations where one does are one too many: `shift` then `commandName=$1 ; shift`, where `commandName=$2 ; shift 2` consumes both.
- `comment-costs-a-lex`: the shell lexes a file's comments on every source. On bash 3.2 a comment line costs more than an executed `:` no-op. On a file sourced on every call the count is paid every time.

## A status that is lost

A failure that leaves status 0 makes every caller's check dead code.

- `abort-mode-is-set-e`: abort-on-first-failure is `set -e`. Work owed on the failing run belongs to a trap, under `trap-in-subshell`. An `rm` written after the failing command is unreachable on exactly the runs that needed it.
- `local-masks-status`: a declaring keyword reports its own status, so `local v="$( cmd )"` returns 0 when `cmd` fails, and `set -e` never sees it. A status that is tested is captured on a line of its own: `local v ; v="$( cmd )"`. Where nothing tests it, the declaration and its assignment stay one line.
- `local-has-a-value`: a local that is read is given a value where it is declared, `local v=""`, before any guarded read that may not set it. Under `set -u`, bash 5.3 stops on a declared but unset name, while bash 3.2 reads it as empty.
- `capture-status-with-or`: `cmd ; rc=$?` under `set -e` never reaches the assignment. `cmd || rc=$?` captures it.
- `carve-out-covers-the-body`: a function called as `if f`, `f || x`, `f && x`, `! f` or `while f` runs its whole body with `set -e` suspended. So does a `( … )` subshell on the left of `||`. Cleanup that depends on a later line being reached is then correct under one caller and broken under the next. The same holds for `f || status=$?`: a failing line inside `f` no longer aborts it, and `f` returns its last command's status.
- `return-status-explicitly`: a status a caller must see is returned explicitly, from the point that knows it failed. Never leave it to whatever the function runs last.
- `substitution-resets-status`: `$?` after a command substitution is the substitution's. Capture a status on a line of its own, before any substitution runs.
- `pipeline-status-is-last-stage`: `$?` after a pipeline is the last stage's, so `| tail`, `| head`, `| grep` or `| cat` appended to a command replaces its status. Redirect the command on its own and read `$?`. In bash the producer's status is `${PIPESTATUS[0]}`.
- `pipestatus-read-first`: `${PIPESTATUS[@]}` is replaced by the next command, even a plain `rc=$?`. Read it in the first command after the pipeline. It is bash-only: in an `sh` file it is a fatal `Bad substitution`, and `set -o pipefail` is refused the same way.
- `trailing-and-returns-failure`: a function ending in `[ … ] && cmd` returns 1 when the test is simply not met. Write the guard as the condition that must hold, with `||` carrying the deviation: `[ -z "$detail" ] || echo "$line" >&2`.
- `grep-empty-exits-one`: `grep` exits 1 when it finds nothing, which ends a `set -e` script at the empty case. Pass only that status: `{ grep … || [ $? -eq 1 ] ; }`, also where it feeds a pipe. Never `|| :`, which reads a bad pattern or an unreadable file as an empty match. `grep -c` exits 1 at zero too, so count with awk.
- `kill-wait-guarded`: in a `kill`/`wait` cleanup pair, each command takes `|| :`. A process already gone is the common case there, and the abort skips the work that follows.
- `failed-redirection-differs`: under `set -e`, a redirection that cannot be opened stops a simple command and a special builtin, and does not stop `{ … ; } < absent` or `while … done < absent`. Under dash a special builtin (`:`, `exec`, `.`) with a failed redirection ends the shell. Guard an optional read at the read: `{ … ; } 2>/dev/null < "$f" || :`.
- `early-consumer-breaks-pipe`: a consumer that stops early breaks the pipe its producer still writes into: `… | awk '… exit …'`, `… | head -1`. The pipeline reads 0, and under `set -e -o pipefail` the run ends. Fix the consumer: `sed -n 1p` for `head -1`, and `inFM = 0 ; next` for an awk `exit`.
- `partial-result-same-status`: a call that failed one leg returns non-zero with its partial answer on stdout, and `set -e` discards a captured stdout with the substitution. Read stderr for the call's own partial marker.
- `param-guard-exit-differs`: `${VAR:?text}` prints `VAR: text`, and exits 1 under bash and 2 under dash. A message that must start with its own marker uses an explicit test: `[ -n "${V:-}" ] || { echo … >&2 ; exit 1 ; }`.
- `severity-is-the-rule-where-it-runs`: a failed command's severity is settled by the shell rule where it runs, not by its exit status. Name four facts before calling a failure fatal. They are `set -e` or not, `&&` or `;`, foreground or background, and what the next line does with the status. A backgrounded `&&` list under `set -e` is exempt, and a bare `wait` returns 0 whatever its children did.

## Sourcing, `return` and `exit`

- `sourced-file-returns`: `exit` in a sourced include kills the caller's process. A sourced file reports failure with `return`. Converting one to the other is half a change: add propagation at every sourcer in the same change.
- `sourcer-tests-the-status`: a root-level `return` in an include propagates one level, to the status of the `.` command, and is lost unless the sourcer tests it. A sourcer that follows `.` with an unconditional `return 0` or `shift` discards the verdict. In `. file | consumer`, `$?` is the consumer's.
- `return-in-executed-script`: `return` at the top level of an executed script is an error, and execution continues with status 0. Verify that a file is only ever sourced.
- `unparsable-include-differs`: sourcing a file that does not parse returns 1 to a bash caller, which carries on. Under dash the caller itself exits 2. Where a caller must survive, run the include's parse check first, under the standard it is held to.
- `set-plus-e-escapes`: `set +e` before a return escapes to the caller. That makes a cold-start failure survivable for a `set -e` caller, and it also stops later failures aborting. Removing it re-breaks cold start unless the call gains `|| :`.
- `include-with-local-and-args`: an include that uses `local` and reads `$@` is sourced inside `( set -- <its words> ; . <include> )`, from within a function. At the top level `local` fails, the name stays empty, and the status is 0.
- `dollar-one-is-the-functions`: `$1` inside a function is the function's own first argument. Pass a caller's value in explicitly.
- `case-dollar-zero-in-include`: a `case "$0"` guard in a sourced include reads the caller's `$0`, and its default arm with `exit` ends the caller. Enumerate the modes that reach such a guard, sourced and executed, before writing a hard exit there.
- `dotted-function-name`: a function name containing a dot runs on bash and stops dash wherever the definition sits, even in an untaken branch.
- `nested-shell-has-no-functions`: a nested `bash -c` carries none of the calling shell's functions. A probe run that way measures the absence of its own harness.

## Quoting, heredocs and substitutions

- `capture-waits-on-the-pipe`: `x="$( cmd )"` returns when the pipe has no writers left, not when `cmd` exits. One background child left holding the pipe hangs the caller for that child's lifetime, and a server with it. Never run a caller-supplied or arbitrary command through `$( )`, process substitution or a coprocess. Redirect its output to a file, background it directly so `$!` is the real pid, and `wait "$pid"`. Where the caller controls the command text, `( exec >&- ; cmd ) &` closes the inherited descriptor.
- `one-layer-parses`: text inside a quoting construct is parsed by exactly one layer. Name that layer before escaping anything. A single-quoted literal ends at the first apostrophe inside it. A quoted heredoc (`<<'EOF'`) expands nothing, so `'"'"'` reaches the inner program literally.
- `no-apostrophe-in-single-quotes`: inside a single-quoted string, an apostrophe in text is written ’ (U+2019), never ASCII. The ASCII one closes the string, and the rest of the line runs as shell. The same holds for a `${X:?…}` message, where one ASCII apostrophe stops the file parsing, or lets a later guard never fire.
- `prose-needs-no-escape`: prose that must live inside a shell literal is written to need no escape: `the X this team owns`, not `the team's own X`.
- `heredoc-in-substitution-rescanned`: on bash, the body of a quoted heredoc inside `$( … )` or `<( … )` is re-scanned, and one unbalanced quote, `(`, `$(` or backtick stops the file parsing. Read the heredoc into a variable instead: `IFS= read -r -d '' x <<'EOF'`, guarded with `|| :` under `set -e`, since it returns 1.
- `comment-quote-in-substitution`: a quote mark in a comment inside `$( )` or `<( )` is read as an open quote when the substitution runs. `bash -n` passes it and the operation fails. Write the comment with no quote mark, or above the substitution.
- `case-arm-in-substitution`: a `case` arm inside a double-quoted `$( … )` closes the substitution at its own `)` on bash 3.2. Parenthesise the arms: `(a)`. `bash -n` returns 0 on the quoted forms, so it is no instrument there.
- `heredoc-delimiter-in-body`: a heredoc body that carries the delimiter line ends the block, and the line after it runs. Content that is not trusted takes an unguessable delimiter.
- `heredoc-two-shapes`: a heredoc is either a body at column one, in a file whose content is that body, or simple enough to be a `printf`, and then it is a `printf`. An indented heredoc depends on whitespace no diff shows. A heredoc already in use across the sibling packages is the family's own form.
- `no-data-in-printf-format`: caller text never lands in a `printf` format string. Always `printf '%s\n' "$msg"`.
- `value-into-shell-text-is-q`: a value written into shell text that is run later (an `export` line, a generated script, an `eval`) is written with `printf '%q'`, never between quote marks in the format. Between quote marks the value loses its own quotes, and a `$` or a backtick in it runs. A reader of such text evaluates it, and never strips the quotes by hand.
- `brace-before-non-ascii`: an unbraced `$var` abutting a non-ASCII character loses the value and eats a byte under a UTF-8 locale. Write `"${v}──"`.
- `quote-dirname-and-chain`: an unquoted `$( dirname "$0" )` word-splits on a path holding a space, and a `;` lets the next command run after the `cd` failed. Quote the substitution and chain with `&&`.
- `control-character-inline`: a control character is written `$'\n'` inline. A literal one inside a quoted string or heredoc is corrupted by any reindent. `$(...)` strips trailing newlines, so it can never hold "just a newline".
- `protocol-on-stdout`: where stdout carries a protocol, every diagnostic goes to stderr, and each emitted string stays one physical line.
- `assignment-value-is-text`: a value read out of a shell assignment is read as text, so an expansion inside it is not a value. Stripping a `NAME=` prefix and splitting on punctuation turns `${NAME:-a b}` into `NAME a b`. Read the assignment as shell, or read the file's own documented declaration. Never split the raw right-hand side.

## A scratch file is the most expensive name in a shell script

- `variable-not-file-form`: a value that fits in a variable goes in a variable. A file costs a path to construct, a `mkdir -p`, a creation-failure branch, an EXIT trap and an `rm -f` on every return path. Where no file is earned, `<<<` carries the data. On bash 3.2 a here-string is a small real file the shell writes and unlinks itself, outside `TMPDIR`, so it is cheap and not free.
- `two-reasons-earn-a-file`: only two things earn a file.
  - A real file another process must open. A credential is not that: `curl -H @-` reads the header from stdin.
  - A whole document buffered before any of it is emitted, with every byte written inside the redirect.
- `one-dataset-once`: one dataset is materialised once. A capture, a second capture from it and a file of the same rows are three copies of one pipeline's output.
- `no-system-temp`: nothing is written to the system temp folder, and no path under `/tmp` is written by hand. A scratch path sits under the project's own temp folder or the run's own folder. A fixed directory plus a chosen name collides between concurrent runs, survives a crash as litter, and is reachable by every user of the host.
- `temp-beside-target`: a file that replaces another is created beside it with `mktemp "$target.XXXXXX"` and renamed over it, so the rename is atomic on one filesystem. `mktemp` always takes an explicit path template: on Darwin a bare call, `-t` and `-d -t` ignore `TMPDIR`.
- `no-pid-in-temp-name`: `$$` names the process, not the call. Every subshell of one shell shares it, and `BASHPID` is absent on bash 3.2. Build a unique name with `mktemp`, never from `$$`. A file that lives only as long as its own process, in work that runs once at a time, may use `$$`: a named pipe is one.
- `no-temp-form-conversion`: an existing temp-file form is never converted into another. A new site takes the form its own file already carries.
- `trap-in-subshell`: an EXIT trap set inside a function is the process's: it replaces the caller's, fires at process exit, and `trap - EXIT` clears the caller's too. Inside a `( … )` subshell it is sound: `( tmp=$(mktemp "<target>.XXXXXX") ; trap 'rm -f -- "$tmp"' EXIT ; … ; mv "$tmp" "<target>" )`.
- `trap-names-no-local`: a subshell's EXIT trap never names a function local. Where the call runs from a string (`eval`, `bash -c`) and the subshell ends by `exit` or a `set -e` abort, bash 3.2 drops the locals before the trap runs. Bake the value in when the trap is set: `trap "rmdir $( printf '%q' "$lockDir" ) 2>/dev/null || true" EXIT`.
- `process-substitution-has-no-status`: `while IFS= read -r line ; do … ; done < <( … )` needs no file, no trap and no cleanup, and gives no producer status. A producer status that must be tested needs a real pipeline, whose loop body runs in a subshell and keeps nothing it sets.
- `mv-carries-the-temp-mode`: `mv -f` carries the temp file's mode onto the target, so a 0644 temp widens a 0600 file. Create the temp under `( umask 077 && … > "$tmp" )`, or `chmod` the temp, never the target. `cat new > target` keeps the inode, mode and owner.
- `mv-n-follows-links`: `mv -n` onto a dangling symlink overwrites it. Where a name must not be clobbered, create it with `ln -s`, which fails on an existing name.

## A command that changes a disk refuses by default

- `allow-list-dispatch`: a dispatch arm that tests one flag and then falls through runs its work on any other argument. The allow-list form tests the go flag positively and shifts it before dispatch. The arm without the flag prints the syntax and exits 1. It calls nothing.
- `help-shows-the-go-flag`: a help line that shows a device-selector call without the go flag invites that fall-through.

## Tests, patterns and locale

- `locale-pin-only-where-it-decides`: `LC_ALL=C` is written only where bytes are what is wanted and the locale changes the result: a pattern holding a byte above 127, or an awk that classifies or counts bytes. A pattern of ASCII literals and classes such as `[[:space:]]` needs none, and `LC_ALL=C awk '/^source[[:space:]]+root/'` is noise. A prefix on a command never reaches a shell builtin (`[[ =~ ]]`, `case`, `${#x}`, a glob).
- `ranges-are-exact-by-entry`: every entry point of the tooling sets C collation as its first statement: `[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE`. A range is then exact in every locale, `[A-Z]` holds capitals only, and text keeps its characters. Write ranges: `[A-Za-z0-9._-]`, `[A-Z0-9]`, `[0-9]`. Never spell out an alphabet or the digits. Without that statement a letter range under UTF-8 takes in the other case and accented letters, so a script that is its own entry carries it too.
- `one-result-in-every-locale`: code gives the same result from a UTF-8 terminal and from a process started with no locale. Test it under both. Code that is right under only one of them is wrong.
- `high-bytes-only-under-c`: a byte above 127 in a pattern, as a literal or as a range such as `\200-\377`, is matched only under `LC_ALL=C`, set as `local LC_ALL=C` in the function that matches. Under UTF-8 the regex library rejects it as an illegal byte sequence. A class such as `[[:alpha:]]` is no substitute: under `C` it refuses every letter outside ASCII.
- `no-locale-means-c`: a process started with no `LANG` and no `LC_ALL` runs under `C`, whatever the host's terminals use. There a character class matches ASCII only, and `${#text}` counts bytes, not characters.
- `bad-pattern-is-not-a-miss`: `[[ $v =~ $pattern ]]` returns 2 when the pattern cannot compile, and 1 when it does not match. `|| return 1` reads both as "does not match", so every value is then refused as invalid, with the cause printed once and lost. Test for status 2 on its own and fail loudly.
- `whitelist-is-a-complement`: a `case` glob states what a value starts with, so `ABC123*` admits any tail. Write a whitelist as the complement it must not contain, `*[!A-Za-z0-9._+-]*`, with the length as a separate test. Arm order decides the rest. Where `grep` is already in the pipeline, `^[A-Za-z0-9]+$` asks the same question.
- `glob-order-is-collation`: a glob's order follows the collation. Under `ranges-are-exact-by-entry` it is byte order on every host. Where the order decides who is served first, say in a comment that the order is the contract.
- `no-test-with-o-or-a`: past four operands `[ … ]` has no specified behaviour, and the shells disagree on where it breaks. The trigger is the shape of the word list, not a fixed set of values. The message differs: bash prints `too many arguments`, dash prints `unexpected operator` or `closing paren expected`. `[ A ] || [ B ]` is two well-specified three-operand tests. Write the `||` form wherever `-o` or `-a` would join two tests, rather than judging each value.
- `single-equals-in-test`: `dash` rejects `==` inside `[` by printing an error and taking the false branch. Write `=`.
- `no-match-on-human-output`: a tool's human-readable output is translated, and reworded between releases. Compare machine-readable state: `git rev-parse HEAD` before and after, or a tool's own `--porcelain` output. `LC_ALL=C` is a patch, not the fix.
- `whole-token-membership`: `grep -w` treats a hyphen as a word boundary. For membership in a space-delimited list use `case " $list " in *" $word "*)`, which forks nothing.
- `identity-needs-x-and-f`: whether a line is the same line is `grep -xF`. `grep -F` answers only whether it occurs.
- `trim-against-real-names`: `${ITEM%.*}` strips after the last dot, and mangles a name holding a dot that is not the suffix. Check a trim against the real names first.
- `comment-marker-at-line-start`: a comment marker is tested at the start of the line. A substring match on the marker counts every line that carries the same characters inside a URL.
- `glob-has-no-brace-quantifier`: a `case` pattern and a `find -name` pattern are globs, not regexes, so a brace quantifier matches nothing. `case "$name" in *-[0-9]{8}T-*)` matches nothing, and `find -name '*-[0-9]{8}T-*'` finds nothing. Both exit 0 and print no error, so the empty result reads as a finding. Enumerate the classes: `*[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]T-*`. In `case`, a quoted pattern also matches nothing, classes included, so quote the variable and never the pattern. In `find -name`, the pattern must be quoted. `[[ =~ ]]` and `grep -E` are regex layers and take the brace.

## Tools that differ across the three platforms

- `base-install-only`: assume only a bare base install. No `sed -i` without a backup suffix, no `ls --color`, no `readlink -f` on Darwin. Where BSD and GNU flags diverge, write the POSIX-common subset, or split into per-platform files.
- `sed-alternation-is-e`: `\|` is a GNU extension, and BSD `sed` reads it as a literal `|`, matching nothing with exit 0. Use `sed -E` or awk.
- `sed-word-boundary`: `\b` is a GNU extension, and BSD `sed` reads it as a literal `b`. `[[:<:]]` is BSD-only. Use `sed -E` with a captured boundary: `s/(^|[^[:alnum:]_])name\[/\1other[/g`.
- `grep-tab-is-space-class`: BSD `grep` reads `\t` inside a bracket expression as a backslash and a `t`. Use `[[:space:]]`.
- `grep-r-skips-symlinks`: BSD `grep -r` does not descend into a symlinked directory. For a tree that may hold symlinks use `find -L <root> -type f -exec grep … {} +`.
- `find-exec-is-no-shell`: a `VAR=value` prefix on `find -exec` is taken as the program to run. Export the variable, or use an explicit `sh -c`.
- `high-fd-is-no-path`: only `/dev/fd/0`, `/dev/fd/1` and `/dev/fd/2` are paths on all three platforms. Never hand a higher descriptor to a tool as a path. Guard it: `if [ -r /dev/fd/3 ]; then . /dev/fd/3; else eval "$(cat <&3)"; fi`.
- `seq-counts-down`: BSD `seq 0 -1` prints `0` and `-1`, where GNU prints nothing. Guard on `n > 0` before the call.
- `xargs-i-long-paths`: on macOS `xargs -I` fails past roughly 240 bytes, drops the rest of the rows, and the pipeline exits 0.
- `curl-headers-end-cr`: header lines from `curl -D` end in CR LF, so an awk `$2` is `429\r`. Strip the `\r` before comparing.

## A probe that reports nothing

- `positive-control-first`: a "nothing found" is evidence of absence only after the same command shape found a known positive. The control is an instance of the exact class the pattern names, variants included.
- `read-the-filters-status`: a filter that rejected its own arguments prints the same nothing as one that found nothing. Read the matching command's own status, through `${PIPESTATUS[*]}` in a pipeline, before its empty output means anything.
- `parse-before-text-check`: a check that matches text reports clean over a file that cannot parse. Run `sh -n` or `bash -n`, under the file's own standard, in front of any text-level check. Pass the file as an operand: `bash -n -c file.sh` parses the filename.
- `search-the-variable-not-the-path`: a path built in a variable matches no literal-string search. Search for the operation and the variable.
- `counts-have-scopes`: two counts in one output can have two scopes. Establish each before comparing them. Where a work marker is gated and the gate is off, the report is "not observable", never zero.
- `fast-return-is-no-connect`: a probe whose name does not resolve returns at once. Print the resolved address, and read `getaddrinfo` on stderr before reading the time as a result.
- `count-bounded-by-next-heading`: a count over a document section is bounded by that section's next heading. A fixed window from a heading holds the section plus whatever follows it, whenever the section is shorter than the window. The neighbour's lines then enter the count as the section's own. Bound each range by the next heading, in the same pass that reads the headings. Give the range in the sentence carrying the number.
- `control-baseline-fixed-first`: a control measures a baseline that is fixed before the probes begin, and never between them. A baseline set before the first probe, and left alone after, is the only one the probes share. A baseline taken from a first render is not a baseline.

## Processes, locks and signals

- `lock-is-mkdir`: `mkdir` is the portable mutex: atomic everywhere, where `flock` is not on a bare FreeBSD or Darwin. Bound the wait, reclaim a dead holder's directory, and say so on stderr. A retry with no ceiling is a hang.
- `lock-expiry-is-defined`: a lock bound says what happens on expiry: proceed with the write, or drop that one unit of work. Never exit the process.
- `fork-stays-outside-lock`: a fork placed before a lock stays before it. Inside the critical section it lengthens every hold.
- `spin-counter-must-not-reset`: a spin loop whose counter resets after each sleep is unbounded.
- `guard-script-fails-closed`: a guard script decides from shell builtins alone, and treats unparsed input as denial. An external binary in the decision path turns its absence into a permit: empty output and exit 0.
- `argv-through-env`: build a dynamic argv without `eval`: append `NAME=value` tokens with `set -- "$@" "NAME=value"`, then the binary's absolute path and its arguments, and run `env "$@"`.
- `hand-rolled-timeout`: background the target directly, so `$!` is the real pid. A watcher polls `kill -0`, then sends TERM, then KILL. `wait` on the real pid. A grandchild the target forks may outlive it.
- `kill-the-group-while-its-leader-lives`: under `set -m`, `kill -- -$!` on a pipeline reaches the whole job, only while the leader is still the process that was started. After that, signal what is left one pid at a time. A kept pid is never signalled by its bare number alone, since pids come round.
- `terminated-notice`: the "Terminated: 15" notice prints when bash reaps the job. Wrap the whole kill-sleep-kill-wait block in `{ … } 2>/dev/null`.

## AWK mechanics that read as something else

- `awk-semicolon-before-brace`: put `;` before a closing `}` that shares a line with a statement: `{ f = x; print v > f; close(f); }`. Some awks reject the other form as a parse error, and the dev box does not. The fleet's awk is the floor for every awk program, as bash 3.2 is for shell. A JSON string inside a `printf`, and a brace inside a quoted payload, are not awk programs and are never "fixed".
- `awk-no-builtin-names`: `close`, `index`, `length`, `split`, `sub` and `system` are built-ins. A parameter named after one is a parse error that points at an unrelated construct. A two-word name cannot collide.
- `awk-rs-nul-is-paragraph-mode`: `RS='\0'` becomes the empty string, which is paragraph mode: it strips newlines and skips leading blank lines. To read a whole file, rejoin the records under the default `RS`.
- `awk-trailing-newline-unknown`: awk cannot see whether its input ended with a newline. Pick the join by what the consumer needs, and say which in the program's header.
- `awk-has-no-syntax-check`: `awk -f prog.awk </dev/null` executes the program. Exit 2 covers a syntax error, a runtime error and a usage guard alike. Match stderr for `syntax error`.
- `awk-environ-not-v`: `-v` decodes backslashes and fails on a newline. Pass any such value through the environment and read `ENVIRON["NAME"]`.
- `awk-undefined-function-fails-late`: calling an undefined function is a fatal exit 2 at call time, not at load. An awk library shared through `-f` cannot be layered onto an older consumer. Carry shared behaviour in a guarded rule instead.
- `awk-pin-locale`: pin `LC_ALL=C` for any awk that classifies or emits bytes. Without it the implementations disagree on `[[:cntrl:]]`, and one-true-awk aborts on a byte that is not valid UTF-8. An awk string cannot hold NUL.
- `awk-no-quoting-with-gsub`: never build shell quoting with `gsub`. Split on `'` and join the parts with `"'\\''"` by concatenation.
- `awk-separator-in-one-statement`: write a list append as one statement, `acc = acc ( acc != "" ? "," : "" ) item`. A separator in its own statement needs its guard twice.
- `awk-fs-one-char-literal`: a one-character `FS` is literal, and a longer one is a regular expression. Bracket or escape a metacharacter: `-F'[|]'`.
- `awk-annotation-first`: an annotation printed after a free-text field lands on the record's last physical line. Print it first.
- `awk-nr-is-cumulative`: `NR` runs on across input files. A probe keyed on it attributes lines to the wrong file.
