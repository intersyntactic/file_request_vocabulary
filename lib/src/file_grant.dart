import 'package:checked_json/checked_json.dart';
import 'package:is_trajectory_os_user_vocabulary/is_trajectory_os_user_vocabulary.dart';
import 'package:is_node_vocabulary/is_node_vocabulary.dart';

import 'file.dart';

/// The logbook kinds a file grant is carried by, from the airlock's grant
/// to the driver's taking it, and the driver's own start and stop. [wire]
/// is the kind as the logbook names it.
enum FileGrantEntryKind {
  granted('file-request-granted'),
  taken('file-request-taken'),
  serving('file-driver-serving'),
  stopped('file-driver-stopped');

  const FileGrantEntryKind(this.wire);

  final String wire;
}

/// One run of a file driver's unit: systemd's `$INVOCATION_ID`, new each
/// time the unit starts and seen by `ExecStopPost=` too. It makes each
/// run's [FileDriverServing] new bytes, which the logbook would otherwise
/// keep as one entry, and lets a [FileDriverStopped] name the run it ends.
final class Run {
  const Run._(this.id);

  final String id;

  /// [id] as a run; null unless it is 32 lowercase hex digits, the form
  /// systemd gives it.
  static Run? parse(String id) => _hex32.hasMatch(id) ? Run._(id) : null;

  String toJson() => id;

  @override
  bool operator ==(Object other) => other is Run && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => id;
}

final _hex32 = RegExp(r'^[0-9a-f]{32}$');

/// Why a driver's run ended: systemd's `$SERVICE_RESULT` as given
/// (`success`, `exit-code`, `watchdog`, ...). It is for whoever reads the
/// log; nothing branches on it, so a value systemd adds later is kept too.
final class ServiceResult {
  const ServiceResult._(this.text);

  final String text;

  /// [text] as a service result; null unless it is lowercase words joined
  /// by hyphens, the form systemd gives it.
  static ServiceResult? parse(String text) =>
      _words.hasMatch(text) ? ServiceResult._(text) : null;

  String toJson() => text;

  @override
  bool operator ==(Object other) =>
      other is ServiceResult && other.text == text;

  @override
  int get hashCode => text.hashCode;

  @override
  String toString() => text;
}

final _words = RegExp(r'^[a-z]+(-[a-z]+)*$');

/// Whom a grant is for and which proposal it answers.
typedef FileGrantAddress = ({EntryId proposed, Suit suit});

/// The airlock's grant of [request], answering the proposal [proposed],
/// for [suit]'s file driver to carry out. A
/// [FileGrantEntryKind.granted] entry's body.
final class FileRequestGranted {
  const FileRequestGranted({
    required this.proposed,
    required this.suit,
    required this.request,
  });

  final EntryId proposed;
  final Suit suit;
  final FileRequest request;

  JsonObject toJson() => .of({
    'proposed': proposed.hex,
    'suit': suit.name,
    'request': request.toJson(),
  });

  /// The grant [json] holds, refusing any key but `proposed`, `suit` and
  /// `request`, and a request [FileRequest.fromJson] refuses.
  factory FileRequestGranted.fromJson(Object? json) =>
      _object(json, 'a file grant').strictly(
        (r) => FileRequestGranted(
          proposed: r.parsed('proposed', EntryId.parse, _anEntryId),
          suit: r.parsed('suit', Suit.parse, _aSuit),
          request: r.decoded('request', FileRequest.fromJson),
        ),
      );

  /// [json]'s `proposed` and `suit`, read without refusing anything else
  /// it holds; null when either can't be read. A driver reads this first,
  /// so a grant for its suit that [fromJson] refuses is still answered,
  /// with the refusal, rather than left waiting.
  static FileGrantAddress? addressIn(Object? json) {
    final object = JsonObject.parse(json);
    if (object == null) return null;
    try {
      return (
        proposed: object.parsed('proposed', EntryId.parse, _anEntryId),
        suit: object.parsed('suit', Suit.parse, _aSuit),
      );
    } on FormatException {
      return null;
    }
  }
}

/// A driver's mark that it has taken the grant answering [proposed], so the
/// airlock answers it with `StoppedPartway` rather than `NothingRan` if the
/// driver stops before its outcome. A [FileGrantEntryKind.taken] entry's
/// body; the entry extends the grant.
final class FileRequestTaken {
  const FileRequestTaken(this.proposed);

  final EntryId proposed;

  JsonObject toJson() => .of({'proposed': proposed.hex});

  /// The mark [json] holds, refusing any key but `proposed`.
  factory FileRequestTaken.fromJson(Object? json) =>
      _object(json, 'a taken grant').strictly(
        (r) =>
            FileRequestTaken(r.parsed('proposed', EntryId.parse, _anEntryId)),
      );
}

/// [suit]'s file driver, in its run [run], taking grants: every grant for
/// [suit] written before this is no longer this driver's to answer. A
/// [FileGrantEntryKind.serving] entry's body.
final class FileDriverServing {
  const FileDriverServing({required this.suit, required this.run});

  final Suit suit;
  final Run run;

  JsonObject toJson() => .of({'suit': suit.name, 'run': run.toJson()});

  /// The serving [json] holds, refusing any key but `suit` and `run`.
  factory FileDriverServing.fromJson(Object? json) =>
      _object(json, 'a serving driver').strictly(
        (r) => FileDriverServing(
          suit: r.parsed('suit', Suit.parse, _aSuit),
          run: r.parsed('run', Run.parse, _aRun),
        ),
      );
}

/// [suit]'s file driver's run [run] has ended, for [result]. A
/// [FileGrantEntryKind.stopped] entry's body.
final class FileDriverStopped {
  const FileDriverStopped({
    required this.suit,
    required this.run,
    required this.result,
  });

  final Suit suit;
  final Run run;
  final ServiceResult result;

  JsonObject toJson() =>
      .of({'suit': suit.name, 'run': run.toJson(), 'result': result.toJson()});

  /// The stop [json] holds, refusing any key but `suit`, `run` and
  /// `result`.
  factory FileDriverStopped.fromJson(Object? json) =>
      _object(json, 'a stopped driver').strictly(
        (r) => FileDriverStopped(
          suit: r.parsed('suit', Suit.parse, _aSuit),
          run: r.parsed('run', Run.parse, _aRun),
          result: r.parsed('result', ServiceResult.parse, _aServiceResult),
        ),
      );
}

JsonObject _object(Object? json, String what) =>
    JsonObject.parse(json) ?? (throw FormatException('not $what'));

const _anEntryId = WantedPhrase('an entry id: a sha256 in lowercase hex');
const _aSuit = WantedPhrase('a suit: <agency>-suit-<n> or root');
const _aRun = WantedPhrase(
  "a run: systemd's INVOCATION_ID, 32 lowercase hex digits",
);
const _aServiceResult = WantedPhrase(
  "a service result: systemd's SERVICE_RESULT, lowercase words and hyphens",
);
