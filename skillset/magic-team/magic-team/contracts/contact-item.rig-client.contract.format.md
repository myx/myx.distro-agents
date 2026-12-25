---
maintainers: magic-librarian, magic-coordinator, human-owner
---
# contact-item.rig-client — frontmatter contract

Normative contract: this file's own `# Contract` section, at its end. The document shape is the contacts store's own form, written by `AgentsTools.ContactsRigClients.decl.include`. Read by the document validator, which the tooling runs.

## Contents

- Summary
- Contract
  - Keys
  - Value forms
  - Body
  - Rules

# Summary

One rig client, `contacts/rig-clients/<client-id>.md`. Registered and revoked by the human-owner only.

# Contract

- Kind `contact-item.rig-client`: store contacts, type word `rig-client`.
- Filename: `contacts/rig-clients/<client-id>.md`. The id is the contact's id, a hyphen, and the workspace label's slug.
- The writer writes no `document-contract` key. The kind is read from the file's place and its `type` key.
- A key the Keys table does not name is not part of this contract. How a stored document that does not match is treated is set by the validator's per-rule disposition, not here.
- The validator reads the Keys table, the Body and the unmarked Rules. A rule marked `[store]` needs more than the file to check. A rule marked `[judged]` is for a reader to judge.

## Keys

`presence`: `required` is present on every document of the kind. `optional` is present when it applies. `writer`: `member` is written by a member. `tooling` is written by the store, never by a member's hand.

| key | presence | writer | value form | rule |
|---|---|---|---|---|
| `type` | required | tooling | `literal rig-client` | The record's kind, written whole by the store. |
| `client-id` | required | tooling | `text` | The client id, lowercase letters, digits and hyphens. |
| `contact-id` | required | tooling | `text` | The id of the contact this client belongs to. |
| `workspace` | required | tooling | `text` | The workspace label, at most 80 characters. |
| `fingerprint` | required | tooling | `text` | The key's SHA256 fingerprint, as `SHA256:<base64>`. |
| `public-key` | required | tooling | `text` | The public key line, `ssh-ed25519 <key>`. |
| `state` | required | tooling | `enum active, revoked` | The client's state. |
| `access` | optional | tooling | `text` | What the client may reach, at most 300 characters. |
| `note` | optional | tooling | `text` | A standing note, at most 300 characters. |
| `added-by` | required | tooling | `member` | Who registered the client. |
| `added-at` | required | tooling | `date-time` | When it was registered. |
| `document-contract` | optional | member | `literal contact-item.rig-client` | Names this contract. The contacts writer writes none. |

## Value forms

- `literal` — exactly the text shown after it.
- `text` — free text on one line.
- `enum` — one of the values listed after it.
- `member` — one team member name, or `human-owner`.
- `date-time` — `YYYY-MM-DD HH:MM ±HHMM`, numeric offset, never a zone abbreviation.

## Body

- After the frontmatter: a `# Rig client: <client-id>` title line, a blank line, a `## Log` heading, then the dated log lines.
- A log line starts `- ` and holds a `date-time`, the acting member, and the change.

## Rules

- [store] A member never writes a key whose writer is `tooling`. The store writes the record whole.
- [store] Registering or revoking a rig client is the human-owner's. A member's call writes nothing.
- [store] The record is committed as every board and inbox write is.
- [judged] The `## Log` holds one dated line per change.
