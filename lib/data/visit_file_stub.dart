/// The no-file-system case: a browser, or any platform that gives the app no
/// folder of its own.
library;

import 'visit_file.dart';

Future<VisitFile> openVisitFile() async => const _NoFile();

class _NoFile implements VisitFile {
  const _NoFile();

  @override
  bool get available => false;

  @override
  String get problem =>
      'This platform gives the app no folder of its own, so nothing entered '
      'here can be kept and no photo can be stored. Use the Android or iOS app '
      'for visits you need a record of.';

  @override
  Future<String?> read() async => null;

  @override
  Future<bool> write(String json) async => false;

  @override
  Future<String?> savePhoto(String fileName, List<int> bytes) async => null;

  @override
  String? photoPath(String fileName) => null;

  @override
  String get location => 'nowhere - nothing is being saved';

  @override
  Future<bool> wipe() async => false;
}
