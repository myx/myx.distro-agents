#!/usr/bin/env python3
## rig-portal-provider.py <claims file> -- an OpenID Connect provider for the checks of the rig portal, on the loopback. It prints `LISTENING <port>`.
## Its sign-in page asks nothing: it sends the browser back at once. The token address takes a code once, and only with the client `portal client`, its secret, the return address of the sign-in and the PKCE verifier.
## The claims file is one JSON object laid over the right claims of every token, so a check can put one of them wrong.

import base64
import hashlib
import http.server
import json
import secrets
import sys
import time
import urllib.parse

codeRows = {}


def encodePart(partData):
    return base64.urlsafe_b64encode(json.dumps(partData).encode("utf-8")).decode("ascii").rstrip("=")


class ProviderHandler(http.server.BaseHTTPRequestHandler):
    def log_message(self, formatText, *formatArgs):
        pass

    def answerJson(self, statusCode, answerData):
        bodyBytes = json.dumps(answerData).encode("utf-8")
        self.send_response(statusCode)
        self.send_header("Content-Length", str(len(bodyBytes)))
        self.end_headers()
        self.wfile.write(bodyBytes)

    def do_GET(self):
        requestPath, _, queryText = self.path.partition("?")
        if requestPath == "/.well-known/openid-configuration":
            self.answerJson(200, {"issuer": issuerUrl, "authorization_endpoint": issuerUrl + "/sign-in?realm=x", "token_endpoint": issuerUrl + "/token"})
            return
        queryData = dict(urllib.parse.parse_qsl(queryText))
        codeText = "4/0" + secrets.token_urlsafe(24)
        codeRows[codeText] = queryData
        self.send_response(302)
        self.send_header("Location", "%s?%s" % (queryData["redirect_uri"], urllib.parse.urlencode({"code": codeText, "state": queryData["state"]})))
        self.send_header("Content-Length", "0")
        self.end_headers()

    def do_POST(self):
        formData = dict(urllib.parse.parse_qsl(self.rfile.read(int(self.headers["Content-Length"])).decode("utf-8")))
        queryData = codeRows.pop(formData.get("code"), None)
        verifierProof = base64.urlsafe_b64encode(hashlib.sha256(formData.get("code_verifier", "").encode("ascii")).digest()).decode("ascii").rstrip("=")
        if (queryData is None or formData.get("grant_type") != "authorization_code" or formData.get("client_id") != "portal client" or formData.get("client_secret") != 'se"cr\\et'
                or formData.get("redirect_uri") != queryData["redirect_uri"] or verifierProof != queryData["code_challenge"] or queryData["code_challenge_method"] != "S256"
                or queryData["client_id"] != "portal client" or "openid" not in queryData["scope"].split()):
            self.answerJson(400, {"error": "invalid_grant"})
            return
        claimData = {"iss": issuerUrl, "aud": "portal client", "exp": int(time.time()) + 300, "nonce": queryData["nonce"], "email": "ada@example.org", "email_verified": True}
        with open(sys.argv[1], encoding="utf-8") as claimStream:
            claimData.update(json.load(claimStream))
        self.answerJson(200, {"token_type": "Bearer", "id_token": "%s.%s.%s" % (encodePart({"alg": "none"}), encodePart(claimData), "x")})


providerServer = http.server.ThreadingHTTPServer(("127.0.0.1", 0), ProviderHandler)
issuerUrl = "http://127.0.0.1:%d" % providerServer.server_address[1]
print("LISTENING %d" % providerServer.server_address[1], flush=True)
providerServer.serve_forever()
