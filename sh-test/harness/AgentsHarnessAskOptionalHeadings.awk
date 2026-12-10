## Takes a filled post; gives <1 where its question stands>:<lines that name Options or Context>.
/Go\?/ { seenQuestion = 1 ; }
/Options|Context/ { hitCount++ ; }
END { printf "%d:%d", seenQuestion, hitCount ; }
