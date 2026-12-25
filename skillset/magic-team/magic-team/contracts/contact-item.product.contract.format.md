---
maintainers: magic-librarian, magic-coordinator, human-owner
---
# contact-item.product — frontmatter contract

Normative contract: this file's own `# Contract` section, at its end. The document shape is the contacts store's own form, written by `AgentsTools.ContactsProducts.decl.include`. Read by the document validator, which the tooling runs.

## Contents

- Summary
- Contract
  - Keys
  - Value forms
  - Body
  - Rules

# Summary

One product, `contacts/products/<product-id>.md`. Recorded and changed with `--collect-product`, by the human-owner only.

# Contract

- Kind `contact-item.product`: store contacts, type word `product`.
- Filename: `contacts/products/<product-id>.md`. The id is lowercase letters, digits and hyphens, at most 64 characters, not starting with a hyphen.
- The writer writes no `document-contract` key. The kind is read from the file's place and its `type` key.
- A key the Keys table does not name is not part of this contract. How a stored document that does not match is treated is set by the validator's per-rule disposition, not here.
- The validator reads the Keys table, the Body and the unmarked Rules. A rule marked `[store]` needs more than the file to check. A rule marked `[judged]` is for a reader to judge.

## Keys

`presence`: `required` is present on every document of the kind. `optional` is present when it applies. `writer`: `member` is written by a member. `tooling` is written by the store, never by a member's hand.

| key | presence | writer | value form | rule |
|---|---|---|---|---|
| `type` | required | tooling | `literal product` | The record's kind, written whole by the store. |
| `product-id` | required | tooling | `text` | The product's id. Lowercase letters, digits and hyphens, at most 64 characters, not starting with a hyphen. |
| `name` | required | tooling | `text` | The product's name, at most 80 characters. |
| `summary` | optional | tooling | `text` | What the product is, at most 300 characters. |
| `confluence-space-key` | optional | tooling | `text` | Confluence space keys, letters and digits, comma-separated. |
| `jira-project-key` | optional | tooling | `text` | Jira project keys, capitals, digits and underscore, a capital first, comma-separated. |
| `links` | optional | tooling | `text` | HTTP or HTTPS URLs, no blank and no comma, comma-separated. |
| `docs` | optional | tooling | `item-names` | Vault item names the product documents. |
| `added-by` | required | tooling | `member` | Who recorded the product. |
| `added-at` | required | tooling | `date-time` | When it was recorded. |
| `document-contract` | optional | member | `literal contact-item.product` | Names this contract. The contacts writer writes none. |

## Value forms

- `literal` — exactly the text shown after it.
- `text` — free text on one line.
- `item-names` — bare item names, no folder, no `.md`, comma-separated, no brackets.
- `member` — one team member name, or `human-owner`.
- `date-time` — `YYYY-MM-DD HH:MM ±HHMM`, numeric offset, never a zone abbreviation.

## Body

- After the frontmatter: a `# Product: <product-id>` title line, a blank line, a `## Log` heading, then the dated log lines.
- A log line starts `- ` and holds a `date-time`, the acting member, and the change.

## Rules

- [store] A member never writes a key whose writer is `tooling`. The store writes the record whole.
- [store] Recording a product is the human-owner's. A member's call writes nothing.
- [store] The record is committed as every board and inbox write is.
- [judged] The `## Log` holds one dated line per change.
