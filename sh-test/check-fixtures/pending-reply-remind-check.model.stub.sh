#!/bin/sh
## Stands in for an agent CLI under its own file name: it notes the call in model-calls beside its bin directory, and fails.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
echo "${0##*/} $*" >> "${0%/*}/../model-calls"
exit 1
