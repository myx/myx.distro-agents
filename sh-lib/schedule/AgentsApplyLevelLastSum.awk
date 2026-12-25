#!/usr/bin/env awk

# Takes -v sumKey and lines `<key> <sum>`. Gives the sum of the last line whose key is sumKey.
$1 == sumKey { lastSum = $2 ; }
END { print lastSum ; }
