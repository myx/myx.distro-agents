#!/usr/bin/env python3
## Fetches one full RFC822 message by UID and writes its raw bytes to stdout, by imaplib: EXAMINE is read-only and BODY.PEEK[] sets no Seen flag.
## Credentials arrive through the environment only, never argv; exit 0 fetched, 2 connection or protocol failure, 3 FETCH refused, 4 no such UID.
## Why imaplib and not curl: MAGIC.md, section sh-lib/email/AgentsImapFetchMessage.py.

import os
import sys
import imaplib


def fail(code, message):
    sys.stderr.write("%s\n" % message)
    raise SystemExit(code)


host = os.environ.get("AGENTS_IMAP_HOST", "").strip()
user = os.environ.get("AGENTS_IMAP_USER", "").strip()
password = os.environ.get("AGENTS_IMAP_PASS", "")
mailbox = os.environ.get("AGENTS_IMAP_MAILBOX", "").strip() or "INBOX"
uid = os.environ.get("AGENTS_IMAP_UID", "").strip()

if not host or not user or not password:
    fail(2, "AgentsImapFetchMessage: IMAP host/user/password not supplied in the environment")
if not uid.isdigit():
    fail(2, "AgentsImapFetchMessage: AGENTS_IMAP_UID must be a bare numeric UID, got: %r" % uid)

try:
    connection = imaplib.IMAP4_SSL(host)
except Exception as error:
    fail(2, "AgentsImapFetchMessage: cannot connect to imaps://%s -- %s" % (host, error))

try:
    try:
        connection.login(user, password)
    except Exception as error:
        fail(2, "AgentsImapFetchMessage: login failed for %s on imaps://%s -- %s" % (user, host, error))

    ## readonly=True is EXAMINE, not SELECT: the server refuses to change flags, so a read cannot mark Seen.
    status, _ = connection.select(mailbox, readonly=True)
    if status != "OK":
        fail(3, "AgentsImapFetchMessage: EXAMINE %s refused on imaps://%s" % (mailbox, host))

    try:
        status, parts = connection.uid("FETCH", uid, "(BODY.PEEK[])")
    except Exception as error:
        fail(3, "AgentsImapFetchMessage: UID FETCH %s failed on imaps://%s/%s -- %s" % (uid, host, mailbox, error))

    if status != "OK":
        fail(3, "AgentsImapFetchMessage: UID FETCH %s returned %s on imaps://%s/%s" % (uid, status, host, mailbox))

    ## A missing UID is an OK response with no literal part (imaplib renders [None]): no such message, its own exit code, never an empty fetch.
    body = None
    for part in parts or []:
        if isinstance(part, tuple) and len(part) > 1 and part[1] is not None:
            body = part[1]
            break

    if body is None:
        fail(4, "AgentsImapFetchMessage: UID %s does not exist in %s on imaps://%s" % (uid, mailbox, host))

    sys.stdout.buffer.write(body)
    sys.stdout.buffer.flush()
finally:
    try:
        connection.logout()
    except Exception:
        pass
