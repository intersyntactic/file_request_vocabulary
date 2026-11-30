import 'dart:typed_data';

import 'package:checked_json/checked_json.dart';
import 'package:is_file_request_vocabulary/is_file_request_vocabulary.dart';
import 'package:is_relative_path_vocabulary/is_relative_path_vocabulary.dart';
import 'package:test/test.dart';

/// A [JsonFieldException] naming [field].
Matcher refusesField(String field) =>
    throwsA(isA<JsonFieldException>().having((e) => e.field, 'field', field));

void main() {
  group('FileText', () {
    test('round-trips', () {
      final file = FileText(RelativePath('a.txt'), 'hello');
      final decoded = FileText.fromJson(file.toJson());
      expect(decoded.path, file.path);
      expect(decoded.text, file.text);
    });

    test('refuses a missing field, naming it', () {
      expect(() => FileText.fromJson({'path': 'a.txt'}), refusesField('text'));
    });

    test('refuses an unknown key, naming it', () {
      expect(
        () => FileText.fromJson({'path': 'a', 'text': 'hi', 'mode': 'x'}),
        refusesField('mode'),
      );
    });

    test('refuses what is not an object', () {
      expect(() => FileText.fromJson('a.txt'), throwsFormatException);
    });
  });

  group('ReadResult', () {
    test('round-trips ReadText', () {
      final decoded = ReadResult.fromJson(const ReadText('hi').toJson());
      expect(decoded, isA<ReadText>().having((r) => r.text, 'text', 'hi'));
    });

    test('round-trips ReadMissing', () {
      expect(
        ReadResult.fromJson(const ReadMissing().toJson()),
        isA<ReadMissing>(),
      );
    });

    test('refuses an unknown kind', () {
      expect(() => ReadResult.fromJson({'kind': 'huh'}), refusesField('kind'));
    });

    test('refuses a key its kind does not have', () {
      expect(
        () => ReadResult.fromJson({'kind': 'missing', 'text': 'hi'}),
        refusesField('text'),
      );
    });
  });

  group('BytesReadResult', () {
    test('round-trips ReadBytes, including bytes that are not UTF-8', () {
      final bytes = Uint8List.fromList([0x50, 0x4b, 0x03, 0x04, 0xff, 0x00]);
      final decoded = BytesReadResult.fromJson(ReadBytes(bytes).toJson());
      expect(decoded, isA<ReadBytes>().having((r) => r.bytes, 'bytes', bytes));
    });

    test('round-trips ReadMissing', () {
      expect(
        BytesReadResult.fromJson(const ReadMissing().toJson()),
        isA<ReadMissing>(),
      );
    });

    test('is the JSON it was', () {
      expect(ReadBytes(Uint8List.fromList([1, 2, 3])).toJson(), {
        'kind': 'bytes',
        'base64': 'AQID',
      });
      expect(const ReadMissing().toJson(), {'kind': 'missing'});
    });

    test('refuses bytes that are not base64', () {
      expect(
        () => BytesReadResult.fromJson({'kind': 'bytes', 'base64': '!!'}),
        refusesField('base64'),
      );
    });

    test('refuses a text result', () {
      expect(
        () => BytesReadResult.fromJson({'kind': 'text', 'text': 'hi'}),
        refusesField('kind'),
      );
    });
  });

  group('Wrote', () {
    test('round-trips', () {
      expect(
        Wrote.fromJson(const Wrote(replaced: true).toJson()).replaced,
        true,
      );
    });

    test('refuses an unknown key', () {
      expect(
        () => Wrote.fromJson({'replaced': false, 'created': true}),
        refusesField('created'),
      );
    });
  });

  group('FileRequest', () {
    test('each kind is the JSON file_driver already sends', () {
      expect(ReadFileRequest(RelativePath('a.txt')).toJson(), {
        'kind': 'read',
        'path': 'a.txt',
      });
      expect(ReadFileBytesRequest(RelativePath('b.docx')).toJson(), {
        'kind': 'readBytes',
        'path': 'b.docx',
      });
      expect(WriteFileRequest(FileText(RelativePath('c'), 'hi')).toJson(), {
        'kind': 'write',
        'file': {'path': 'c', 'text': 'hi'},
      });
    });

    test('round-trips each kind', () {
      final read = FileRequest.fromJson({'kind': 'read', 'path': 'a.txt'});
      expect(
        read,
        isA<ReadFileRequest>().having(
          (r) => r.path,
          'path',
          RelativePath('a.txt'),
        ),
      );

      final bytes = FileRequest.fromJson({'kind': 'readBytes', 'path': 'b'});
      expect(
        bytes,
        isA<ReadFileBytesRequest>().having(
          (r) => r.path,
          'path',
          RelativePath('b'),
        ),
      );

      final write = FileRequest.fromJson(
        WriteFileRequest(FileText(RelativePath('c'), 'hi')).toJson(),
      );
      expect(
        write,
        isA<WriteFileRequest>()
            .having((r) => r.file.path, 'path', RelativePath('c'))
            .having((r) => r.file.text, 'text', 'hi'),
      );
    });

    test('refuses an unknown kind, naming it', () {
      expect(
        () => FileRequest.fromJson({'kind': 'delete', 'path': 'a'}),
        refusesField('kind'),
      );
    });

    test('refuses a misspelt key rather than missing it', () {
      expect(
        () => FileRequest.fromJson({'kind': 'read', 'path': 'a', 'pth': 'b'}),
        refusesField('pth'),
      );
    });

    test('refuses a key another kind has', () {
      expect(
        () => FileRequest.fromJson({
          'kind': 'read',
          'path': 'a',
          'file': {'path': 'a', 'text': 'hi'},
        }),
        refusesField('file'),
      );
    });

    test('refuses a path not in normal form rather than rewriting it', () {
      expect(
        () => FileRequest.fromJson({'kind': 'read', 'path': './a.txt'}),
        refusesField('path'),
      );
      expect(
        () => FileRequest.fromJson({
          'kind': 'write',
          'file': {'path': 'a//b', 'text': 'hi'},
        }),
        refusesField('file.path'),
      );
    });

    test('refuses a write with no text, naming the whole path', () {
      expect(
        () => FileRequest.fromJson({
          'kind': 'write',
          'file': {'path': 'c'},
        }),
        refusesField('file.text'),
      );
    });

    test('refuses an unknown key in the file it writes, naming the path', () {
      expect(
        () => FileRequest.fromJson({
          'kind': 'write',
          'file': {'path': 'c', 'text': 'hi', 'append': true},
        }),
        refusesField('file.append'),
      );
    });
  });
}
