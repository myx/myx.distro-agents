#!/usr/bin/env awk

# Takes a work-duty scan, with measureLabel set by -v. Prints a line `  measured: <label> | <heading> | <bytes> bytes` for the opening and for each section of the scan.

function flushSection() { if ( sectionName != "" ) { printf "  measured: %s | %s | %d bytes\n", measureLabel, sectionName, sectionBytes ; } ; }

BEGIN { sectionName = "(opening)" ; }

/^## (Active Inbox|Current Inbox|Other Inbox|Board Items|Handbacks|Inquiries standing|Slack|Decisions of|Open steps|review items|board digest|recheck|board dependencies|External owners|permission asks|open asks|spawned sessions|pending replies|team members|running items|Inbox:)/ { flushSection() ; sectionName = $0 ; sectionBytes = 0 ; }
{ sectionBytes += length( $0 ) + 1 ; }

END { flushSection() ; }
