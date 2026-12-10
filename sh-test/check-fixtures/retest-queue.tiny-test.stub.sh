#!/usr/bin/env bash
## A tiny test of a copy, named by its file: it says in $RIG_SHARED/log when it begins and ends and which copy it ran in,
## waits while hold.<test> stands without let.<test>, and fails where fail.<test> stands.
rigTinyName="${0##*/}" ; rigTinyName="${rigTinyName%.test.sh}"
case "$MDLT_ORIGIN" in */.local/temp/*) rigTinyCopy="${MDLT_ORIGIN##*/.local/temp/}" ; rigTinyCopy="${rigTinyCopy%%/*}" ;; *) rigTinyCopy=live ;; esac
printf 'BEGIN %s %s\n' "$rigTinyCopy" "$rigTinyName" >> "$RIG_SHARED/log"
printf '%s\n' "${MDAT_SUITE_QUEUE_LIMIT-}" >> "$RIG_SHARED/limits.log"
rigHeldFor=600
while [ -e "$RIG_SHARED/hold.$rigTinyName" ] && [ ! -e "$RIG_SHARED/let.$rigTinyName" ] && [ "$rigHeldFor" -gt 0 ] ; do sleep 0.2 ; rigHeldFor=$(( rigHeldFor - 1 )) ; done
printf 'END %s %s\n' "$rigTinyCopy" "$rigTinyName" >> "$RIG_SHARED/log"
[ ! -e "$RIG_SHARED/fail.$rigTinyName" ] || { echo "RIG_TINY: FAILED" ; exit 1 ; }
echo "RIG_TINY: OK"
