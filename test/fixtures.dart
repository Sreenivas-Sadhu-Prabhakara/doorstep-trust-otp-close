/// Shared test scaffolding: an in-memory device folder and a whole visit run
/// from both sides.
library;

import 'package:doorstep/data/doorstep_store.dart';
import 'package:doorstep/data/visit_file.dart';
import 'package:doorstep/domain/assignment.dart';

/// A device folder held in a map, so the store under test is the real one.
class FakeVisitFile implements VisitFile {
  FakeVisitFile({this.available = true});

  @override
  final bool available;

  String? contents;
  final Map<String, List<int>> photos = <String, List<int>>{};

  /// Set to make the next write fail, for the "nothing was stored" path.
  bool failWrites = false;

  @override
  String get problem => available ? '' : 'no folder on this fake device';

  @override
  Future<String?> read() async => available ? contents : null;

  @override
  Future<bool> write(String json) async {
    if (!available || failWrites) return false;
    contents = json;
    return true;
  }

  @override
  Future<String?> savePhoto(String fileName, List<int> bytes) async {
    if (!available) return null;
    photos[fileName] = bytes;
    return fileName;
  }

  @override
  String? photoPath(String fileName) =>
      available && fileName.isNotEmpty ? '/fake/photos/$fileName' : null;

  @override
  String get location => available ? '/fake/doorstep-register.json' : 'nowhere';

  @override
  Future<bool> wipe() async {
    if (!available) return false;
    contents = null;
    photos.clear();
    return true;
  }
}

/// An office store with a role already chosen.
Future<DoorstepStore> officeStore([FakeVisitFile? file]) async {
  final store = DoorstepStore(file ?? FakeVisitFile());
  await store.load();
  await store.chooseRole(DeviceRole.office);
  await store.setFirmName('Shree Cooling Services');
  return store;
}

/// A technician store with a role already chosen.
Future<DoorstepStore> technicianStore([FakeVisitFile? file]) async {
  final store = DoorstepStore(file ?? FakeVisitFile());
  await store.load();
  await store.chooseRole(DeviceRole.technician);
  return store;
}

/// One visit booked at the office, with a code issued.
class BookedVisit {
  const BookedVisit({
    required this.office,
    required this.visitId,
    required this.technicianId,
    required this.code,
  });

  final DoorstepStore office;
  final String visitId;
  final String technicianId;

  /// The code the office issued. Tests assert this string never shows up
  /// anywhere on the technician side.
  final String code;

  /// The handout the technician gets.
  String get handout => Assignment.fromVisit(
    visit: office.register.visitById(visitId)!.visit,
    technician: office.register.technicianById(technicianId),
    firmName: office.firmName,
  ).encode();
}

/// Books a visit with a technician and a photo, and issues the code.
Future<BookedVisit> bookVisit({
  DoorstepStore? store,
  String customerName = 'Mrs R Iyer',
  String address = '14 Shanti Nagar, Bengaluru 560027',
  DateTime? statedAt,
}) async {
  final office = store ?? await officeStore();
  final technician = await office.recordTechnician(
    name: 'Arun Kumar',
    idNumber: 'SCS-114',
    photoBytes: <int>[1, 2, 3, 4, 5],
  );
  final visitId = await office.scheduleVisit(
    technicianId: technician!.id,
    customerName: customerName,
    address: address,
    purpose: 'Air-conditioner service',
    statedAt: statedAt ?? DateTime(2026, 12, 18, 10, 30),
  );
  final code = await office.issueCode(visitId!);
  return BookedVisit(
    office: office,
    visitId: visitId,
    technicianId: technician.id,
    code: code!,
  );
}
