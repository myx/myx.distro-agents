#!/usr/bin/env awk

# Takes the output of a send. Exits 0 where it names a channel, a post ts and a thread ts (`SENT_MESSAGE_CHANNEL=`, `SENT_MESSAGE_TS=`, `SENT_MESSAGE_THREAD_TS=`, each with a value), else 1. Prints nothing.
/^SENT_MESSAGE_CHANNEL=./ { hasChannel = 1 ; }
/^SENT_MESSAGE_TS=./ { hasPostTs = 1 ; }
/^SENT_MESSAGE_THREAD_TS=./ { hasThread = 1 ; }
END { exit ! ( hasChannel && hasPostTs && hasThread ) ; }
