## The listed lines whose process still lives, for the ps stub of AgentsManagerSessionKillCheck.
## Takes: withPid=yes|no, the real `ps -o pid=,lstart=` rows on stdin (-), then ps.list of `<pid> <began> <command>`.
## Gives: the command of each line whose pid began when the line says, after its pid where withPid is yes.
FILENAME == "-" { rigPid = $1 ; $1 = "" ; sub(/^ +/, "") ; gsub(/ +/, "_") ; rigBegan[rigPid] = $0 ; next ; }
( $1 in rigBegan ) && rigBegan[$1] == $2 {
	rigPid = $1
	rigLine = $0
	sub(/^[^ ]+ [^ ]+ /, "", rigLine)
	print ( withPid == "yes" ? rigPid " " : "" ) rigLine
}
