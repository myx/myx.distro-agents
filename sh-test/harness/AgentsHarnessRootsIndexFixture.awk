#!/usr/bin/env awk
## Takes `workspaceDir` and reads no input.
## Prints a roots index of 3000 read roots, each with its resolution, and one write and one grant root.
BEGIN {
	sepChar = sprintf("%c", 31) ; printf "myx.distro harness.roots.index 4\nprint\trig-print\n"
	for ( rootIdx = 1 ; rootIdx <= 3000 ; rootIdx++ ) { rootList = rootList ( rootIdx > 1 ? sepChar : "" ) sprintf("%s/root-%05d", workspaceDir, rootIdx) ; realList = realList ( rootIdx > 1 ? sepChar : "" ) sprintf("%s/real-%05d", workspaceDir, rootIdx) ; }
	printf "readyroots\tread\t%s\nreadyreals\tread\t%s\n", rootList, realList
	printf "readyroots\twref\t%s/wref\nreadyreals\twref\t%s/wref\n", workspaceDir, workspaceDir
	printf "readyroots\tgrant\t%s/grant\nreadyreals\tgrant\t%s/grant\n", workspaceDir, workspaceDir
	printf "readytests\tall\t\nend\n" ; }
