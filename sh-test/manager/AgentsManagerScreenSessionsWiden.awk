#!/usr/bin/env awk
## Takes the rows of five sessions, eight fields on each session row. Prints them with three control fields added after the eighth field of each session row.
BEGIN { OFS = "\t" ; }
$1 != "session" { print ; next ; }
{ sessionNo++ ; threeFields = ( sessionNo == 1 ? "running\t2026-10-12_16:58_+0300\talive" : sessionNo == 2 ? "member-dead\t2026-10-12_09:40_+0300\tgone" : sessionNo == 3 ? "finished\t2026-10-11_14:51_+0300\tnone" : "-\t-\tnone" )
  for ( fieldAt = 1 ; fieldAt <= 8 ; fieldAt++ ) printIt = printIt ( fieldAt == 1 ? "" : OFS ) $fieldAt
  for ( fieldAt = NF - 4 ; fieldAt <= NF ; fieldAt++ ) tailPart = tailPart ( fieldAt == NF - 4 ? "" : OFS ) $fieldAt
  print printIt OFS threeFields OFS tailPart ; printIt = "" ; tailPart = "" ; }
