import 'dart:convert';

import 'package:checked_json/checked_json.dart';
import 'package:is_file_request_vocabulary/is_file_request_vocabulary.dart';
import 'package:is_node_vocabulary/is_node_vocabulary.dart';
import 'package:is_trajectory_os_user_vocabulary/is_trajectory_os_user_vocabulary.dart';
import 'package:is_relative_path_vocabulary/is_relative_path_vocabulary.dart';
import 'package:test/test.dart';

final _proposedHex = 'ab' * 32;
final _proposed = EntryId.parse(_proposedHex)!;
final _suit = Suit.parse('acme-suit-16')!;
final _runId = '0123456789abcdef' * 2;
final _run = Run.parse(_runId)!;
final _request = ReadFileRequest(RelativePath('notes/a.txt'));

/// [text] as JSON of any shape, so a test can hand fromJson a non-object.
Object? _decode(String text) => jsonDecode(text) as Object?;

void main() {
  group('the kinds', () {
    test('are the four names the logbook carries', () {
      expect(
        [for (final k in FileGrantEntryKind.values) k.wire],
        [
          'file-request-granted',
          'file-request-taken',
          'file-driver-serving',
          'file-driver-stopped',
        ],
      );
    });
  });

  group('Run', () {
    test('is 32 lowercase hex digits and nothing else', () {
      expect(Run.parse(_runId)?.id, _runId);
      for (final s in ['', _runId.toUpperCase(), '${_runId}0', 'g' * 32]) {
        expect(Run.parse(s), isNull, reason: s);
      }
    });
  });

  group('ServiceResult', () {
    test('is lowercase words joined by hyphens', () {
      for (final s in ['success', 'exit-code', 'start-limit-hit']) {
        expect(ServiceResult.parse(s)?.text, s);
      }
      for (final s in ['', 'Success', 'exit_code', '-x', 'x-', 'a--b', 'a b']) {
        expect(ServiceResult.parse(s), isNull, reason: s);
      }
    });
  });

  group('the bytes', () {
    // The exact JSON each body is written as, keys sorted at every depth.
    test('of a grant', () {
      final grant = FileRequestGranted(
        proposed: _proposed,
        suit: _suit,
        request: _request,
      );
      expect(
        jsonEncode(grant.toJson()),
        '{"proposed":"$_proposedHex",'
        '"request":{"kind":"read","path":"notes/a.txt"},"suit":"acme-suit-16"}',
      );
    });

    test('of taken, serving and stopped', () {
      expect(
        jsonEncode(FileRequestTaken(_proposed).toJson()),
        '{"proposed":"$_proposedHex"}',
      );
      expect(
        jsonEncode(FileDriverServing(suit: _suit, run: _run).toJson()),
        '{"run":"$_runId","suit":"acme-suit-16"}',
      );
      expect(
        jsonEncode(
          FileDriverStopped(
            suit: _suit,
            run: _run,
            result: ServiceResult.parse('exit-code')!,
          ).toJson(),
        ),
        '{"result":"exit-code","run":"$_runId","suit":"acme-suit-16"}',
      );
    });
  });

  group('fromJson', () {
    test(
      'reads back a grant for root, the user of a box with no numbered users',
      () {
        final json = FileRequestGranted(
          proposed: _proposed,
          suit: OneUser.root,
          request: _request,
        ).toJson();
        expect(json['suit'], 'root');
        expect(FileRequestGranted.fromJson(json).suit, same(OneUser.root));
        expect(FileRequestGranted.addressIn(json)?.suit, same(OneUser.root));
      },
    );

    test('reads back what toJson wrote', () {
      final grant = FileRequestGranted.fromJson(
        _decode(
          jsonEncode(
            FileRequestGranted(
              proposed: _proposed,
              suit: _suit,
              request: _request,
            ).toJson(),
          ),
        ),
      );
      expect(grant.proposed, _proposed);
      expect(grant.suit, _suit);
      expect(grant.request, isA<ReadFileRequest>());

      expect(
        FileRequestTaken.fromJson(FileRequestTaken(_proposed).toJson())
            .proposed,
        _proposed,
      );

      final serving = FileDriverServing.fromJson(
        FileDriverServing(suit: _suit, run: _run).toJson(),
      );
      expect((serving.suit, serving.run), (_suit, _run));

      final stopped = FileDriverStopped.fromJson(
        FileDriverStopped(
          suit: _suit,
          run: _run,
          result: ServiceResult.parse('watchdog')!,
        ).toJson(),
      );
      expect((stopped.suit, stopped.run), (_suit, _run));
      expect(stopped.result, ServiceResult.parse('watchdog'));
    });

    test('refuses a key the entry does not have', () {
      for (final (decode, json) in [
        (
          FileRequestGranted.fromJson,
          '{"proposed":"$_proposedHex","suit":"acme-suit-16",'
              '"request":{"kind":"read","path":"a"},"x":1}',
        ),
        (FileRequestTaken.fromJson, '{"proposed":"$_proposedHex","x":1}'),
        (
          FileDriverServing.fromJson,
          '{"suit":"acme-suit-16","run":"$_runId","x":1}',
        ),
        (
          FileDriverStopped.fromJson,
          '{"suit":"acme-suit-16","run":"$_runId","result":"success","x":1}',
        ),
      ]) {
        expect(
          () => decode(_decode(json)),
          throwsA(
            isA<JsonFieldException>()
                .having((e) => '${e.path}', 'path', '')
                .having(
                  (e) => e.wanted,
                  'wanted',
                  startsWith('limited to the fields its decoder reads'),
                ),
          ),
          reason: json,
        );
      }
    });

    test('refuses a field that does not parse, naming it', () {
      for (final (decode, json, field) in [
        (
          FileRequestGranted.fromJson,
          '{"proposed":"$_proposedHex","suit":"acme-loop-1",'
              '"request":{"kind":"read","path":"a"}}',
          'suit',
        ),
        (
          FileRequestGranted.fromJson,
          '{"proposed":"$_proposedHex","suit":"acme-suit-1",'
              '"request":{"kind":"delete","path":"a"}}',
          'request.kind',
        ),
        (FileRequestTaken.fromJson, '{"proposed":"AB"}', 'proposed'),
        (FileDriverServing.fromJson, '{"suit":"acme-suit-1","run":"x"}', 'run'),
        (
          FileDriverStopped.fromJson,
          '{"suit":"acme-suit-1","run":"$_runId","result":"Exit Code"}',
          'result',
        ),
      ]) {
        expect(
          () => decode(_decode(json)),
          throwsA(
            isA<JsonFieldException>().having((e) => '${e.path}', 'path', field),
          ),
          reason: json,
        );
      }
    });
  });

  group('addressIn', () {
    test('reads proposed and suit from a grant fromJson refuses', () {
      final json = _decode(
        '{"proposed":"$_proposedHex","suit":"acme-suit-16",'
        '"request":{"kind":"delete"},"x":1}',
      );
      expect(() => FileRequestGranted.fromJson(json), throwsFormatException);
      final address = FileRequestGranted.addressIn(json);
      expect(address?.proposed, _proposed);
      expect(address?.suit, _suit);
    });

    test('is null when either cannot be read', () {
      for (final json in [
        '{"suit":"acme-suit-16"}',
        '{"proposed":"$_proposedHex","suit":"acme-suit-0"}',
        '[]',
      ]) {
        expect(FileRequestGranted.addressIn(_decode(json)), isNull);
      }
    });
  });
}
