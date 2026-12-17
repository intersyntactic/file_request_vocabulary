import 'dart:convert';
import 'dart:typed_data';

import 'package:checked_json/checked_json.dart';
import 'package:is_file_request_vocabulary/is_file_request_vocabulary.dart';
import 'package:is_relative_path_vocabulary/is_relative_path_vocabulary.dart';
import 'package:test/test.dart';

/// A [JsonFieldException] whose whole path is [field].
Matcher refusesField(String field) => throwsA(
  isA<JsonFieldException>().having((e) => '${e.path}', 'path', field),
);

/// A [JsonFieldException] refusing the object at [object] (empty for the
/// top) for holding keys its decoder doesn't read, without repeating [key].
Matcher refusesUnreadKey(String object, String key) => throwsA(
  isA<JsonFieldException>()
      .having((e) => '${e.path}', 'path', object)
      .having(
        (e) => e.wanted,
        'wanted',
        startsWith('limited to the fields its decoder reads'),
      )
      .having((e) => e.message, 'message', isNot(contains(key))),
);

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

    test('refuses an unknown key without repeating it', () {
      expect(
        () => FileText.fromJson({'path': 'a', 'text': 'hi', 'mode': 'x'}),
        refusesUnreadKey('', 'mode'),
      );
    });

    test('refuses what is not an object', () {
      expect(() => FileText.fromJson('a.txt'), throwsFormatException);
    });

    // Each holds a surrogate UTF-8 cannot carry, so a write would put
    // U+FFFD on disk in its place.
    const lone = {
      'a lone high surrogate': 'a\uD800b',
      'a lone low surrogate': 'a\uDC00b',
      'a high surrogate at the end': 'ab\uD83D',
      'a reversed pair': 'a\uDE00\uD83Db',
    };

    for (final MapEntry(key: name, value: text) in lone.entries) {
      test('$name is text UTF-8 does not carry exactly', () {
        expect(utf8.decode(utf8.encode(text)), isNot(text));
      });

      // JsonObject refuses it on the way in, naming the field by its
      // position among the sorted keys: `text` is the second.
      test('refuses $name, naming the field by position', () {
        expect(
          () => FileText.fromJson({'path': 'a.txt', 'text': text}),
          refusesField('{1}'),
        );
      });

      test('refuses $name inside a write request, by position', () {
        expect(
          () => FileRequest.fromJson({
            'kind': 'write',
            'file': {'path': 'a.txt', 'text': text},
          }),
          refusesField('{0}{1}'),
        );
      });

      test('refuses $name written in code', () {
        expect(
          () => FileText(RelativePath('a.txt'), text),
          throwsArgumentError,
        );
      });
    }

    test('refuses text that is not a string, naming the field', () {
      expect(
        () => FileText.fromJson({'path': 'a.txt', 'text': 42}),
        refusesField('text'),
      );
    });

    test('round-trips an emoji, a correctly paired surrogate', () {
      const text = 'hi \u{1F600}';
      expect(utf8.decode(utf8.encode(text)), text);
      final decoded = FileText.fromJson(
        FileText(RelativePath('a.txt'), text).toJson(),
      );
      expect(decoded.text, text);
    });

    // Each is valid UTF-8 a file may hold, but JSON may not carry.
    const noncharacters = {
      'U+FDD0': 'a\uFDD0b',
      'U+FFFE': 'a\uFFFEb',
      'U+FFFF': 'a\uFFFFb',
      'U+1FFFE': 'a\u{1FFFE}b',
      'U+10FFFF': 'a\u{10FFFF}b',
    };

    for (final MapEntry(key: name, value: text) in noncharacters.entries) {
      test('$name is text UTF-8 carries exactly', () {
        expect(utf8.decode(utf8.encode(text)), text);
      });

      test('refuses $name written in code', () {
        expect(
          () => FileText(RelativePath('a.txt'), text),
          throwsArgumentError,
        );
      });

      test('refuses $name inside a write request, by position', () {
        expect(
          () => FileRequest.fromJson({
            'kind': 'write',
            'file': {'path': 'a.txt', 'text': text},
          }),
          refusesField('{0}{1}'),
        );
      });
    }

    test('keeps U+FDCF and U+FDF0, either side of the noncharacters', () {
      const text = 'a\uFDCF\uFDF0b';
      expect(FileText(RelativePath('a.txt'), text).text, text);
    });

    test('keeps a NUL, which file text may hold', () {
      final decoded = FileText.fromJson({'path': 'a.txt', 'text': 'a\u0000b'});
      expect(decoded.text, 'a\u0000b');
    });
  });

  group('ReadResult', () {
    test('round-trips ReadText', () {
      final read = ReadText.replacingNonInterchangeCharacters('hi');
      expect(read.charactersReplaced, isFalse);
      final decoded = ReadResult.fromJson(read.toJson());
      expect(
        decoded,
        isA<ReadText>()
            .having((r) => r.text, 'text', 'hi')
            .having((r) => r.charactersReplaced, 'charactersReplaced', false),
      );
    });

    test('ReadText keeps a byte order mark and U+FFFD as they are', () {
      const text = '\uFEFFa\uFFFDb';
      final read = ReadText.replacingNonInterchangeCharacters(text);
      expect(read.text, text);
      expect(read.charactersReplaced, isFalse);
    });

    for (final text in [
      'a\uFFFEb',
      'a\uFDEFb',
      'a\u{10FFFF}b',
      'a\uD800b',
      'a\uDC00b',
    ]) {
      test('ReadText replaces ${jsonEncode(text)}, and says so', () {
        final read = ReadText.replacingNonInterchangeCharacters(text);
        expect(read.text, 'a\uFFFDb');
        expect(read.charactersReplaced, isTrue);
        final decoded = ReadResult.fromJson(read.toJson());
        expect(
          decoded,
          isA<ReadText>()
              .having((r) => r.text, 'text', 'a\uFFFDb')
              .having((r) => r.charactersReplaced, 'charactersReplaced', true),
        );
      });
    }

    test('ReadText is written with charactersReplaced, keys sorted', () {
      expect(
        jsonEncode(ReadText.replacingNonInterchangeCharacters('hi').toJson()),
        '{"charactersReplaced":false,"kind":"text","text":"hi"}',
      );
    });

    test('refuses charactersReplaced with no U+FFFD in the text', () {
      expect(
        () => ReadResult.fromJson({
          'kind': 'text',
          'text': 'hi',
          'charactersReplaced': true,
        }),
        refusesField('charactersReplaced'),
      );
    });

    test('reads U+FFFD the file really held, with no replacement', () {
      expect(
        ReadResult.fromJson({
          'kind': 'text',
          'text': 'a\uFFFDb',
          'charactersReplaced': false,
        }),
        isA<ReadText>()
            .having((r) => r.text, 'text', 'a\uFFFDb')
            .having((r) => r.charactersReplaced, 'charactersReplaced', false),
      );
    });

    test('refuses ReadText without charactersReplaced, naming it', () {
      expect(
        () => ReadResult.fromJson({'kind': 'text', 'text': 'hi'}),
        refusesField('charactersReplaced'),
      );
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
        refusesUnreadKey('', 'text'),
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
        refusesUnreadKey('', 'created'),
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
        refusesUnreadKey('', 'pth'),
      );
    });

    test('refuses a key another kind has', () {
      expect(
        () => FileRequest.fromJson({
          'kind': 'read',
          'path': 'a',
          'file': {'path': 'a', 'text': 'hi'},
        }),
        refusesUnreadKey('', 'file'),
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

    test('refuses an unknown key in the file it writes, naming the file', () {
      expect(
        () => FileRequest.fromJson({
          'kind': 'write',
          'file': {'path': 'c', 'text': 'hi', 'append': true},
        }),
        refusesUnreadKey('file', 'append'),
      );
    });
  });
}
