## Takes the rows `<file>:<line>: <rule>: <text>` of the document validator; gives the text of the first row that is not a `report-` rule,
## and nothing where every row only reports. The whole input is read, so the writer of the rows never meets a closed pipe.
/^[^ ]*:[0-9]*: report-/ { next ; }
! hasShown { sub( /^[^ ]*:[0-9]*: [^ ]*: /, "" ) ; print ; hasShown = 1 ; }
