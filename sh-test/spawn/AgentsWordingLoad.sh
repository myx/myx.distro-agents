#!/usr/bin/env bash
## AgentsWordingLoad.sh -- the scenario folder a run reads: a folder as it stands, or the folder one scenario md expands into.
##   AgentsWordingLoad.sh <scenario path> <output root>
## Prints the folder to read. A path ending .md, or a folder whose <NAME>.md sits beside it, is expanded into
## <output root>/scenario. A folder beside the md must equal the expansion under diff -r, else exit 2 names the folder.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
loadRefuse(){ echo "⛔ ERROR: AgentsWordingLoad: $1" >&2 ; exit 2 ; }
[ $# -eq 2 ] || loadRefuse "a scenario path and an output root"
loadArg="$1" loadRoot="${2%/}"
[ -n "$loadArg" ] || loadRefuse "no scenario path"
[ -n "$loadRoot" ] || loadRefuse "no output root"
case "$loadArg" in
	*.md) loadMd="$loadArg" ; loadFolder="${loadArg%.md}" ;;
	*) loadFolder="$loadArg" ; loadMd="${loadArg%/}.md" ;;
esac
if [ ! -f "$loadMd" ] ; then
	case "$loadArg" in
		*.md) loadRefuse "no scenario md: $loadMd" ;;
	esac
	printf '%s\n' "$loadFolder"
	exit 0
fi
[ -d "$loadFolder" ] || loadFolder=""
loadOut="$loadRoot/scenario"
[ ! -e "$loadOut" ] || loadRefuse "the expansion folder is there already: $loadOut"
loadNew=1 ; [ ! -e "$loadRoot" ] || loadNew=0
mkdir -p "$loadOut" || loadRefuse "cannot make the expansion folder: $loadOut"
trap 'rm -rf -- "$loadOut" ; [ "$loadNew" = 0 ] || rmdir -- "$loadRoot" 2> /dev/null ; :' EXIT
loadDir="${BASH_SOURCE%/*}" ; [ "$loadDir" != "$BASH_SOURCE" ] || loadDir="."
OUT_DIR="$loadOut" LC_ALL=C awk -f "$loadDir/AgentsWordingMdExpand.awk" "$loadMd" > /dev/null || loadRefuse "the scenario md does not expand: $loadMd"
if [ -n "$loadFolder" ] ; then
	diff -r "$loadFolder" "$loadOut" >&2 || loadRefuse "the scenario md disagrees with the folder it stands beside: $loadFolder"
fi
trap - EXIT
printf '%s\n' "$loadOut"
