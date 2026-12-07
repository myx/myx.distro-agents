#!/usr/bin/env python3
## AgentsImapSweepFetch.py -- the email read of the session-context scan in one IMAP session: login, EXAMINE, UID SEARCH, then a UID FETCH per message.
## Read-only as AgentsImapFetchMessage.py; credentials by environment only; environment and exit statuses: MAGIC.md, section sh-lib/email/AgentsImapSweepFetch.py.

import os
import re
import sys
import imaplib


def fail(code, message):
    sys.stderr.write("%s\n" % message)
    raise SystemExit(code)


host = os.environ.get("AGENTS_IMAP_HOST", "").strip()
user = os.environ.get("AGENTS_IMAP_USER", "").strip()
password = os.environ.get("AGENTS_IMAP_PASS", "")
mailbox = os.environ.get("AGENTS_IMAP_MAILBOX", "").strip() or "INBOX"
since = os.environ.get("AGENTS_IMAP_SINCE", "").strip()
maxText = os.environ.get("AGENTS_IMAP_MAX", "").strip()
outDir = os.environ.get("AGENTS_IMAP_OUT_DIR", "").strip()
afterText = os.environ.get("AGENTS_IMAP_AFTER_UID", "").strip()
skipUids = set(u for u in os.environ.get("AGENTS_IMAP_SKIP_UIDS", "").split() if u.isdigit())
afterUid = int(afterText) if afterText.isdigit() else 0

if not host or not user or not password:
    fail(2, "AgentsImapSweepFetch: IMAP host/user/password not supplied in the environment")
if since and not re.match(r"^[0-9]{1,2}-(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)-[0-9]{4}$", since):
    fail(2, "AgentsImapSweepFetch: AGENTS_IMAP_SINCE must be dd-Mon-yyyy, got: %r" % since)
if not maxText.isdigit():
    fail(2, "AgentsImapSweepFetch: AGENTS_IMAP_MAX must be a count, got: %r" % maxText)
if not outDir or not os.path.isdir(outDir):
    fail(2, "AgentsImapSweepFetch: AGENTS_IMAP_OUT_DIR is not a directory: %r" % outDir)
maxFetch = int(maxText)

try:
    connection = imaplib.IMAP4_SSL(host)
except Exception as error:
    fail(2, "AgentsImapSweepFetch: cannot connect to imaps://%s -- %s" % (host, error))

try:
    try:
        connection.login(user, password)
    except Exception as error:
        fail(2, "AgentsImapSweepFetch: login failed for %s on imaps://%s -- %s" % (user, host, error))

    status, _ = connection.select(mailbox, readonly=True)
    if status != "OK":
        fail(2, "AgentsImapSweepFetch: EXAMINE %s refused on imaps://%s" % (mailbox, host))

    criteria = ["UNSEEN"]
    if since:
        criteria += ["SINCE", since]
    try:
        status, data = connection.uid("SEARCH", None, *criteria)
    except Exception as error:
        fail(2, "AgentsImapSweepFetch: UID SEARCH %s failed on imaps://%s/%s -- %s" % (" ".join(criteria), host, mailbox, error))
    if status != "OK":
        fail(2, "AgentsImapSweepFetch: UID SEARCH %s returned %s on imaps://%s/%s" % (" ".join(criteria), status, host, mailbox))
    uids = []
    for part in data or []:
        if isinstance(part, bytes):
            part = part.decode("ascii", "replace")
        if part:
            uids += [u for u in part.split() if u.isdigit()]
    sys.stdout.write("* SEARCH%s\n" % "".join(" " + u for u in uids))
    sys.stdout.flush()

    for uid in [u for u in uids if int(u) > afterUid and u not in skipUids][:maxFetch]:
        try:
            status, parts = connection.uid("FETCH", uid, "(BODY.PEEK[])")
        except (imaplib.IMAP4.abort, OSError) as error:
            ## A broken session leaves every UID still to come without an .rc file, which the scan states as not read.
            sys.stderr.write("AgentsImapSweepFetch: the session broke at UID %s on imaps://%s/%s -- %s\n" % (uid, host, mailbox, error))
            break
        except Exception as error:
            sys.stderr.write("AgentsImapSweepFetch: UID FETCH %s failed on imaps://%s/%s -- %s\n" % (uid, host, mailbox, error))
            status, parts = "NO", None
        code = 3
        if status == "OK":
            body = None
            for part in parts or []:
                if isinstance(part, tuple) and len(part) > 1 and part[1] is not None:
                    body = part[1]
                    break
            if body is None:
                code = 4
            else:
                with open(os.path.join(outDir, uid + ".eml"), "wb") as handle:
                    handle.write(body)
                code = 0
        with open(os.path.join(outDir, uid + ".rc"), "w") as handle:
            handle.write("%d\n" % code)
finally:
    try:
        connection.logout()
    except Exception:
        pass
