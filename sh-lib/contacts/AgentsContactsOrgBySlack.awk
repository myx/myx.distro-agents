#!/usr/bin/env awk
# Takes organisation records as files and -v wantDomain, the Slack workspace domain as a record writes it.
# Gives the organisation-id of the first record that holds wantDomain on a line, and nothing where none does.
FNR == 1 { orgId = "" ; }
/^organisation-id: / { orgId = substr( $0, 18 ) ; }
index( tolower( $0 ), wantDomain ) && orgId != "" { print orgId ; exit ; }
