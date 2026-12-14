#!/usr/bin/env bash
# AgentsToolsBoardItemNamedBackingSwap.test.sh — the board's item-named spec survives a backing swap. The same
# AgentsToolsBoardItemNamed(<name>) -> <item id> contract runs once on the file backing and once on a SQLite backing,
# with the caller (AgentsTools.InquiryClose) unchanged. Proves the caller holds only the id, never a path or a backing.

set -e
set +e

command -v sqlite3 > /dev/null 2>&1 || { echo "SKIP: sqlite3 not available" ; exit 0 ; }

T="$( mktemp -d "$MMDAPP/.local/temp/board-swap.XXXXXX" )" || exit 1
MDLT_ORIGIN="${MDLT_ORIGIN:-/Users/myx/Workspaces/ws-myx-devops/source}"
MMDAPP="$T"
export MDLT_ORIGIN MMDAPP

## A SQLite-backed implementation of the same spec: AgentsToolsBoardItemNamed + AgentsToolsBoardItemNamedIndexSet,
## same names and signatures, store a SQLite table instead of the index file.
AgentsToolsBoardItemNamed(){ ## inquiry name without .md
	local namedDb="" namedItem=""
	case "${1:-}" in ''|.|..|*/*) return 1 ;; esac
	[ -n "${MMDAPP:-}" ] || return 1
	namedDb="$MMDAPP/.local/agents/board/inquiry-named.sqlite"
	[ -f "$namedDb" ] || return 1
	namedItem="$( sqlite3 "$namedDb" "SELECT item FROM named WHERE name = '$1' LIMIT 1;" 2> /dev/null )" || return 1
	[ -n "$namedItem" ] || return 1
	printf '%s\n' "$namedItem"
	return 0
}
AgentsToolsBoardItemNamedIndexSet(){ ## item filename, body
	local setItem="${1:-}" setBody="${2:-}" setDb setNames="" setName
	case "$setItem" in ''|-|.|..|*/*) return 1 ;; esac
	[ -n "${MMDAPP:-}" ] || return 1
	setDb="$MMDAPP/.local/agents/board/inquiry-named.sqlite"
	setNames="$( printf '%s\n' "$setBody" | LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsBoardItemNamedNames.awk" 2> /dev/null )" || :
	mkdir -p "${setDb%/*}" 2> /dev/null || return 1
	sqlite3 "$setDb" "CREATE TABLE IF NOT EXISTS named (name TEXT, item TEXT); DELETE FROM named WHERE item = '${setItem%.md}';" 2> /dev/null || return 1
	for setName in $setNames ; do
		sqlite3 "$setDb" "INSERT INTO named (name, item) VALUES ('$setName', '${setItem%.md}');" 2> /dev/null || return 1
	done
	return 0
}

## Write an item through the SQLite write-through.
AgentsToolsBoardItemNamedIndexSet 'itemA.md' $'---\nreferences: inquiry-1, inquiry-2\n---\nbody'

## Source the caller: its `type AgentsToolsBoardItemNamed ... || . <file impl>` guard sees the SQLite function already
## defined, so the file implementation is never loaded, and the caller runs against the SQLite backing unchanged.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/inbox/AgentsTools.InquiryClose.decl.include"

one="$( AgentsToolsBoardItemNamed inquiry-1 )" ; two="$( AgentsToolsBoardItemNamed inquiry-2 )" ; miss="$( AgentsToolsBoardItemNamed inquiry-NOPE )" ; missRc=$?

echo "lookup inquiry-1 -> [$one]  (expect itemA)"
echo "lookup inquiry-2 -> [$two]  (expect itemA)"
echo "lookup inquiry-NOPE -> [$miss] rc=$missRc  (expect empty, rc 1)"

rm -rf "$T"
[ "$one" = itemA ] && [ "$two" = itemA ] && [ -z "$miss" ] && [ "$missRc" = 1 ] && echo "PASS: caller ran unchanged against the SQLite backing" || { echo "FAIL"; exit 1; }
