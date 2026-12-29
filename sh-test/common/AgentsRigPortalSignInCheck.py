#!/usr/bin/env python3
## AgentsRigPortalSignInCheck.py <package folder> <scratch folder> -- the cases of AgentsRigPortalSignInCheck.test.sh, which makes the scratch rig and its environment. One line a case, and exit 1 with any failed.

import base64
import hashlib
import http.client
import json
import os
import re
import socket
import struct
import subprocess
import sys
import time
import urllib.parse

packageFolder, scratchFolder = sys.argv[1:3]
rigFolder = os.path.join(packageFolder, "sh-lib/rig")
sys.path.insert(0, rigFolder)
import AgentsRigWebSocket

caseCounts = {"PASS": 0, "FAIL": 0}


def check(caseText, gotValue, wantValue):
    caseWord = "PASS" if gotValue == wantValue else "FAIL"
    caseCounts[caseWord] += 1
    print("  %s  %s" % (caseWord, caseText) + ("" if caseWord == "PASS" else "\n        got:  %r\n        want: %r" % (gotValue, wantValue)), flush=True)


def scratchPath(fileName):
    return os.path.join(scratchFolder, fileName)


def runWords(commandWords, inputBytes=b""):
    return subprocess.run(commandWords, input=inputBytes, capture_output=True, check=True).stdout


def contacts(*operationWords, inputText="", callerWords={}):
    runResult = subprocess.run(["bash", os.path.join(packageFolder, "sh-scripts/DistroAgentsContacts.fn.sh"), *operationWords], input=inputText, capture_output=True, text=True, env={**os.environ, **callerWords})
    return runResult.returncode, runResult.stdout.strip()


def runKeyProgram(operationName, peerId, inputData):
    ## the person or the challenge, or the exit status of a refusal
    runResult = subprocess.run(["bash", os.path.join(rigFolder, "AgentsRigPortalSignInKey.sh"), operationName, peerId, "key"], input=json.dumps(inputData), capture_output=True, text=True)
    return json.loads(runResult.stdout) if runResult.returncode == 0 else runResult.returncode


def packText(*partList):
    return b"".join(struct.pack(">I", len(partValue)) + partValue for partValue in (partValue.encode() if isinstance(partValue, str) else partValue for partValue in partList))


def signProof(publicBlob, signBytes, challengeData, signedRig=None):
    ## the proof of a key: the five lines, in the SSHSIG form
    fingerprint = "SHA256:" + base64.b64encode(hashlib.sha256(publicBlob).digest()).decode().rstrip("=")
    proofText = "rig-client-auth 1\n%s\n%s\n%s\n%s\n" % (challengeData["session"], challengeData["nonce"], fingerprint, signedRig or challengeData["rig"])
    signedParts = packText("rig-client-auth", "", "sha512")
    signature = signBytes(b"SSHSIG" + signedParts + packText(hashlib.sha512(proofText.encode()).digest()))
    signatureBlob = b"SSHSIG" + struct.pack(">I", 1) + packText(publicBlob) + signedParts + packText(signature)
    return {"nonce": challengeData["nonce"], "fingerprint": fingerprint, "signature": base64.b64encode(signatureBlob).decode()}


def makeKey(fileName, algorithmWords):
    runWords(["openssl", "genpkey", *algorithmWords, "-out", scratchPath(fileName)])
    return runWords(["openssl", "pkey", "-in", scratchPath(fileName), "-pubout", "-outform", "DER"])


def signWithPasskey(challengeBytes, hostName="rig.example"):
    ## what a browser and its authenticator make of a challenge, then the form OpenSSH has for it
    clientData = json.dumps({"type": "webauthn.get", "challenge": base64.urlsafe_b64encode(challengeBytes).decode().rstrip("="), "origin": "https://rig.example", "crossOrigin": False}, separators=(",", ":")).encode()
    with open(scratchPath("passkey.signed"), "wb") as signedStream:
        signedStream.write(hashlib.sha256(hostName.encode()).digest() + b"\x1d\0\0\0\0" + hashlib.sha256(clientData).digest())
    derBytes = runWords(["openssl", "dgst", "-sha256", "-sign", scratchPath("passkey.pem"), scratchPath("passkey.signed")])
    secondAt = 4 + derBytes[3]
    return packText("webauthn-sk-ecdsa-sha2-nistp256@openssh.com", packText(derBytes[4:secondAt], derBytes[secondAt + 2:])) + b"\x1d\0\0\0\0" + packText("https://rig.example", clientData, b"")


print("-- 1. the keys --")
check("the contact is recorded", contacts("--collect-contact", "--id", "ada", "--name", 'Ada "Q"', "--email", "ada@example.org", "--tier", "tier-admin", "--reached-by", "keeper-x")[0], 0)
adaPerson = {"account": "ada", "name": 'Ada "Q"', "email": "ada@example.org", "tier": "tier-admin", "keywords": [], "tiers": {}, "roles": {}, "hidden": {}}
passkeyBlob = packText("sk-ecdsa-sha2-nistp256@openssh.com", "nistp256", makeKey("passkey.pem", ["-algorithm", "EC", "-pkeyopt", "ec_paramgen_curve:P-256"])[-65:], "rig.example")
runWords(["ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-f", scratchPath("browser")])
with open(scratchPath("browser.pub"), encoding="ascii") as publicStream:
    browserLine = publicStream.read()


def signWithBrowserKey(challengeData):
    fingerprint = runWords(["ssh-keygen", "-l", "-f", scratchPath("browser.pub")]).decode().split()[1]
    proofText = "rig-client-auth 1\n%s\n%s\n%s\n%s\n" % (challengeData["session"], challengeData["nonce"], fingerprint, challengeData["rig"])
    signatureText = runWords(["ssh-keygen", "-Y", "sign", "-q", "-n", "rig-client-auth", "-f", scratchPath("browser")], proofText.encode()).decode()
    return {"nonce": challengeData["nonce"], "fingerprint": fingerprint, "signature": "".join(signatureText.splitlines()[1:-1])}


check("a key nobody registered is refused", runKeyProgram("verify", "p1", signWithBrowserKey(runKeyProgram("challenge", "p1", {}))), 1)
check("the owner registers it", contacts("--collect-rig-client", "--contact", "ada", "--workspace", "Phone", inputText=browserLine), (0, "RIG-CLIENT: ada-phone created"))
browserProof = signWithBrowserKey(runKeyProgram("challenge", "p1", {}))
check("a proof for one connection is refused on another", runKeyProgram("verify", "p2", browserProof), 1)
browserPerson = runKeyProgram("verify", "p1", browserProof)
check("a browser key signs its person in", browserPerson, dict(adaPerson, credential="ada-phone"))
check("the same proof again is refused", runKeyProgram("verify", "p1", browserProof), 1)

passkeyLine = "sk-ecdsa-sha2-nistp256@openssh.com " + base64.b64encode(passkeyBlob).decode()
check("the owner registers a passkey", contacts("--collect-rig-client", "--contact", "ada", "--workspace", "Passkey", inputText=passkeyLine), (0, "RIG-CLIENT: ada-passkey created"))
check("a passkey signs its person in", runKeyProgram("verify", "p3", signProof(passkeyBlob, signWithPasskey, runKeyProgram("challenge", "p3", {}))), dict(adaPerson, credential="ada-passkey"))
check("a passkey reply made for another host is refused", runKeyProgram("verify", "p3", signProof(passkeyBlob, lambda signedBytes: signWithPasskey(signedBytes, "evil.example"), runKeyProgram("challenge", "p3", {}))), 1)
check("a passkey reply to another challenge is refused", runKeyProgram("verify", "p3", signProof(passkeyBlob, lambda signedBytes: signWithPasskey(b"other"), runKeyProgram("challenge", "p3", {}))), 1)
check("a proof that names another rig is refused", runKeyProgram("verify", "p3", signProof(passkeyBlob, signWithPasskey, runKeyProgram("challenge", "p3", {}), "other.example")), 1)


def readKeys(accountName, credentialName):
    toolResult = subprocess.run(["bash", os.path.join(rigFolder, "AgentsRigPortalTool.sh"), "account-keys"], capture_output=True, text=True,
        input=json.dumps({"person": {"account": accountName, "credential": credentialName, "tier": "tier-contact"}, "role": "", "arguments": {"account": "ada"}}))
    return json.loads(toolResult.stdout) if toolResult.returncode == 0 else toolResult.returncode


adaKeys = readKeys("ada", "ada-passkey")
check("a person reads the own keys, with the one in use", [(keyRow["id"], keyRow["name"], keyRow["state"], keyRow["isUsed"]) for keyRow in adaKeys["arguments"]["keys"]], [("ada-passkey", "Passkey", "active", True), ("ada-phone", "Phone", "active", False)])
check("each key with its fingerprint, and never the key", [adaKeys["command"], adaKeys["arguments"]["keys"][1]["fingerprint"], browserLine.split()[1] in json.dumps(adaKeys)], ["account-keys", browserProof["fingerprint"], False])
check("nobody reads the keys of another person, not by naming them either", readKeys("bob", "")["arguments"], {"keys": []})
check("another kind of key is not registered", contacts("--collect-rig-client", "--contact", "ada", "--workspace", "Other", inputText="ecdsa-sha2-nistp256 AAAA")[0], 1)
check("the person is known at a later look", runKeyProgram("check", "-", browserPerson), browserPerson)
check("the owner lowers the tier", contacts("--collect-contact", "--id", "ada", "--tier", "tier-contact", "--reached-by", "keeper-x")[0], 0)
check("and with the tier of today", runKeyProgram("check", "-", browserPerson).get("tier"), "tier-contact")


def suspendedWord(suspendWord, callerWords={}):
    return contacts("--collect-contact", "--id", "ada", "--suspended", suspendWord, "--reached-by", "keeper-x", callerWords=callerWords)[0]


check("the owner suspends the person: an open session ends, and the key signs nobody in", (suspendedWord("yes"), runKeyProgram("check", "-", browserPerson), runKeyProgram("verify", "p1", signWithBrowserKey(runKeyProgram("challenge", "p1", {})))), (0, 1, 1))
check("a member lets nobody in, and another word than yes and no is none", [suspendedWord("no", {"MDAT_SPAWN_AGENT": "keeper-x"}), suspendedWord("maybe"), runKeyProgram("check", "-", browserPerson)], [1, 1, 1])
laterPerson = runKeyProgram("check", "-", browserPerson) if suspendedWord("no") == 0 else {}
check("let in again, the same key and tier hold", (laterPerson.get("credential"), laterPerson.get("tier")), ("ada-phone", "tier-contact"))


def keywordsAfter(*keywordWords, callerWords={}):
    ## the status of the call, and the keywords the person signs in with after it
    return contacts("--collect-contact", "--id", "ada", "--reached-by", "keeper-x", *keywordWords, callerWords=callerWords)[0], runKeyProgram("check", "-", browserPerson).get("keywords")


check("the owner gives keywords, one twice", keywordsAfter("--keyword", "x:user-id:1007", "--keyword", "x:vpn-service:manager", "--keyword", "x:user-id:1007"), (0, ["x:user-id:1007", "x:vpn-service:manager"]))
check("another change leaves them", keywordsAfter("--role", "Engineer"), (0, ["x:user-id:1007", "x:vpn-service:manager"]))
check("a member gives none and takes none away", [keywordsAfter(optionName, "x:vpn-service:manager" if optionName == "--drop-keyword" else "x:vpn-service:admin", callerWords={"MDAT_SPAWN_AGENT": "keeper-x"}) for optionName in ("--keyword", "--drop-keyword")], [(1, ["x:user-id:1007", "x:vpn-service:manager"])] * 2)
check("a keyword that would read as two, or break its line, is refused", [keywordsAfter("--keyword", wrongKeyword)[0] for wrongKeyword in ("a,x:vpn-service:admin", "a b", "a\nb", "k" * 101)], [1] * 4)
check("the owner changes one for another", keywordsAfter("--drop-keyword", "x:vpn-service:manager", "--keyword", "x:new-service:any"), (0, ["x:user-id:1007", "x:new-service:any"]))
check("the owner gives a tier for one product, and a role", [contacts("--collect-product", "--id", "rmm2", "--name", "Remote manager")[0], contacts("--collect-contact", "--id", "ada", "--scope-tier", "rmm2=tier-client", "--keyword", "role:support", "--reached-by", "keeper-x")[0]], [0, 0])
rolePerson = runKeyProgram("check", "-", browserPerson)
check("the person comes with the tier for each product, and with each role and its title", (rolePerson.get("tier"), rolePerson.get("tiers"), rolePerson.get("roles")), ("tier-contact", {"rmm2": "tier-client"}, {"role:support": "Support line"}))
contacts("--revoke-rig-client", "ada-phone")
check("a revoked key ends it", runKeyProgram("check", "-", browserPerson), 1)
check("and signs nobody in", runKeyProgram("verify", "p1", signWithBrowserKey(runKeyProgram("challenge", "p1", {}))), 1)

print("-- 2. single sign-on, by redirects alone --")


def writeText(fileName, fileText):
    with open(scratchPath(fileName), "w", encoding="utf-8") as fileStream:
        fileStream.write(fileText)


def startListener(commandWords):
    startedProcess = subprocess.Popen(commandWords, stdout=subprocess.PIPE, stderr=open(scratchPath("listener.err"), "a"), text=True)
    return startedProcess, int(startedProcess.stdout.readline().split()[1])


def fetch(targetUrl, cookieText=""):
    urlParts = urllib.parse.urlsplit(targetUrl)
    httpConnection = http.client.HTTPConnection(urlParts.netloc, timeout=30)
    httpConnection.request("GET", "%s?%s" % (urlParts.path, urlParts.query), headers={"Cookie": cookieText})
    httpAnswer = httpConnection.getresponse()
    httpAnswer.read()
    httpConnection.close()
    return httpAnswer.getheader("Location"), httpAnswer.getheader("Set-Cookie") or ""


def askSocket(commandName, cookieText):
    ## the command of the answer to one command, over a socket opened with that cookie
    with socket.create_connection(("127.0.0.1", portalPort), timeout=30) as openedSocket:
        openedSocket.sendall(("GET /api HTTP/1.1\r\nHost: rig\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Version: 13\r\nSec-WebSocket-Key: AAAAAAAAAAAAAAAAAAAAAA==\r\nCookie: %s\r\n\r\n" % cookieText).encode("ascii"))
        answerBytes = b""
        while not answerBytes.endswith(b"\r\n\r\n"):
            answerBytes += openedSocket.recv(1)
        webSocket = AgentsRigWebSocket.WebSocketConnection(openedSocket, True)
        webSocket.sendText(json.dumps({"sequence": 1, "command": commandName, "arguments": {}}))
        return json.loads(webSocket.receiveMessage())["command"]


def signOn(wrongClaims=None, startQuery="", wrongState=False):
    ## a whole sign-in as a browser with no JavaScript does it: the last answer, the address the provider sent back to, and the session cookie
    writeText("claims.json", json.dumps(wrongClaims or {}))
    providerUrl, sessionCookie = fetch("http://127.0.0.1:%d/api/sign-in/google%s" % (portalPort, startQuery))
    returnUrl = fetch(providerUrl)[0].replace("https://rig.example", "http://127.0.0.1:%d" % portalPort)
    if wrongState:
        returnUrl = re.sub("state=[0-9a-f]+", "state=00", returnUrl)
    return fetch(returnUrl, sessionCookie.split(";")[0]), returnUrl, sessionCookie


def runMailProgram(operationName, inputData):
    ## the answer, or the exit status of a refusal; the mail itself is built and not sent
    runResult = subprocess.run(["bash", os.path.join(rigFolder, "AgentsRigPortalSignInMail.sh"), operationName, "m1", "email"], input=json.dumps(inputData), capture_output=True, text=True, env=mailEnvironment)
    return json.loads(runResult.stdout) if runResult.returncode == 0 else runResult.returncode


def readCodes(wantCount):
    ## the code of each mail built so far, by the token of its request
    stopTime = time.time() + 30
    while True:
        mailCodes = {}
        for fileName in os.listdir(mailFolder) if os.path.isdir(mailFolder) else []:
            if fileName.endswith(".log"):
                with open(os.path.join(mailFolder, fileName), encoding="utf-8") as fileStream:
                    codeMatch = re.search(r"^To: ada@example.org$[\s\S]*?\b(\d{8})\b", fileStream.read(), re.M)
                if codeMatch:
                    mailCodes[fileName] = codeMatch[1]
        if len(mailCodes) >= wantCount or time.time() > stopTime:
            return set(mailCodes.values())
        time.sleep(0.2)


def waitLog(wantText):
    ## whether a sending said the text
    stopTime = time.time() + 30
    while time.time() < stopTime:
        for fileName in os.listdir(mailFolder):
            if fileName.endswith(".log"):
                with open(os.path.join(mailFolder, fileName), encoding="utf-8") as fileStream:
                    if wantText in fileStream.read():
                        return True
        time.sleep(0.2)
    return False


mailFolder = scratchPath("ws/.local/agents/rig-portal-mail")
mailEnvironment = dict(os.environ, AGENTS_EMAIL_SEND_BUILD_ONLY="true", EMAIL_USER="rig@rig.invalid", EMAIL_APP_PASSWORD="none", EMAIL_SMTP_HOST="smtp.rig.invalid", EMAIL_SMTP_PORT="465")
check("the coordinator holds the contact, as a member mails only those it holds", contacts("--collect-contact", "--id", "ada", "--email", "ada@example.org", "--reached-by", "magic-coordinator")[0], 0)
firstRequest = runMailProgram("challenge", {"email": "Ada@Example.org"})
check("a code is asked for, and the answer is a token alone", [sorted(firstRequest), len(firstRequest["request"])] if isinstance(firstRequest, dict) else firstRequest, [["request"], 32])
firstCodes = readCodes(1)
check("one mail with one code goes to the address", len(firstCodes), 1)
mailCode = (firstCodes or {"0"}).pop()
firstRequest = firstRequest if isinstance(firstRequest, dict) else {"request": "0" * 32}
strangerRequest = runMailProgram("challenge", {"email": "eve@example.org"})
check("an address no contact holds gets the same answer", [sorted(strangerRequest), len(strangerRequest["request"])] if isinstance(strangerRequest, dict) else strangerRequest, [["request"], 32])
check("and no mail", len(readCodes(1)), 1)
contacts("--collect-contact", "--id", "cyd", "--name", "Cyd", "--email", "cyd@example.org", "--reached-by", "keeper-x")
othersRequest = runMailProgram("challenge", {"email": "cyd@example.org"})
check("a contact only another member holds gets the same answer", [sorted(othersRequest), len(othersRequest["request"])] if isinstance(othersRequest, dict) else othersRequest, [["request"], 32])
check("and no mail, and the log says why", waitLog("'cyd@example.org' is not a known contact"), True)
check("a wrong code is refused", runMailProgram("verify", dict(firstRequest, email="ada@example.org", code="x" + mailCode)), 1)
check("the code of another request is refused", runMailProgram("verify", {"request": "f" * 32, "email": "ada@example.org", "code": mailCode}), 1)
mailPerson = runMailProgram("verify", dict(firstRequest, email="ada@example.org", code=" %s %s " % (mailCode[:4], mailCode[4:])))
check("the right code signs the contact in, typed with spaces too", (mailPerson["account"], mailPerson["email"], mailPerson["credential"]) if isinstance(mailPerson, dict) else mailPerson, ("ada", "ada@example.org", "email"))
check("the same code again is refused", runMailProgram("verify", dict(firstRequest, email="ada@example.org", code=mailCode)), 1)
check("the person is still known after it", runMailProgram("check", mailPerson if isinstance(mailPerson, dict) else {}), mailPerson)
suspendedWord("yes")
suspendedRequest = runMailProgram("challenge", {"email": "ada@example.org"})
check("a suspended person gets the same answer, and is known no more", (sorted(suspendedRequest) if isinstance(suspendedRequest, dict) else suspendedRequest, runMailProgram("check", mailPerson if isinstance(mailPerson, dict) else {})), (["request"], 1))
time.sleep(3)
check("and no mail", len(readCodes(1)), 1)
suspendedWord("no")
secondRequest = runMailProgram("challenge", {"email": "ada@example.org"})
secondCode = (readCodes(2) - {mailCode} or {"0"}).pop()
check("five wrong tries end a code", [runMailProgram("verify", dict(secondRequest if isinstance(secondRequest, dict) else {}, email="ada@example.org", code=triedCode)) for triedCode in ["00000000"] * 5 + [secondCode]], [1] * 6)
thirdRequest = runMailProgram("challenge", {"email": "ada@example.org"})
thirdCode = (readCodes(3) - {mailCode, secondCode} or {"0"}).pop()
for fileName in os.listdir(mailFolder) if os.path.isdir(mailFolder) else []:
    if not fileName.endswith(".log"):
        with open(os.path.join(mailFolder, fileName), encoding="utf-8") as fileStream:
            fileText = fileStream.read()
        with open(os.path.join(mailFolder, fileName), "w", encoding="utf-8") as fileStream:
            fileStream.write(re.sub(r"\d{10}\b", "1000000000", fileText))
check("a code past its time is refused", runMailProgram("verify", dict(thirdRequest if isinstance(thirdRequest, dict) else {}, email="ada@example.org", code=thirdCode)), 1)
laterRequests = [runMailProgram("challenge", {"email": "ada@example.org"}) for _ in range(4)]
time.sleep(3)
check("an address gets five codes an hour, and the same answer after them", [len(readCodes(5)), all(isinstance(laterRequest, dict) for laterRequest in laterRequests)], [5, True])
check("an address that would be an option or a path is refused", [runMailProgram("challenge", {"email": wrongAddress}) for wrongAddress in ("--all@x.org", "../a@x.org", "a b@x.org", "")], [1] * 4)

writeText("model.sh", "echo '{}'\n")
writeText("tool.sh", "cat > /dev/null\n")
providerProcess, providerPort = startListener(["python3", os.path.join(packageFolder, "sh-test/check-fixtures/rig-portal-provider.py"), scratchPath("claims.json")])
writeText("providers/google.conf", 'issuer: http://127.0.0.1:%d\nclient-id: portal client\nclient-secret: se"cr\\et\nreturn-url: https://rig.example/api/sign-in-return\n' % providerPort)
portalProcess, portalPort = startListener(["python3", os.path.join(rigFolder, "AgentsRigPortalService.py"), "--listen", "127.0.0.1:0", "--path", "/api", "--commands", os.path.join(rigFolder, "rig-portal-commands.list"),
                                           "--state-root", scratchPath("state"), "--model-program", scratchPath("model.sh"), "--tool-program", scratchPath("tool.sh"),
                                           "--sign-in", "google=" + os.path.join(rigFolder, "AgentsRigPortalSignInOidc.sh")])
refusedAnswer, expiredAnswer = ("/?sign-in=refused", ""), ("/?sign-in=expired", "")
try:
    (lastUrl, tokenCookie), returnUrl, sessionCookie = signOn()
    check("the sign-in ends on the first page, with the token kept for the visit", (lastUrl, re.sub("=[A-Za-z0-9_-]{43};", "=TOKEN;", tokenCookie)), ("/", "portal-token=TOKEN; SameSite=Strict; Path=/api; HttpOnly; Secure"))
    check("the same return again is of a sign-in that is over", fetch(returnUrl, sessionCookie.split(";")[0]), expiredAnswer)
    httpConnection = http.client.HTTPConnection("127.0.0.1", portalPort, timeout=30)
    httpConnection.request("POST", "/api", '{"serial":1,"frame":{"sequence":1,"command":"restore-session"}}', {"Cookie": tokenCookie.split(";")[0]})
    httpAnswer = httpConnection.getresponse()
    httpAnswer.read()
    httpConnection.request("GET", "/api", headers={"X-Portal-Session": httpAnswer.getheader("X-Portal-Session")})
    check("the kept token restores the person of the address", json.loads(httpConnection.getresponse().read())["frame"]["arguments"]["user"]["account"], "ada")
    check("kept for a week where that was asked", "Max-Age=604800" in signOn(startQuery="?keep=week")[0][1], True)
    suspendedWord("yes")
    check("a suspended person is refused, with no address to ask for access with", signOn()[0], refusedAnswer)
    suspendedWord("no")
    check("a return the service no longer knows is told as over, and not as refused", fetch(returnUrl), expiredAnswer)
    check("another state is refused", signOn(wrongState=True)[0], refusedAnswer)
    for claimName, claimValue in (("email_verified", False), ("email", "eve@example.org"), ("email", ""), ("aud", "other"), ("exp", 1), ("nonce", "x"), ("iss", "https://evil.example")):
        check("a token with %s %r is refused" % (claimName, claimValue), signOn({claimName: claimValue})[0],
              ("/?sign-in=refused#eve%40example.org", "") if claimValue == "eve@example.org" else refusedAnswer)
    _, _, refusedCookie = signOn({"email": "eve@example.org"})
    check("a socket opened after the redirect knows the address that was proved", askSocket("access-request", refusedCookie.split(";")[0]), "command-done")
    check("and one of another browser does not", askSocket("access-request", ""), "notify-error")
    os.makedirs(scratchPath("ws/.local/agents/rig-portal"))
    writeText("ws/.local/agents/rig-portal/accounts.list", "ada-login\tada@work.example\nada-login\tAda@Old.example\nada-login\tada@example.org\ncyd-login\tcyd@work.example\n")
    check("an address of an account no contact names is refused", signOn({"email": "ada@work.example"})[0], ("/?sign-in=refused#ada%40work.example", ""))
    contacts("--collect-contact", "--id", "ada", "--keyword", "login:ada-login", "--reached-by", "keeper-x")
    check("each address of an account signs in the contact that names it, in capitals too", [signOn({"email": accountAddress})[0][0] for accountAddress in ("ada@work.example", "ada@old.example", "ADA@WORK.EXAMPLE")], ["/"] * 3)
    check("an address of another account is still refused", signOn({"email": "cyd@work.example"})[0], ("/?sign-in=refused#cyd%40work.example", ""))
    suspendedWord("yes")
    check("a suspended person is refused by an address of the account too", signOn({"email": "ada@work.example"})[0][0].partition("#")[0], "/?sign-in=refused")
    suspendedWord("no")
    contacts("--collect-contact", "--id", "bob", "--name", "Bob", "--email", "ada@example.org", "--reached-by", "keeper-x")
    check("an address two contacts hold is refused, though an account has it", signOn()[0], ("/?sign-in=refused#ada%40example.org", ""))
    contacts("--collect-contact", "--id", "bob", "--tier", "tier-contact", "--keyword", "login:ada-login", "--reached-by", "keeper-x")
    check("an address of an account two contacts name is refused", signOn({"email": "ada@work.example"})[0], ("/?sign-in=refused#ada%40work.example", ""))
    check("a provider that is not offered is refused", fetch("http://127.0.0.1:%d/api/sign-in/nobody" % portalPort), refusedAnswer)
finally:
    portalProcess.kill()
    providerProcess.kill()

with open(scratchPath("listener.err"), encoding="utf-8") as errorStream:
    errorText = errorStream.read()
check("no error was left unhandled", "Traceback" in errorText, False)
check("the log names why each was refused", all(reasonText in errorText for reasonText in ("for another sign-in", "not proved the address", "no contact matches", "another client", "is over", "another issuer", "no address", "not one contact holds", "not one contact names the account cyd-login", "the account is suspended")), True)
print("%d PASS, %d FAIL" % (caseCounts["PASS"], caseCounts["FAIL"]))
sys.exit(1 if caseCounts["FAIL"] else 0)
