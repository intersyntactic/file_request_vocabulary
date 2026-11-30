# Changelog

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
- Depends on `checked_json` ^0.5.0, `is_relative_path_vocabulary` ^0.2.0
  and `is_outcome_vocabulary` ^0.2.0.

## 0.1.0

- `FileText`, `FileRequest` (`ReadFileRequest`, `ReadFileBytesRequest`,
  `WriteFileRequest`), `ReadResult` (`ReadText`), `BytesReadResult`
  (`ReadBytes`), `ReadMissing` and `Wrote`, with their encode / decode
  functions, and the `ReadsAndWritesFiles` driver interface, moved
  unchanged from `is_effects` 0.20.0, JSON unchanged.
- `ReadsAndWritesFiles` no longer implements `CarriesOutActions`, which is
  gone.
