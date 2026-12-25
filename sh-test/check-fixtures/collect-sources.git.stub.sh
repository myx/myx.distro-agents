#!/usr/bin/env bash
## Offline stand-in for git, for the collection check's commit scene: no repository exists and no tree is written. It answers
## the asks of the team-data commit for a pass: the repository root is the folder asked about (-C), no path is tracked or ignored,
## an add stages its paths, the staged names are listed, and a commit logs its subject and its paths and clears the stage.
## Logs to $FIX_DIR/git.log as `commit<TAB><subject>` and `commit-path<TAB><path>`; any other ask is logged as `OTHER <words>`
## and answers nothing, so the check can count that none was made. Test fixture only.
set +e
stubDir="."
while [ "$#" -gt 0 ] ; do
	case "$1" in
		-C) stubDir="$2" ; shift 2 ;;
		-c) shift 2 ;;
		*) break ;;
	esac
done
case "${1:-}" in
	rev-parse) cd "$stubDir" && pwd -P ;;
	ls-files|ls-tree) ;;
	check-ignore) cat > /dev/null ;;
	add)
		while IFS= read -r -d '' stubPath ; do
			printf '%s\n' "${stubPath#"$stubDir/"}" >> "$FIX_DIR/git.staged"
		done
	;;
	diff) cat "$FIX_DIR/git.staged" 2> /dev/null ;;
	commit)
		stubSubject=""
		shift
		while [ "$#" -gt 0 ] ; do
			case "$1" in
				-m) stubSubject="$2" ; shift 2 ;;
				*) shift ;;
			esac
		done
		printf 'commit\t%s\n' "$stubSubject" >> "$FIX_DIR/git.log"
		while IFS= read -r -d '' stubPath ; do
			printf 'commit-path\t%s\n' "$stubPath" >> "$FIX_DIR/git.log"
		done
		: > "$FIX_DIR/git.staged"
	;;
	*) printf 'OTHER %s\n' "$*" >> "$FIX_DIR/git.log" ;;
esac
exit 0
