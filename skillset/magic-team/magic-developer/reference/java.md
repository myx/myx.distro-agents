---
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
---
# Java

Read this for Java idiom and style axioms — independent of any single repository's own project conventions. [code-craft.md](code-craft.md) applies on top of this one for any Java code actually being written: straight-line, top-to-bottom, structure only where the code genuinely has structure.

## Why and scope

This reference lets a developer code to the rules and lets a reviewer check a diff against them, rule by rule, with a command. It is grounded in measured findings on the owner's two projects, `ae3.api` (424 files) and `ae3.sdk` (1052 files): 1476 non-test Java files, 243535 lines, all measured on 2026-12-22. Test folders were not measured; neither project holds JUnit-style tests.

Every rule carries a class, a count and a check:

- **Floor** — the code follows it today with 0 breaks. New code must follow it. `java-check.sh` must print nothing for it.
- **Standard** — the rule states what new code must do. Existing breaks are measured and listed in the proof; each break is a defect to fix when its file is next edited.
- **By eye** — no mechanical check exists. The rule is kept only where at least 95% of the code follows it.

`java-check.sh` (kept beside this file by the maintainer) runs the checks. A developer runs it on its own files before handing back; a reviewer runs it on a diff. It is bash 3.2, takes file paths as arguments, prints one line per finding as `path:line: rule-id: text`, exits 1 on any finding and 0 on none. Every check was proven red on a deliberately bad file with the macOS default awk ("awk version 20200816") and green on a good file, and it runs unchanged with gawk. A pattern written for it avoids alternation inside brackets and anchored groups, which that awk fails on without a message.

Every `path:line` below is from the owner's code, measured on 2026-12-22.

## Contents

- Allocation
- Language floors: streams, lambdas, Optional, var
- Imports
- Empty blocks and body layout
- Braces
- Performance
- Input and output
- Errors
- Reflection
- Runtime lookup
- Source-file launch
- Naming
- Layout and members
- Hygiene of new code

## Allocation

- **An immutable array/collection literal identical across every call is a `static final` field, never a fresh inline allocation per call.** A literal like `new String[]{"application/xhtml+xml"}` written inline inside a hot per-request/per-call method allocates the same fixed contents on every single invocation. That is needless garbage-collector pressure for zero benefit, since the contents never change. Hoist it to a `static final` field instead. Follow whatever sibling constant convention already exists in the same class/file/package (naming case, visibility) rather than inventing a new one. The correct pattern is often already sitting in the same file: a sibling `static final` constant the class itself references a few lines from the inline allocation.
- **Share one empty singleton or constant instead of allocating empties per call.** Evidence: `Transfer.EMPTY_BYTE_ARRAY`, `Transfer.EMPTY_STREAM`, `Transfer.EMPTY_READER` at `ae3.api/java/ru/myx/ae3/binary/Transfer.java:125`, `:139`, `:132`. Good example: `ae3.api/java/ru/myx/ae3/binary/NullBuffer.java`. Class: floor. Check: by eye; 0 counter-examples measured.

## Language floors: streams, lambdas, Optional, var

The code holds 0 stream calls, 0 `Optional`, 0 `var` declarations and 6 lambdas across 1476 files. Streams, `Optional` and `var` are floors. Lambdas are a standard with 6 breaks. New code introduces none of the four. A new stream, lambda, `Optional` or `var` is reported as a defect, not reviewed as a style.

- **Never use java.util.stream: no `.stream()` call and no `java.util.stream` import.** Evidence: 0 uses in 1476 files. Good example: `ae3.sdk/java/ru/myx/ae3/transfer/encoding/stream/Base64InputStream.java:58` reads with a fixed buffer in ordinary code. Check: `java-no-stream`, `awk '/^import[ \t]+java\.util\.stream\.|\.stream\(\)/ { print FILENAME ":" FNR }' file.java` (the script skips comment lines).
- **Never write a lambda; write the class or the loop instead.** Class: standard. Evidence: 6 sites tree-wide, every one a break to fix when its file is next edited: `ae3.api/java/ru/myx/ae3/binary/TransferTarget.java:152`, `ae3.api/java/ru/myx/ae3/e4/run/RunTaskBuilder.java:16`, `ae3.sdk/java/ru/myx/ae3/bs/VfsStoreNameHashLeafs.java:62`, `ae3.sdk/java/ru/myx/ae3/control/value/ValueSourceFloatingEx.java:46`, `ValueSourceLongEx.java:46`, `ValueSourceStringEx.java:46`. Check: `java-no-lambda`, `awk '/->/ { if ($0 !~ /^[ \t]*(\*|\/\/|\/\*)/) print FILENAME ":" FNR }' file.java` (the script also excludes `->` inside string literals).
- **Never use `Optional`; test null explicitly.** Evidence: 0 uses in 1476 files. Good example: `ae3.api/java/ru/myx/ae3/binary/NullBuffer.java:95` (`if (obj == null) {`). Check: `java-no-optional`, `awk '/(^|[^A-Za-z._])Optional[ \t.<]/ { if ($0 !~ /^[ \t]*(\*|\/\/|\/\*)/) print FILENAME ":" FNR }' file.java`.
- **Never declare a local with `var`; declare the type.** Evidence: 0 var declarations in 1476 files; the two earlier hits were string literals, now excluded by the check. Good example: every field and local in `ae3.api/java/ru/myx/ae3/base/NumberFormatter.java`. Check: `java-no-var`, `awk '/^[ \t]*var[ \t]+[A-Za-z_]/ { print FILENAME ":" FNR }' file.java` (the script also counts `{`, `;` and `(` immediately before `var`).

## Imports

- **Never use a wildcard import; import each used class by name.** Evidence: 0 wildcard imports in 1476 files. Good example: `ae3.sdk/java/ru/myx/ae3/transfer/encoding/stream/Base64InputStream.java:3-7`, four named imports. Check: `java-no-wildcard-import`, `awk '/^import[ \t]+[A-Za-z0-9_.]+\.\*/ { print FILENAME ":" FNR }' file.java`.

## Empty blocks and body layout

The owner's words, verbatim: "Empty block must have `// empty` comment". This covers every empty block of any kind: a one-line `{}` or a `{` line directly followed by a `}` line. Each holds the one comment line `// empty`, nothing else. His word wins over the measured text variety in the code. The Eclipse message he sees is "Empty block should be documented".

His second word, verbatim: "A blank line between the braces of a body is a syntax linter error." An empty body therefore holds its comment with no blank line between the braces.

The code does not hold these rules today; the counts below are the defects to fix, not a licence. Measured 2026-12-22, tree-wide: 31 bodies hold the exact `// empty`; 559 hold another comment (435 bare `//`, 87 `// ignore`, 27 `// prevent`, 8 `// read-only`, 1 `// TODO Auto-generated method stub`, 1 `// WRITE HERE **** xxx`); 367 hold a blank line plus the comment, the linter-error class; 4 hold two comments; 0 hold no comment at all. A line-count read of `// empty` gives 146; the body-count read gives 31, and the body shape is what the rule governs. The owner counted 32 exact and 133 other-text bodies (including `// ignore` 96, `// prevent` 27, `// read-only` 8); his count is by shape over the whole codebase, this one by body over the two trees, and the rule is his either way.

- **Give every empty block the one comment line `// empty`, and no other line.** Evidence: 930 breaks tree-wide (559 wrong comment text, 367 blank line between the braces, 4 two comments); 31 bodies already hold `// empty`. Good example: `ae3.sdk/java/ru/myx/ae3/transfer/encoding/stream/Base64InputStream.java:72` — `public void mark() {`, then `// empty`, then `}`. Check: `java-empty-block`, the script prints one finding per offending block at its opening line.

## Braces

- **Keep K&R braces; `else` and `catch` stay on the closing brace line.** Evidence: 0 counter-examples tree-wide (`} else {` and `} catch (...) {` are the form throughout). Good examples: `ae3.api/java/ru/myx/ae3/base/NumberFormatter.java:47` (`} else {`), `ae3.sdk/java/ru/myx/ae3/base/BaseTreeSet.java:56` (`} catch (final ... e) {`). Check: `java-k-r-braces`, `awk '{ t=$0; gsub(/^[ \t]+/,"",t); if (t ~ /^else|^catch/ && t !~ /^\*|^\/\//) print FILENAME ":" FNR }' file.java`.
- **Indent with tabs; never with spaces.** Evidence: 1430 of 1430 files with any indented code line use tabs, 0 use spaces (the 46 remaining files hold no indented line). Good example: `ae3.api/java/ru/myx/ae3/vfs/Storage.java:17`. Class: by eye, 100%. Check: `awk '/^ / { print FILENAME ":" FNR }' file.java`, run by eye — note that whitespace-only lines carry trailing spaces in this tree, so the raw line is not read as indentation.
- **Keep one blank line between members; never write two.** Evidence: 99.2% of 12744 declarations follow a blank; annotations stay glued to their declaration. Good example: `ae3.api/java/ru/myx/ae3/answer/Reply.java:220-225`. Class: by eye, 99.2%. Check: none; by eye.

## Performance

The owner's words, verbatim: "READ-ALL AND DO BYTES - IS THE DEATH SENTENCE, ESPECIALLY ON MEGABYTES+ INPUTS". The code is "multiple times faster then JDK" because the alternatives "die on GC and SYNCRONISATION". Every speed rule here serves those two deaths: garbage and synchronisation.

- **Never read a whole input into memory; read in bounded buffers.** Evidence: 2 breaks tree-wide (`ae3.sdk/java/ru/myx/ae3/binary/CopierPathComplete.java:126`, `ae3.sdk/java/ru/myx/ae3/bs/FileStoreNameHashLeafs.java:61`). Good example: `ae3.sdk/java/ru/myx/ae3/transfer/encoding/stream/Base64InputStream.java:17` holds `new byte[4096]` and reads into it at `:58`. Check: `java-no-read-all-bytes`, `awk '/readAllBytes\(|readAllLines\(/ { if ($0 !~ /^[ \t]*(\*|\/\/|\/\*)/) print FILENAME ":" FNR }' file.java`.
- **Name every buffer size as a documented `static final` constant.** Evidence: 4 tunables in `Transfer.java:59-118`, each with source tune key, default, min and max in its doc. Good example: `ae3.api/java/ru/myx/ae3/binary/Transfer.java:69` (`BUFFER_LARGE_MAX = 128 * 1024`). Class: by eye, 95% or more. Check: none.
- **Never concatenate strings inside a loop; build them outside the loop.** Evidence: 0 loop-concatenation methods in 16639 measured. Good example: the fixed-buffer reads in the stream package. Class: by eye, 95% or more. Check: none.
- **Never use `Objects` helpers (`Objects.requireNonNull`, `Objects.equals`); test directly.** Evidence: 0 uses in 1476 files. Good example: `ae3.api/java/ru/myx/ae3/binary/NullBuffer.java:95`. Check: `java-no-objects-helper`, `awk '/(^|[^A-Za-z_])Objects\./ { if ($0 !~ /^[ \t]*(\*|\/\/|\/\*)/) print FILENAME ":" FNR }' file.java`.

## Input and output

- **Convert a buffer to a stream or reader only where one is needed.** The owner's words, verbatim: "TransferBuffer may convert to InputStream WHEN APPROPRIATE". Evidence: conversions exist as named static factories (`Transfer.toStream`, `toReaderUtf8`), 0 blind conversions. Good example: `ae3.api/java/ru/myx/ae3/binary/Transfer.java:984` (`toStream(final TransferBuffer buf, final DataOutput out)`). Class: by eye. Check: none; by eye.
- **Give each codec and each I/O type its own implementation file.** Evidence: the encoding stream folder holds 11 files, 1549 lines, one codec family per file (B, Base64, Q, QuotedPrintable, Smtp, Bit7). Good example: `ae3.sdk/java/ru/myx/ae3/transfer/encoding/stream/` — 11 files, each `FilterInputStream` or `FilterOutputStream` over one encoding. Class: by eye. Check: none; by eye.
- **Never use `synchronized`, `volatile` or concurrent collections in ordinary code.** Evidence: 4.5% of files hold `synchronized`, 1 documented hot use; 18 `volatile` files, 11 `ConcurrentHashMap` files. Good example: `ae3.sdk/java/ru/myx/ae3/concurrent/CoarseDelayCache.java` is the measured hot case. Class: by eye, 95% or more. Check: none.

## Errors

- **Never catch `Throwable`; catch the specific exception.** The code holds 95 breaks tree-wide, every one `catch (final Throwable ...)`; they are defects to fix when their files are next edited. Good example: `ae3.api/java/ru/myx/ae3/binary/Transfer.java:171` catches `final InterruptedException`. Check: `java-no-throwable-catch`, `awk '/catch[ \t]*\([ \t]*(final[ \t]+)?Throwable/ { if ($0 !~ /^[ \t]*(\*|\/\/|\/\*)/) print FILENAME ":" FNR }' file.java`.
- **Never use exceptions for control flow; use asserts and state codes.** Evidence: 1865 asserts, `ExecStateCode` state codes. Good example: the `ExecStateCode` family under `ae3.api/java/ru/myx/ae3/exec/`. Class: by eye, 95% or more. Check: none.

## Reflection

- **Keep reflection to the framework edge; never call `Class.forName` in business code.** Evidence: 1 site tree-wide (`ae3.sdk/java/ru/myx/renderer/ecma/ModifierArgumentFunctionImport.java:63`), a break. Good example: `ae3.api/java/ru/myx/ae3/Engine.java` resolves its work through typed references, no reflective lookup. Check: `java-no-class-forname`, `awk '/Class\.forName\(/ { if ($0 !~ /^[ \t]*(\*|\/\/|\/\*)/) print FILENAME ":" FNR }' file.java`.
- **A reflection-mediated read is confirmed at the invocation, never at the declaration.** A method declared with the expected return type is the middle of the chain. Whether the value arrives also depends on the access check its call passes, and on the receiver it runs against.
- **A name-to-property layer is a link of its own, and it is not in `java.lang.reflect`.** Where a system maps a reflective method name onto a property a caller reads, that mapping is that system's own machinery. Confirm it in that system's source. The JDK's own getter mapping is `java.beans.Introspector`, in `java.desktop`, deriving `name` from `getName()` and `active` from `isActive()`. A record's component is the one name-and-accessor pair `java.lang.reflect` does hold, and it exists for records alone.

## Runtime lookup

- **A class absent at run time reports one of two errors, set by how it is reached.** A reference the class loader resolves when the running code first reaches it throws `NoClassDefFoundError`. The same class looked up by name at run time throws `ClassNotFoundException`, with no cause line after it. The first error carries a `Caused by: java.lang.ClassNotFoundException`.
- **Class resolution is lazy, so the linked route fails where the reference is reached, not where the class loads.** A reference inside a branch the code never enters is never resolved, and the run completes. The same reference in a method that is called throws `NoClassDefFoundError`.

## Source-file launch

- **A `package` declaration binds the path tail.** A source-launched file whose path tail does not match its package aborts, rc 1.
- **Siblings compile on demand, and only where referenced.** A `.java` file the program names is compiled from the derived source root. One it does not name is never read, so a broken sibling beside a working program is silent.
- **A sibling source shadows a classpath class of the same name.** The source wins, with no warning.
- **A source-launched class reaches a classpath class only through public members.** Anything less is an `IllegalAccessError` at run time, because the two sit in different loaders. A sibling source is in the same loader, so a package-private member there is reachable.
- **`--source` is required for a file not named `*.java` and honoured for one that is.** It sets the source level. It does not select source-file mode. A file not named `*.java` launched with no `--source` is refused as a class.
- **`new String(bytes, UTF_8)` and `Files.readString` are not interchangeable.** The first substitutes U+FFFD for a malformed sequence, the second throws `MalformedInputException`. Pick by whether the code mirrors a lenient or a strict reader.
- **`trim()` and `strip()` both leave a leading BOM.** U+FEFF is not whitespace to either, so a BOM-stripping step is its own line.
- **`--limit-modules` and source-file mode combine only where `jdk.compiler` is allowed.** Otherwise the run aborts rc 1 with `InternalError: Module jdk.compiler not in boot Layer`. The launcher needs `jdk.compiler`, and the limit excludes it. Listing that module works too, and makes `javax.tools` reachable to the program. Compile first, then run the class with `-cp`, and the limit then applies to the program.

## Naming

Measured on the 1476 non-test files (18,201 parameter occurrences, 16,640 methods). Each rule is by eye: no command can read a name's role. Each stands at 95% or more of the code.

- **Give a parameter its role's one name; never prefix it with `a`, `the`, `in` or `out`.** Evidence: 0 prefixed parameters in 18,201 occurrences. Good example: `ae3.api/java/ru/myx/ae3/exec/ExecProcess.java`, every parameter is a bare role word. Class: by eye, 100%. Check: none.
- **Name the execution context `ctx`, the call arguments `arguments`, a lookup key `key`, a stored value `value`.** Evidence: `ctx` 1921 against `context` 44 (97.8%); `arguments` 829 against `args` 8 (99.0%); `key` 441 against `k` 5 (98.9%); `value` 715 against `val` 28 (96.2%). Class: by eye, 96% to 99%. Check: none.
- **A method named `for…` wraps a value that exists; a method named `create…` constructs a new one.** Evidence: 72 of 72 `for…` methods wrap, none of the 278 `create…` methods wraps. Good example: `ae3.api/java/ru/myx/ae3/base/Base.java:531` (`forArray`). Class: by eye, 100%. Check: none.
- **Name a type exactly as its file.** Evidence: 1476 of 1476 files. Class: by eye, 100%. Check: none.

## Layout and members

- **Write the modifiers in the order `public static final`; never reorder them.** Evidence: `public static final` 2214 against 0 reordered; `private static final` 2572 against 60 other orders (97.7%). Class: by eye, 97%. Check: none.
- **Write arrays C-style, `String[] items`; never `String items[]`.** Evidence: 154 against 0. Class: by eye, 100%. Check: none.
- **Put one import on each line, sorted, in blank-line groups.** Evidence: 1026 of 1076 files with imports are sorted (95.4%). Class: by eye, 95%. Check: none.
- **Put static fields before instance fields.** Evidence: 121 of 127 sampled classes (95.3%). Class: by eye, 95%. Check: none.
- **Mark every real override with `@Override`, and never mark a method that overrides nothing.** Evidence: 12,462 `@Override` uses in 1137 files; the compiler rejects `@Override` on a method that overrides nothing. Known failure in new code: `public void mark()` declared over `InputStream`, which overrides nothing, because `InputStream.mark` takes an `int`. Write `public void mark(final int readLimit)` with `@Override` and an empty-block comment. Class: by eye, 100% in the sample; the compiler checks it. Check: none; the Eclipse error is the check.

## Hygiene of new code

These rules have a check and the old code breaks them. They bind new and edited code. Each break in old code is fixed when its file is next edited.

- **Never leave trailing whitespace on a line.** Class: standard. Evidence: 21,700 lines in 1195 of 1476 files break it today. Check: `java-no-trailing-whitespace`, `awk '/[ \t]+$/ { print FILENAME ":" FNR }' file.java`.
- **Use LF line endings; never CRLF.** Class: standard. Evidence: 61 of 1476 files hold CRLF today. Good example: every file in the encoding stream folder uses LF. Check: `java-no-crlf`, `awk '/\r$/ { print FILENAME ":" FNR }' file.java`.
