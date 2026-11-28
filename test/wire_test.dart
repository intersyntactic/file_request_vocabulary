import 'dart:typed_data';

import 'package:is_file_request_vocabulary/is_file_request_vocabulary.dart';
import 'package:is_relative_path_vocabulary/is_relative_path_vocabulary.dart';
import 'package:test/test.dart';

void main() {
  group('FileText', () {
    test('round-trips', () {
      final file = FileText(RelativePath('a.txt'), 'hello');
      final decoded = decodeFileText(encodeFileText(file));
      expect(decoded.path, file.path);
      expect(decoded.text, file.text);
    });

    test('refuses a missing field, naming it', () {
      expect(
        () => decodeFileText({'path': 'a.txt'}),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('file.text'),
          ),
        ),
      );
    });
  });

  group('ReadResult', () {
    test('round-trips ReadText', () {
      expect(
        (decodeReadResult(
          encodeReadResult(const ReadText('hi')),
        ) as ReadText).text,
        'hi',
      );
    });

    test('round-trips ReadMissing', () {
      expect(
        decodeReadResult(encodeReadResult(const ReadMissing())),
        isA<ReadMissing>(),
      );
    });

    test('refuses an unknown kind', () {
      expect(() => decodeReadResult({'kind': 'huh'}), throwsFormatException);
    });
  });

  group('BytesReadResult', () {
    test('round-trips ReadBytes, including bytes that are not UTF-8', () {
      final bytes = Uint8List.fromList([0x50, 0x4b, 0x03, 0x04, 0xff, 0x00]);
      expect(
        (decodeBytesReadResult(
          encodeBytesReadResult(ReadBytes(bytes)),
        ) as ReadBytes).bytes,
        bytes,
      );
    });

    test('round-trips ReadMissing', () {
      expect(
        decodeBytesReadResult(encodeBytesReadResult(const ReadMissing())),
        isA<ReadMissing>(),
      );
    });

    test('refuses bytes that are not base64', () {
      expect(
        () => decodeBytesReadResult({'kind': 'bytes', 'base64': '!!'}),
        throwsFormatException,
      );
    });

    test('refuses a text result', () {
      expect(
        () => decodeBytesReadResult({'kind': 'text', 'text': 'hi'}),
        throwsFormatException,
      );
    });
  });

  group('Wrote', () {
    test('round-trips', () {
      expect(
        decodeWrote(encodeWrote(const Wrote(replaced: true))).replaced,
        true,
      );
    });
  });

  group('FileRequest', () {
    test('each kind is the JSON file_driver already sends', () {
      expect(encodeFileRequest(ReadFileRequest(RelativePath('a.txt'))), {
        'kind': 'read',
        'path': 'a.txt',
      });
      expect(encodeFileRequest(ReadFileBytesRequest(RelativePath('b.docx'))), {
        'kind': 'readBytes',
        'path': 'b.docx',
      });
      expect(
        encodeFileRequest(WriteFileRequest(FileText(RelativePath('c'), 'hi'))),
        {
          'kind': 'write',
          'file': {'path': 'c', 'text': 'hi'},
        },
      );
    });

    test('round-trips each kind', () {
      final read = decodeFileRequest({'kind': 'read', 'path': 'a.txt'});
      expect((read as ReadFileRequest).path, RelativePath('a.txt'));

      final bytes = decodeFileRequest({'kind': 'readBytes', 'path': 'b'});
      expect((bytes as ReadFileBytesRequest).path, RelativePath('b'));

      final write = decodeFileRequest(
        encodeFileRequest(WriteFileRequest(FileText(RelativePath('c'), 'hi'))),
      );
      expect((write as WriteFileRequest).file.path, RelativePath('c'));
      expect(write.file.text, 'hi');
    });

    test('refuses an unknown kind, naming it', () {
      expect(
        () => decodeFileRequest({'kind': 'delete', 'path': 'a'}),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('fileRequest.kind'),
          ),
        ),
      );
    });

    test('refuses a write with no text, naming the field', () {
      expect(
        () => decodeFileRequest({
          'kind': 'write',
          'file': {'path': 'c'},
        }),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('fileRequest.file.text'),
          ),
        ),
      );
    });
  });
}
