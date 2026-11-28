import 'dart:convert';
import 'dart:typed_data';

import 'package:is_relative_path_vocabulary/is_relative_path_vocabulary.dart';

import 'file.dart';

/// [json] as a `Map<String, Object?>`, or a [FormatException] naming
/// [field].
Map<String, Object?> _object(Object? json, String field) => switch (json) {
  final Map<String, Object?> map => map,
  _ => throw FormatException('$field: not an object'),
};

/// [json] as a [String], or a [FormatException] naming [field].
String _string(Object? json, String field) => switch (json) {
  final String s => s,
  _ => throw FormatException('$field: not a string'),
};

/// [json] as base64-decoded bytes, or a [FormatException] naming [field].
Uint8List _base64(Object? json, String field) {
  final raw = _string(json, field);
  try {
    return base64Decode(raw);
  } on FormatException {
    throw FormatException('$field: not base64');
  }
}

/// [json] as a [bool], or a [FormatException] naming [field].
bool _bool(Object? json, String field) => switch (json) {
  final bool b => b,
  _ => throw FormatException('$field: not a bool'),
};

// FileText

Object? encodeFileText(FileText file) => {
  'path': encodeRelativePath(file.path),
  'text': file.text,
};

FileText decodeFileText(Object? json, [String field = 'file']) {
  final map = _object(json, field);
  return FileText(
    decodeRelativePath(map['path'], '$field.path'),
    _string(map['text'], '$field.text'),
  );
}

// FileRequest

Object? encodeFileRequest(FileRequest request) => switch (request) {
  ReadFileRequest(:final path) => {
    'kind': 'read',
    'path': encodeRelativePath(path),
  },
  ReadFileBytesRequest(:final path) => {
    'kind': 'readBytes',
    'path': encodeRelativePath(path),
  },
  WriteFileRequest(:final file) => {
    'kind': 'write',
    'file': encodeFileText(file),
  },
};

FileRequest decodeFileRequest(Object? json, [String field = 'fileRequest']) {
  final map = _object(json, field);
  // wire-ok: this is the wire; decodeX pairs with encodeX above
  return switch (map['kind']) {
    'read' => ReadFileRequest(decodeRelativePath(map['path'], '$field.path')),
    'readBytes' => ReadFileBytesRequest(
      decodeRelativePath(map['path'], '$field.path'),
    ),
    'write' => WriteFileRequest(decodeFileText(map['file'], '$field.file')),
    final other => throw FormatException(
      '$field.kind: not "read", "readBytes" or "write" ($other)',
    ),
  };
}

// ReadResult

Object? encodeReadResult(ReadResult result) => switch (result) {
  ReadText(:final text) => {'kind': 'text', 'text': text},
  ReadMissing() => {'kind': 'missing'},
};

ReadResult decodeReadResult(Object? json, [String field = 'readResult']) {
  final map = _object(json, field);
  // wire-ok: this is the wire; decodeX pairs with encodeX above
  return switch (map['kind']) {
    'text' => ReadText(_string(map['text'], '$field.text')),
    'missing' => const ReadMissing(),
    final other => throw FormatException(
      '$field.kind: not "text" or "missing" ($other)',
    ),
  };
}

// BytesReadResult

Object? encodeBytesReadResult(BytesReadResult result) => switch (result) {
  ReadBytes(:final bytes) => {'kind': 'bytes', 'base64': base64Encode(bytes)},
  ReadMissing() => {'kind': 'missing'},
};

BytesReadResult decodeBytesReadResult(
  Object? json, [
  String field = 'bytesReadResult',
]) {
  final map = _object(json, field);
  // wire-ok: this is the wire; decodeX pairs with encodeX above
  return switch (map['kind']) {
    'bytes' => ReadBytes(_base64(map['base64'], '$field.base64')),
    'missing' => const ReadMissing(),
    final other => throw FormatException(
      '$field.kind: not "bytes" or "missing" ($other)',
    ),
  };
}

// Wrote

Object? encodeWrote(Wrote wrote) => {'replaced': wrote.replaced};

Wrote decodeWrote(Object? json, [String field = 'wrote']) {
  final map = _object(json, field);
  return Wrote(replaced: _bool(map['replaced'], '$field.replaced'));
}
