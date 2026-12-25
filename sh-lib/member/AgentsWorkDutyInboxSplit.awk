#!/usr/bin/env awk

# Takes -v folderPath and the inbox text of a member's work-duty scan. Writes each line to `<folderPath>/inbox.<part>`, the part being the heading that opened it (reflections, notes, other, board) and inquiry before the first heading.
$0 == "## Current Inbox Reflections" { inboxPart = "reflections" ; }
$0 == "## Current Inbox Notes" { inboxPart = "notes" ; }
$0 == "## Other Inbox Items" { inboxPart = "other" ; }
$0 == "## Board Items" { inboxPart = "board" ; }
{ print > ( folderPath "/inbox." ( inboxPart == "" ? "inquiry" : inboxPart ) ) ; }
