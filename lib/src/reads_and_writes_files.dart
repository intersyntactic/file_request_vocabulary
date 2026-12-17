import 'package:is_outcome_vocabulary/is_outcome_vocabulary.dart';
import 'package:is_relative_path_vocabulary/is_relative_path_vocabulary.dart';

import 'file.dart';

/// Reads and writes files under its own root. Whether a path may leave that
/// root — by its text, or by a symlink only the disk can show — is the
/// operator's choice; this driver is where that choice is enforced, with
/// is_path_confinement's isInsideTree.
///
/// The caller chooses text or bytes, so the airlock decides on exactly what
/// will come back. A file [read] as text that isn't UTF-8 is [NothingRan],
/// never decoded loosely. [ReadText] is the file's exact text, a leading
/// byte order mark (U+FEFF) included, which Dart's `utf8.decode` would drop;
/// a [write] of it puts back the bytes that were read. The one exception is
/// a file holding a character JSON may not carry: [read] gives U+FFFD in its
/// place, with `charactersReplaced` set, and only [readBytes] gives the file
/// exactly. How large a file
/// [readBytes] returns is the driver's to decide: one over that is
/// [NothingRan], since every byte returned is recorded.
abstract interface class ReadsAndWritesFiles {
  Future<Outcome<ReadResult>> read(RelativePath path);
  Future<Outcome<BytesReadResult>> readBytes(RelativePath path);
  Future<Outcome<Wrote>> write(FileText file);
}
