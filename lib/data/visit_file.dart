/// Where this device keeps its register.
///
/// One JSON file in the app's own private folder, plus a `photos/` folder next
/// to it. Nothing else touches it: no server, no cloud folder, no analytics.
/// Exactly who can read it is spelled out in the README and on the About screen.
///
/// A platform that gives the app no folder of its own - a browser, for one -
/// gets an unavailable handle. The app still runs and the flow still works, and
/// the screens say plainly that nothing can be kept, rather than pretending to
/// save a register somebody will later rely on.
library;

import 'visit_file_stub.dart' if (dart.library.io) 'visit_file_io.dart' as impl;

/// The register file and the photo folder beside it.
abstract class VisitFile {
  /// Opens the app's own folder, or returns an unavailable handle.
  static Future<VisitFile> open() => impl.openVisitFile();

  /// False when this device gives the app no folder; nothing can be kept.
  bool get available;

  /// Why it is unavailable, for the banner. Empty when available.
  String get problem;

  /// The stored JSON, or null when there is none yet.
  Future<String?> read();

  /// Writes the file. Returns false if the write failed, so the caller can say
  /// so instead of assuming it saved.
  Future<bool> write(String json);

  /// Saves photo bytes under [fileName] and returns it, or null on failure.
  Future<String?> savePhoto(String fileName, List<int> bytes);

  /// Absolute path of a saved photo, for showing it. Null when unavailable.
  String? photoPath(String fileName);

  /// Where the data sits, for the About screen.
  String get location;

  /// Deletes everything this app holds on the device. Returns false on failure.
  Future<bool> wipe();
}
