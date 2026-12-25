## Takes one message of a rig mailbox (a first line `---`, the headers, a line `---`, the body); gives the body, every line after the second `---`.
NR == 1 { next ; }
/^---$/ && !bodyFlag { bodyFlag = 1 ; next ; }
bodyFlag { print ; }
