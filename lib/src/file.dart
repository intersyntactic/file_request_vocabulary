import 'dart:convert';
import 'dart:typed_data';

import 'package:checked_json/checked_json.dart';
import 'package:is_relative_path_vocabulary/is_relative_path_vocabulary.dart';

/// [json] as a JSON object, or a [FormatException] saying it should have
/// been [what].
JsonObject _object(Object? json, String what) =>
    JsonObject.parse(json) ?? (throw FormatException('not $what'));

/// [text] for the file at [path]. The driver decides whether it may be
/// written, including whether [path] must stay within its root. [text]
/// never holds a lone surrogate, which UTF-8 encoding would write to disk
/// as U+FFFD, so what is written is exactly what was asked for. Nor does it
/// hold a noncharacter (U+FDD0 to U+FDEF, U+FFFE and U+FFFF in any plane),
/// which a file may hold but JSON may not carry, so [toJson] never throws.
final class FileText {
  /// [text], written in code, for [path]; text with a lone surrogate or a
  /// noncharacter is an [ArgumentError]. Text from outside goes through
  /// [fromJson].
  factory FileText(RelativePath path, String text) => _jsonCanCarry(text)
      ? FileText._(path, text)
      : throw ArgumentError('has a lone surrogate or a noncharacter', 'text');

  const FileText._(this.path, this.text);

  final RelativePath path;
  final String text;

  JsonObject toJson() => .of({'path': path.toJson(), 'text': text});

  /// The file [json] holds, refusing any key but `path` and `text`. A
  /// [JsonObject] holds no lone surrogate or noncharacter, so neither can
  /// reach `text` from here.
  factory FileText.fromJson(Object? json) => _object(json, 'a file').strictly(
    (r) => FileText._(
      r.parsed('path', RelativePath.parse, _aPath),
      r.string('text'),
    ),
  );
}

/// Whether JSON can carry [text]: it holds no lone surrogate (every high
/// surrogate is followed by a low one, and every low one follows a high
/// one) and no noncharacter, as checked_json's `JsonObject` requires.
bool _jsonCanCarry(String text) {
  for (var i = 0; i < text.length; i++) {
    final unit = text.codeUnitAt(i);
    if (_isLowSurrogate(unit)) return false;
    final int point;
    if (_isHighSurrogate(unit)) {
      if (i + 1 == text.length || !_isLowSurrogate(text.codeUnitAt(i + 1))) {
        return false;
      }
      point =
          0x10000 + ((unit - 0xD800) << 10) + (text.codeUnitAt(i + 1) - 0xDC00);
      i++;
    } else {
      point = unit;
    }
    if (_isNoncharacter(point)) return false;
  }
  return true;
}

/// U+FDD0 to U+FDEF, and the last two code points of every plane.
bool _isNoncharacter(int point) =>
    (point >= 0xFDD0 && point <= 0xFDEF) || point & 0xFFFE == 0xFFFE;

bool _isHighSurrogate(int unit) => unit >= 0xD800 && unit <= 0xDBFF;

bool _isLowSurrogate(int unit) => unit >= 0xDC00 && unit <= 0xDFFF;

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
          _ReadResultKind.text => ReadText._(r.string('text')),
          _ReadResultKind.missing => const ReadMissing(),
        },
      );
}

/// A file's text, as read. It holds no lone surrogate or noncharacter, so
/// [toJson] never throws; a file whose text holds one has no [ReadText].
final class ReadText extends ReadResult {
  const ReadText._(this.text);

  final String text;

  /// [text] as read from a file; null when it holds a lone surrogate or a
  /// noncharacter (U+FDD0 to U+FDEF, U+FFFE and U+FFFF in any plane), which
  /// JSON may not carry. A noncharacter is valid UTF-8, so a file can hold
  /// one: the driver keeps what it read by putting U+FFFD in place of each
  /// such character before calling this.
  static ReadText? parse(String text) =>
      _jsonCanCarry(text) ? ReadText._(text) : null;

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
            r.parsed('base64', _base64OrNull, const WantedPhrase('base64')),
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
const _aPath = WantedPhrase('a normalised relative path');
