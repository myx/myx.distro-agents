## Takes a request body; gives the Wait tool's declaration alone, up to the next tool's, or `no-wait-declaration`.
## Read as one record. Only this declaration is searched, as AskQuestion declares a wait of its own.
BEGIN { RS = "\001" ; }
{
	declText = $0
	declAt = index(declText, "\"name\":\"Wait\"")
	if ( declAt == 0 ) { print "no-wait-declaration" ; exit ; }
	declText = substr(declText, declAt)
	nextAt = index(substr(declText, 20), "{\"type\":\"function\"")
	if ( nextAt > 0 ) { declText = substr(declText, 1, nextAt + 18) ; }
	print declText ;
}
