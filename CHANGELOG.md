# Changelog

## 0.1.0

- `FileText`, `FileRequest` (`ReadFileRequest`, `ReadFileBytesRequest`,
  `WriteFileRequest`), `ReadResult` (`ReadText`), `BytesReadResult`
  (`ReadBytes`), `ReadMissing` and `Wrote`, with their encode / decode
  functions, and the `ReadsAndWritesFiles` driver interface, moved
  unchanged from `is_effects` 0.20.0, JSON unchanged.
- `ReadsAndWritesFiles` no longer implements `CarriesOutActions`, which is
  gone.
