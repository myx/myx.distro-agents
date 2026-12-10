## The three workspaces a run's record names. Takes one spawn record, split at `: `; prints `<executing>/<paying>/<member>`.
$1 == "executing-workspace" { execWs = $2 ; }
$1 == "paying-workspace" { payWs = $2 ; }
$1 == "member-workspace" { memberWs = $2 ; }
END { printf "%s/%s/%s", execWs, payWs, memberWs ; }
