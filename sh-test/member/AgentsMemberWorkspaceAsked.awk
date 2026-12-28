## For the member workspace checks: who paid a record's run and the service it was asked on by name: paying/asked, - for none.
## Takes (with -F ': '): the record.
$1 == "paying-workspace" { payingName = $2 ; } $1 == "cli-asked" { askedName = $2 ; } END { printf "%s/%s", ( payingName == "" ? "-" : payingName ), ( askedName == "" ? "-" : askedName ) ; }
