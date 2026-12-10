## Takes a spawn record (-F ': '); gives `<owner>|<agent-log-thread>|<output-file>` of its front matter.
$0 == "---" && NR > 1 { exit ; }
$1 == "owner" { ownerName = $2 ; }
$1 == "agent-log-thread" { logThread = $2 ; }
$1 == "output-file" { outputFile = $2 ; }
END { printf "%s|%s|%s\n", ownerName, logThread, outputFile ; }
