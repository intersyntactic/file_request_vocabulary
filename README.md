# is_file_request_vocabulary

Reading and writing files under a driver's root.

- `FileRequest` is what the airlock asks the file driver to do: read a file
  as text (`ReadFileRequest`), read it as bytes (`ReadFileBytesRequest`), or
  write text to it (`WriteFileRequest`, carrying a `FileText`).
- A text read finds `ReadText` or `ReadMissing`; a bytes read finds
  `ReadBytes` or `ReadMissing`. A write gives `Wrote`, saying whether a
  file was there before.
- `ReadsAndWritesFiles` is the driver interface. Each method returns an
  `Outcome` from `is_action_outcome_vocabulary`.

Paths are `RelativePath`s from `is_relative_path_vocabulary`. `encodeX` /
`decodeX` carry each type as JSON; bytes travel as base64. A decode throws
a `FormatException` naming the field.

It holds types and does nothing, and depends only on `dart:core`,
`dart:convert`, `dart:typed_data` and other vocabularies.
