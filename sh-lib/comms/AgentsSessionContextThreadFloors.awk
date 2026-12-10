#!/usr/bin/env awk
## One floor per derived thread read: the oldest floor among the sources that found it. Needs AgentsSessionContextTsKey.awk loaded before it, with -f.
NF >= 4 && $1 != "" {
threadId = $1 ; floorTs = $3 ; floorOrigin = $4
floorKey = tsKey(floorTs)
if (floorKey == "") next
if (!(threadId in threadSeen)) { threadSeen[threadId] = 1 ; threadOrder[++threadCount] = threadId ; floorKeyOf[threadId] = floorKey ; floorOf[threadId] = floorTs ; originOf[threadId] = floorOrigin ; next ; }
if (floorKey < floorKeyOf[threadId]) { floorKeyOf[threadId] = floorKey ; floorOf[threadId] = floorTs ; originOf[threadId] = floorOrigin ; }
}
END { for (threadAt = 1 ; threadAt <= threadCount ; threadAt++) printf "%s\t%s\t%s\n", threadOrder[threadAt], floorOf[threadOrder[threadAt]], originOf[threadOrder[threadAt]] ; }
