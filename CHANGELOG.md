# Changelog

## 0.10.0

- **Breaking:** requires is_outcome_vocabulary `^0.6.0`, whose
  `WhatWouldFixIt` has a fourth case, `getApproval`. `ReadsAndWritesFiles`
  returns that package's `Outcome`, so a caller moves to it with this
  release, and a switch over the enum must handle the new case. The
  requests, results and grant entries here are read and written as before.

## 0.9.0

- Requires is_trajectory_os_user_vocabulary `^0.4.0`, where a numbered
  suit's name starts with its agency: `<agency>-suit-<n>`, n from 1 to 999.
  A grant, serving or stopped entry naming a suit without an agency, such
  as `suit-3`, is now refused, naming `suit`; `root` is unchanged.

## 0.8.0

- Requires is_trajectory_os_user_vocabulary `^0.3.0` in place of
  is_pool_user_vocabulary, which it renames. `Suit` from the two packages
  are different types, so a caller moves to the new one with this release.
  What is read and written is unchanged.
- Requires is_relative_path_vocabulary `^0.2.2`, whose `RelativePath(raw)`
  refuses a noncharacter. Before, a path built in code could hold one, and
  `toJson` on a `FileText` or a request with that path threw. Such a path
  in JSON was already refused.

## 0.7.1

- A text read result with `charactersReplaced` true and no U+FFFD in its
  text is refused, naming `charactersReplaced`: a replacement always leaves
  one, so no driver writes such a record.
- The README says a string checked_json refuses on the way in is named by
  position among the sorted keys (`{0}{1}`).

## 0.7.0

- Requires checked_json `^0.7.4`, is_outcome_vocabulary `^0.5.0`, and
  is_node_vocabulary `^0.1.0` in place of is_shapes, which it renames.
- `FileText` refuses text holding a noncharacter (U+FDD0 to U+FDEF, U+FFFE
  and U+FFFF in any plane) as it already refused a lone surrogate, so
  `toJson` never throws: `FileText(...)` with an `ArgumentError`,
  `fromJson` with the `JsonFieldException` checked_json now raises.
- `ReadText` has no public constructor.
  `ReadText.replacingNonInterchangeCharacters(text)` puts U+FFFD in place
  of each lone surrogate and noncharacter, which a file read as UTF-8 can
  hold but JSON may not carry, and sets `charactersReplaced` when it
  replaced any, so writing the text back would change the file. On the wire
  as `"charactersReplaced"`, always present; a read result without it is
  refused.
- A string checked_json refuses on the way in is named by position among
  the sorted keys (`{0}{1}`), not as `file.text`.
- Keys are written sorted, so every body's JSON bytes change order.

## 0.6.1

- Requires is_outcome_vocabulary `^0.4.0`, whose `NothingRan` and
  `StoppedPartway` can say what would fix them. Nothing here changes.

## 0.6.0

- Requires checked_json `^0.6.0` and is_outcome_vocabulary `^0.3.0`. A
  refusal now names the whole path from where the read began
  (`file.text`), and a value with a key its decoder doesn't read is refused
  by the object holding it (`file`, or empty for the outermost) and a count,
  never by the sender's key. `JsonFieldException.field` is gone; read
  `e.path`. A package on checked_json 0.5 or is_outcome_vocabulary 0.2
  can't resolve with this one.

## 0.5.0

- Requires is_outcome_vocabulary `^0.2.0`, which no longer exports
  `ProgramMessage` and whose `Outcome` writes and reads its own JSON
  (`toJson`, `fromJson`). `ReadsAndWritesFiles` is unchanged; a package on
  is_outcome_vocabulary 0.1 can't resolve with this one.

## 0.4.0

- Requires is_pool_user_vocabulary `^0.2.0`, where `Suit` is sealed: a
  `PooledSuit` (`suit-<n>`) or `OneUser.root`, the one user of a box with
  no pools. A grant, serving or stopped entry may now name `root`, and a
  refused suit says `a suit: suit-<n> or root`. The bytes of every entry
  for a pooled suit are unchanged.

## 0.3.0

- The logbook entries that carry a file grant: `FileGrantEntryKind`
  names the four kinds; `FileRequestGranted`, `FileRequestTaken`,
  `FileDriverServing` and `FileDriverStopped` are their bodies, with `Run`
  and `ServiceResult`. Each writes the same JSON the airlock and
  is_file_driver wrote with their own copies, and `fromJson` is strict.
- Depends on is_pool_user_vocabulary (`Suit`) and is_shapes (`EntryId`).

## 0.2.1

- `FileText.fromJson` refuses `text` with a lone (unpaired) UTF-16
  surrogate, with a `JsonFieldException` naming `text` (`file.text` inside
  a write request). UTF-8 encoding would quietly write U+FFFD in its
  place, so the file on disk would differ from the text that was asked
  for. A correctly paired surrogate, such as an emoji, is still text, and
  so is a NUL.
- `FileText(path, text)` throws an `ArgumentError` for the same text. It
  is no longer a `const` constructor.
- Depends on `is_relative_path_vocabulary` ^0.2.1, whose `RelativePath`
  refuses a NUL or a lone surrogate in a path.

## 0.2.0

- Breaking: the free `encodeX` / `decodeX` functions are gone. `FileText`,
  `FileRequest`, `ReadResult`, `BytesReadResult` and `Wrote` each have
  their own `toJson`, returning a `JsonObject`, and their own
  `fromJson(Object?)`. `ReadMissing.toJson` serves both read results.
- Breaking, on the wire: `fromJson` refuses any key the type does not
  have, so a misspelt field is an error, not a field quietly missing.
  The sealed ones switch on `kind`, refuse an unknown one, and refuse a
  key that belongs to another kind.
- Breaking, on the wire: a path not in normal form (`./a.txt`, `a//b`) is
  refused, not normalised, by `is_relative_path_vocabulary` 0.2.0's
  `RelativePath.parse`. What `toJson` writes is unchanged.
- A refusal is a `JsonFieldException` naming the field by its path, such
  as `file.text`.
- Depends on `checked_json` ^0.5.0 and `is_relative_path_vocabulary`
  ^0.2.0.

## 0.1.0

- `FileText`, `FileRequest` (`ReadFileRequest`, `ReadFileBytesRequest`,
  `WriteFileRequest`), `ReadResult` (`ReadText`), `BytesReadResult`
  (`ReadBytes`), `ReadMissing` and `Wrote`, with their encode / decode
  functions, and the `ReadsAndWritesFiles` driver interface, moved
  unchanged from `is_effects` 0.20.0, JSON unchanged.
- `ReadsAndWritesFiles` no longer implements `CarriesOutActions`, which is
  gone.
