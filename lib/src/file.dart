import 'dart:convert';
import 'dart:typed_data';

import 'package:checked_json/checked_json.dart';
import 'package:is_relative_path_vocabulary/is_relative_path_vocabulary.dart';

/// [json] as a JSON object, or a [FormatException] saying it should have
/// been [what].
JsonObject _object(Object? json, String what) =>
    JsonObject.parse(json) ?? (throw FormatException('not $what'));

/// [text] for the file at [path]. The driver decides whether it may be
/// written, including whether [path] must stay within its root.
final class FileText {
  const FileText(this.path, this.text);

  final RelativePath path;
  final String text;

  JsonObject toJson() => .of({'path': path.toJson(), 'text': text});

  /// The file [json] holds, refusing any key but `path` and `text`.
  factory FileText.fromJson(Object? json) => _object(json, 'a file').strictly(
    (r) => FileText(
      r.parsed('path', RelativePath.parse, _aPath),
      r.string('text'),
    ),
  );
}

/// Which [FileRequest] a JSON object holds, named as on the wire.
enum _FileRequestKind { read, readBytes, write }

/// What the airlock asks the file driver to do: one case for each of
/// `ReadsAndWritesFiles`'s methods.
sealed class FileRequest {
  const FileRequest();

  JsonObject toJson() => switch (this) {
    ReadFileRequest(:final path) => .of({
      'kind': _FileRequestKind.read.name,
      'path': path.toJson(),
    }),
    ReadFileBytesRequest(:final path) => .of({
      'kind': _FileRequestKind.readBytes.name,
      'path': path.toJson(),
    }),
    WriteFileRequest(:final file) => .of({
      'kind': _FileRequestKind.write.name,
      'file': file.toJson(),
    }),
  };

  /// The request [json] holds, refusing an unknown `kind` and any key that
  /// kind does not have.
  factory FileRequest.fromJson(Object? json) =>
      _object(json, 'a file request').strictly(
        (r) => switch (r.oneOf('kind', _FileRequestKind.values, _name)) {
          _FileRequestKind.read => ReadFileRequest(
            r.parsed('path', RelativePath.parse, _aPath),
          ),
          _FileRequestKind.readBytes => ReadFileBytesRequest(
            r.parsed('path', RelativePath.parse, _aPath),
          ),
          _FileRequestKind.write => WriteFileRequest(
            r.decoded('file', FileText.fromJson),
          ),
        },
      );
}

final class ReadFileRequest extends FileRequest {
  const ReadFileRequest(this.path);

  final RelativePath path;
}

final class ReadFileBytesRequest extends FileRequest {
  const ReadFileBytesRequest(this.path);

  final RelativePath path;
}

final class WriteFileRequest extends FileRequest {
  const WriteFileRequest(this.file);

  final FileText file;
}

/// Which [ReadResult] a JSON object holds, named as on the wire.
enum _ReadResultKind { text, missing }

/// What a text read found.
sealed class ReadResult {
  const ReadResult();

  JsonObject toJson();

  /// The result [json] holds, refusing an unknown `kind` and any key that
  /// kind does not have.
  factory ReadResult.fromJson(Object? json) =>
      _object(json, 'a read result').strictly(
        (r) => switch (r.oneOf('kind', _ReadResultKind.values, _name)) {
          _ReadResultKind.text => ReadText(r.string('text')),
          _ReadResultKind.missing => const ReadMissing(),
        },
      );
}

final class ReadText extends ReadResult {
  const ReadText(this.text);

  final String text;

  @override
  JsonObject toJson() => .of({'kind': _ReadResultKind.text.name, 'text': text});
}

/// Which [BytesReadResult] a JSON object holds, named as on the wire.
enum _BytesReadResultKind { bytes, missing }

/// What a bytes read found.
sealed class BytesReadResult {
  const BytesReadResult();

  JsonObject toJson();

  /// The result [json] holds, refusing an unknown `kind`, any key that kind
  /// does not have, and bytes that are not base64.
  factory BytesReadResult.fromJson(Object? json) =>
      _object(json, 'a bytes read result').strictly(
        (r) => switch (r.oneOf('kind', _BytesReadResultKind.values, _name)) {
          _BytesReadResultKind.bytes => ReadBytes(
            r.parsed('base64', _base64OrNull, 'base64'),
          ),
          _BytesReadResultKind.missing => const ReadMissing(),
        },
      );
}

/// The file's exact bytes, such as a .docx's zip. On the wire as base64.
final class ReadBytes extends BytesReadResult {
  const ReadBytes(this.bytes);

  final Uint8List bytes;

  @override
  JsonObject toJson() => .of({
    'kind': _BytesReadResultKind.bytes.name,
    'base64': base64Encode(bytes),
  });
}

/// No file at the path; what either kind of read can find.
final class ReadMissing implements ReadResult, BytesReadResult {
  const ReadMissing();

  @override
  JsonObject toJson() => .of({'kind': _ReadResultKind.missing.name});
}

/// Written; [replaced] when a file was there before.
final class Wrote {
  const Wrote({required this.replaced});

  final bool replaced;

  JsonObject toJson() => .of({'replaced': replaced});

  /// What [json] says was written, refusing any key but `replaced`.
  factory Wrote.fromJson(Object? json) => _object(
    json,
    'a write result',
  ).strictly((r) => Wrote(replaced: r.boolean('replaced')));
}

String _name(Enum kind) => kind.name;

/// [text] base64-decoded, or null when it is not base64.
Uint8List? _base64OrNull(String text) {
  try {
    return base64Decode(text);
  } on FormatException {
    return null;
  }
}

/// What a `path` field holds, as a refusal says it.
const _aPath = 'a normalised relative path';
