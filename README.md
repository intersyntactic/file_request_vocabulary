# is_file_request_vocabulary

Reading and writing files under a driver's root.

- `FileRequest` is what the airlock asks the file driver to do: read a file
  as text (`ReadFileRequest`), read it as bytes (`ReadFileBytesRequest`), or
  write text to it (`WriteFileRequest`, carrying a `FileText`).
- A text read finds `ReadText` or `ReadMissing`; a bytes read finds
  `ReadBytes` or `ReadMissing`. A write gives `Wrote`, saying whether a
  file was there before.
- `ReadsAndWritesFiles` is the driver interface. Each method returns an
  `Outcome` from `is_outcome_vocabulary`.

A file grant travels through the logbook as four kinds of entry, named by
`FileGrantEntryKind`:

- `FileRequestGranted`: the airlock grants a `FileRequest` for a proposal,
  naming the `Suit` whose driver carries it out.
- `FileRequestTaken`: that suit's driver has taken the grant.
- `FileDriverServing` and `FileDriverStopped`: a driver's `Run` (systemd's
  `$INVOCATION_ID`) has started taking grants for its suit, and has ended,
  with systemd's `ServiceResult`.

`FileRequestGranted.addressIn` reads only a grant's `proposed` and `suit`,
so a driver can answer a grant for its suit even when `fromJson` refuses
the rest.

Paths are `RelativePath`s from `is_relative_path_vocabulary`. Each type
turns into JSON with its own `toJson` and back with its own `fromJson`;
bytes travel as base64. `fromJson` is strict: it refuses an unknown `kind`,
any key the type (or that kind) does not have, and a path not in normal
form, throwing a `JsonFieldException` that names the field (`file.text`).
A string checked_json refuses on the way in, one holding a lone surrogate
or a noncharacter, is named instead by its position among the sorted keys
(`{0}{1}`), so the refusal never repeats a key the sender wrote.

It holds types and does nothing, and depends only on `dart:core`,
`dart:convert`, `dart:typed_data`, `checked_json` and other vocabularies
(`is_node_vocabulary` for `EntryId`).
