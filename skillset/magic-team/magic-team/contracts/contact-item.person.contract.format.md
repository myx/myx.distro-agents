---
maintainers: magic-librarian, magic-coordinator, human-owner
---
# contact-item.person — frontmatter contract

Normative contract: this file's own `# Contract` section, at its end. The document shape is the contacts store's own form, written by `AgentsTools.ContactsRecord.decl.include`. Read by the document validator, which the tooling runs.

## Contents

- Summary
- Contract
  - Keys
  - Value forms
  - Body
  - Rules

# Summary

One contact person, `contacts/persons/<contact-id>.md`. Collected and merged with `--collect-contact`.

# Contract

- Kind `contact-item.person`: store contacts, type word `contact`.
- Filename: `contacts/persons/<contact-id>.md`. The id is lowercase letters, digits and hyphens, at most 64 characters, not starting with a hyphen.
- The writer writes no `document-contract` key. The kind is read from the file's place and its `type` key.
- A key the Keys table does not name is not part of this contract. How a stored document that does not match is treated is set by the validator's per-rule disposition, not here.
- The validator reads the Keys table, the Body and the unmarked Rules. A rule marked `[store]` needs more than the file to check. A rule marked `[judged]` is for a reader to judge.

## Keys

`presence`: `required` is present on every document of the kind. `optional` is present when it applies. `writer`: `member` is written by a member. `tooling` is written by the store, never by a member's hand.

| key | presence | writer | value form | rule |
|---|---|---|---|---|
| `type` | required | tooling | `literal contact` | The record's kind, written whole by the store. |
| `contact-id` | required | tooling | `text` | The person's id. Lowercase letters, digits and hyphens, at most 64 characters, not starting with a hyphen. |
| `display-name` | optional | tooling | `text` | The name shown. |
| `organisation` | optional | tooling | `text` | The id of the recorded organisation the person belongs to. |
| `role` | optional | tooling | `text` | The person's role. |
| `relationship` | optional | tooling | `text` | How the team knows the person. |
| `is-owner` | optional | tooling | `enum yes, no` | `yes` marks the owner. |
| `is-suspended` | optional | tooling | `enum yes, no` | `yes` lets the person sign in nowhere, and every tier counts as none. The record stays. |
| `tier` | optional | tooling | `enum tier-moot, tier-contact, tier-client, tier-admin, tier-owner` | The contact tier, the five words lowest first. |
| `scope-tiers` | optional | tooling | `text` | A comma list of `word=tier`, one entry a scope. |
| `reached-by` | optional | tooling | `members` | The members that hold the contact. |
| `slack-id` | optional | tooling | `text` | Slack ids, each `<team>:<id>`. |
| `slack-handle` | optional | tooling | `text` | Slack handles, each `<team>:@<handle>`. |
| `slack-conversation` | optional | tooling | `text` | Slack conversations, each `<team>:<id>`. |
| `email` | optional | tooling | `text` | E-mail addresses, comma-separated. |
| `keywords` | optional | tooling | `text` | A comma list of keywords, as `x:user-id:1007`. The service that reads a keyword gives it its meaning. |
| `how-to-meet` | optional | tooling | `text` | How to reach the person. |
| `language` | optional | tooling | `word` | The language the person prefers, as `en` or `pt-br`. |
| `allows` | optional | tooling | `text` | Standing grants, one `contact:<tool>:<target>:<granted by>:<time>` entry a list item. |
| `document-contract` | optional | member | `literal contact-item.person` | Names this contract. The contacts writer writes none. |

## Value forms

- `literal` — exactly the text shown after it.
- `text` — free text on one line.
- `enum` — one of the values listed after it.
- `members` — comma-separated member names.
- `word` — one word, no space.

## Body

- After the frontmatter: a `# Contact: <name-or-id>` title line, a blank line, a `## Log` heading, then the dated log lines.
- A log line starts `- ` and holds a `date-time`, the acting member, and the change.

## Rules

- [store] A member never writes a key whose writer is `tooling`. The store writes the record whole.
- [store] The tier and each scope tier are the human-owner's to set. A member's call carrying one writes nothing and asks him.
- [store] The keywords are the human-owner's to set. A member's call carrying one is refused.
- [store] The admins in the Hub and the human-owner write `is-suspended`. Neither writes it for the contact with `is-owner: yes`.
- [store] The record is committed as every board and inbox write is.
- [judged] The `## Log` holds one dated line per change.
