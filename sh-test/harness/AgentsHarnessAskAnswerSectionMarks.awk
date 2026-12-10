## Takes a filled post; gives <1 where it has How to answer>:<lines from there on that name the check mark as the send>.
/How to answer/ { inAnswer = 1 ; }
inAnswer && /✅ to send|white_check_mark/ { hitCount++ ; }
END { printf "%d:%d", inAnswer, hitCount ; }
