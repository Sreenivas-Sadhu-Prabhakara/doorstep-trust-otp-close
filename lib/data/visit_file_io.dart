/// The phone case: the app's own documents folder.
library;

import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'visit_file.dart';

Future<VisitFile> openVisitFile() async {
  try {
    final dir = await getApplicationDocumentsDirectory();
    final photos = Directory('${dir.path}/photos');
    if (!photos.existsSync()) photos.createSync(recursive: true);
    return _IoFile(dir.path);
  } on Object catch (e) {
    return _BrokenFile('$e');
  }
}

class _IoFile implements VisitFile {
  _IoFile(this.root);

  final String root;

  String get _path => '$root/doorstep-register.json';

  @override
  bool get available => true;

  @override
  String get problem => '';

  @override
  Future<String?> read() async {
    final f = File(_path);
    if (!f.existsSync()) return null;
    return f.readAsString();
  }

  @override
  Future<bool> write(String json) async {
    try {
      // Written beside the real file and renamed over it, so a phone that dies
      // mid-write leaves the previous register intact rather than half of one.
      final tmp = File('$_path.writing');
      await tmp.writeAsString(json, flush: true);
      await tmp.rename(_path);
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Future<String?> savePhoto(String fileName, List<int> bytes) async {
    try {
      await File('$root/photos/$fileName').writeAsBytes(bytes, flush: true);
      return fileName;
    } on Object {
      return null;
    }
  }

  @override
  String? photoPath(String fileName) =>
      fileName.isEmpty ? null : '$root/photos/$fileName';

  @override
  String get location => _path;

  @override
  Future<bool> wipe() async {
    try {
      final f = File(_path);
      if (f.existsSync()) f.deleteSync();
      final photos = Directory('$root/photos');
      if (photos.existsSync()) photos.deleteSync(recursive: true);
      photos.createSync(recursive: true);
      return true;
    } on Object {
      return false;
    }
  }
}

class _BrokenFile implements VisitFile {
  _BrokenFile(this.reason);

  final String reason;

  @override
  bool get available => false;

  @override
  String get problem =>
      'This device would not give the app its own folder ($reason), so nothing '
      'entered here can be kept. Do not use it for a visit you need a record of.';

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
