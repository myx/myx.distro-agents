#!/usr/bin/env bash
## AgentsGitGuardScopeDescriptionsCheck -- the three guard descriptions state the guard's full scope, in sentences of 25 words or fewer.
## Held, in the MAGIC.md entries `git-write-guard` and `harness-git-guard` and the leading `##` header block of
## sh-lib/common/AgentsTools.GitWrite.decl.include:
##   1. each of the three descriptions states all four statements of epic S7, and the two statements its Settled line adds:
##      the guard judges only a git that writes over live source;
##      it judges no read-only git;
##      it judges no git that writes outside a source tree;
##      such a write outside a source tree needs the caller's Write and git permission;
##      a git that writes into a session scratchpad works with no extra step;
##      a read-only git works over a source tree;
##   2. every sentence of the two MAGIC.md entries, and every sentence of the include header's SCOPE paragraph,
##      is 25 words or fewer (output-style floor clause 3; words are whitespace-separated fields; a colon-led enumeration is one sentence);
##   3. the lane's no-regress facts stand: in git-write-guard, `execute`, the ad-hoc scripts, a tooling operation never
##      judged, MDAT_GIT_SOURCE_ROOTS, AgentsBashGitWriteGuardCheck and AgentsGuardToolingPassCheck; in harness-git-guard,
##      the first sentence about the guard `git` first on PATH and the pointer to AgentsTools.GitWrite.decl.include;
##      in the header, "Held by sh-test/harness/AgentsBashGitWriteGuardCheck.test.sh." and the function list lines.
## Usage: AgentsGitGuardScopeDescriptionsCheck.test.sh [<package root>]   (default: $MDLT_ORIGIN/myx/myx.distro-agents)
## Red: on the live text the six statements are absent from all three descriptions, and four measured sentences run
## over 25 words (git-write-guard: 28 and 44; SCOPE paragraph: 32 and 34).
## Offline: reads the two texts under the root; no network, no store, no tooling state.
## Guards: MAGIC.md sh-lib/common/AgentsTools.GitWrite.decl.include
set -u
rigRoot="${1:-}"
[ -n "$rigRoot" ] || rigRoot="${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}/myx/myx.distro-agents"
rigMagic="$rigRoot/MAGIC.md"
rigInclude="$rigRoot/sh-lib/common/AgentsTools.GitWrite.decl.include"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigMagic" ] || rigRefuse "no MAGIC.md under the root: $rigMagic"
[ -f "$rigInclude" ] || rigRefuse "no AgentsTools.GitWrite.decl.include under the root: $rigInclude"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

## The text of one MAGIC.md bullet, its `- `<name>`: ` prefix cut off; fails unless the name heads exactly one line.
rigBullet(){ ## bullet name
	LC_ALL=C awk -v bulletName="$1" '
		BEGIN { wantPrefix = "- `" bulletName "`: " ; }
		index($0, wantPrefix) == 1 { seenCount++ ; print substr($0, length(wantPrefix) + 1) ; }
		END { if (seenCount != 1) exit 1 ; }' "$rigMagic"
}

## Sentences of a text over 25 words, each as "<count>|<sentence>", one a line; "within" when one or more sentences
## came back and all are 25 words or fewer, and "zero sentences came back" when none did.
rigOverCap(){ ## text
	local rigCapOut rigCapStatus
	rigCapOut="$( printf '%s\n' "$1" | awk '
		{ lineText = $0 ; gsub(/\r/, "", lineText) ; allText = allText (allText == "" ? "" : " ") lineText ; }
		END {
			sentenceCount = split(allText, sentenceParts, /\.([ \t]+|$)/)
			for (sentenceIndex = 1 ; sentenceIndex <= sentenceCount ; sentenceIndex++) {
				sentenceText = sentenceParts[sentenceIndex] ; gsub(/^[ \t]+/, "", sentenceText) ; gsub(/[ \t]+$/, "", sentenceText) ; if (sentenceText == "") continue
				sentenceSeen++ ; sentenceWords = split(sentenceText, wordParts, /[ \t]+/)
				if (sentenceWords > 25) overRows = overRows sentenceWords "|" sentenceText "\n"
			}
			printf "%s", (sentenceSeen == 0 ? "zero sentences came back\n" : (overRows == "" ? "within\n" : overRows))
		}' )" ; rigCapStatus=$?
	[ "$rigCapStatus" -eq 0 ] || return "$rigCapStatus"
	printf '%s' "$rigCapOut"
}

## `yes` when the text carries the needle, its lines joined by one space and the letters' case ignored; `no` otherwise.
rigHasText(){
	if printf '%s\n' "$1" | LC_ALL=C awk -v needleText="$( printf '%s' "$2" | LC_ALL=C tr 'A-Z' 'a-z' )" '
		{ lineText = $0 ; gsub(/\r/, "", lineText) ; allText = allText (allText == "" ? "" : " ") lineText ; }
		END { exit(index(tolower(allText), needleText) ? 0 : 1) ; }' ; then
		printf yes
	else
		printf no
	fi
}

rigGwg="$( rigBullet git-write-guard )" || rigRefuse "MAGIC.md has no single git-write-guard bullet"
rigHgg="$( rigBullet harness-git-guard )" || rigRefuse "MAGIC.md has no single harness-git-guard bullet"
rigHdr="$( awk '
	headerStarted && /^##/ { headerLine = $0 ; sub(/^## ?/, "", headerLine) ; print headerLine ; next ; }
	headerStarted { exit ; }
	/^##/ { headerLine = $0 ; sub(/^## ?/, "", headerLine) ; print headerLine ; headerStarted = 1 ; }' "$rigInclude" )"
[ -n "$rigHdr" ] || rigRefuse "the include has no ## header block"
rigScopeText="$( printf '%s\n' "$rigHdr" | awk '/^SCOPE:/ { inScope = 1 ; } inScope && $0 == "" { exit ; } inScope { print ; }' )"
[ -n "$rigScopeText" ] || rigRefuse "the include header has no SCOPE paragraph"

echo "-- 1. the six statements of epic S7, in each of the three descriptions --"
for rigWhich in git-write-guard harness-git-guard header ; do
	case "$rigWhich" in
		git-write-guard) rigText="$rigGwg" ; rigLabel="git-write-guard" ;;
		harness-git-guard) rigText="$rigHgg" ; rigLabel="harness-git-guard" ;;
		*) rigText="$rigHdr" ; rigLabel="header" ;;
	esac
	rigAssert "$rigLabel: states \"only a git that writes over live source\"" "$( rigHasText "$rigText" 'only a git that writes over live source' )" yes
	rigAssert "$rigLabel: states \"judges no read-only git\"" "$( rigHasText "$rigText" 'judges no read-only git' )" yes
	rigAssert "$rigLabel: states \"no git that writes outside a source tree\"" "$( rigHasText "$rigText" 'no git that writes outside a source tree' )" yes
	rigAssert "$rigLabel: states \"needs the caller's Write and git permission\"" "$( rigHasText "$rigText" "needs the caller's Write and git permission" )" yes
	rigAssert "$rigLabel: states \"writes into a session scratchpad works with no extra step\"" "$( rigHasText "$rigText" 'writes into a session scratchpad works with no extra step' )" yes
	rigAssert "$rigLabel: states \"a read-only git works over a source tree\"" "$( rigHasText "$rigText" 'a read-only git works over a source tree' )" yes
done

echo "-- 2. every measured sentence is 25 words or fewer --"
rigCapOut="$( rigOverCap "$rigGwg" )" || rigRefuse "git-write-guard: the sentence pass failed"
rigAssert "git-write-guard: at least one sentence measured, every sentence 25 words or fewer" "$rigCapOut" within
rigCapOut="$( rigOverCap "$rigHgg" )" || rigRefuse "harness-git-guard: the sentence pass failed"
rigAssert "harness-git-guard: at least one sentence measured, every sentence 25 words or fewer" "$rigCapOut" within
rigCapOut="$( rigOverCap "$rigScopeText" )" || rigRefuse "header SCOPE paragraph: the sentence pass failed"
rigAssert "header SCOPE paragraph: at least one sentence measured, every sentence 25 words or fewer" "$rigCapOut" within

echo "-- 3. the lane's no-regress facts stand --"
rigAssert "git-write-guard names execute" "$( rigHasText "$rigGwg" 'execute' )" yes
rigAssert "git-write-guard names the ad-hoc scripts" "$( rigHasText "$rigGwg" 'ad-hoc scripts' )" yes
rigAssert "git-write-guard says it never judges a tooling operation" "$( rigHasText "$rigGwg" 'never judges a tooling operation' )" yes
rigAssert "git-write-guard names MDAT_GIT_SOURCE_ROOTS" "$( rigHasText "$rigGwg" 'MDAT_GIT_SOURCE_ROOTS' )" yes
rigAssert "git-write-guard names AgentsBashGitWriteGuardCheck" "$( rigHasText "$rigGwg" 'AgentsBashGitWriteGuardCheck' )" yes
rigAssert "git-write-guard names AgentsGuardToolingPassCheck" "$( rigHasText "$rigGwg" 'AgentsGuardToolingPassCheck' )" yes
case "$rigHgg" in 'A guard `git` stands first on PATH'*) rigGotFirst=yes ;; *) rigGotFirst=no ;; esac
rigAssert "harness-git-guard opens with the guard git first on PATH" "$rigGotFirst" yes
rigAssert "harness-git-guard points to AgentsTools.GitWrite.decl.include" "$( rigHasText "$rigHgg" 'AgentsTools.GitWrite.decl.include' )" yes
rigAssert "header carries the Held-by sentence" "$( rigHasText "$rigHdr" 'Held by sh-test/harness/AgentsBashGitWriteGuardCheck.test.sh.' )" yes
rigMissing=""
for rigName in AgentsToolsGitWrite AgentsToolsGitSourceRoots AgentsToolsGitTreeIsSource AgentsToolsGitArgs \
	AgentsToolsGitCloneLands AgentsToolsGitPushLands AgentsToolsGitWriteSeek AgentsToolsGitWriteMessage \
	AgentsToolsGitWriteRefused AgentsToolsGitWriteStop AgentsToolsGitGuard AgentsToolsGitGuardMake ; do
	case "$rigHdr" in *"$rigName"*) ;; *) rigMissing="$rigMissing $rigName" ;; esac
done
rigAssert "header keeps the function list lines" "${rigMissing# }" ""

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ GIT GUARD SCOPE DESCRIPTIONS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	exit 1
fi
printf 'GIT_GUARD_SCOPE_DESCRIPTIONS: OK (%d assertions, offline)\n' "$rigPassCount"
