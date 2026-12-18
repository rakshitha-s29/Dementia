import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dementia_care/features/nfc_tags/domain/nfc_tag.dart';

/// Tag set-ups (`nfcTags`) and taps (`nfcScans`).
abstract class NfcRepository {
  Stream<List<NfcTagConfig>> watchTags(String patientId);
  Future<NfcTagConfig?> getTag(String tagId);
  Future<void> saveTag(NfcTagConfig tag);
  Future<void> deleteTag(String tagId);
  String newTagId();

  /// Taps for one patient since [since], newest first.
  Stream<List<NfcScan>> watchScans(String patientId, DateTime since);

  /// Taps of one tag since [since] (for the medicine double-dose check).
  Future<List<NfcScan>> scansOf(String patientId, String tagId, DateTime since);
  Future<void> logScan(NfcScan scan);
  String newScanId();
}

class FirestoreNfcRepository implements NfcRepository {
  FirestoreNfcRepository({FirebaseFirestore? firestore}) : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _tags => _db.collection('nfcTags');
  CollectionReference<Map<String, dynamic>> get _scans => _db.collection('nfcScans');

  @override
  Stream<List<NfcTagConfig>> watchTags(String patientId) =>
      _tags.where('patientId', isEqualTo: patientId).snapshots().map((s) {
        final list = s.docs.map((d) => NfcTagConfig.fromMap(d.data(), id: d.id)).toList()
          ..sort((a, b) => a.category.index != b.category.index
              ? a.category.index.compareTo(b.category.index)
              : a.label.toLowerCase().compareTo(b.label.toLowerCase()));
        return list;
      });

  @override
  Future<NfcTagConfig?> getTag(String tagId) async {
    final d = await _tags.doc(tagId).get();
    return d.exists ? NfcTagConfig.fromMap(d.data()!, id: d.id) : null;
  }

  @override
  Future<void> saveTag(NfcTagConfig tag) => _tags.doc(tag.tagId).set(tag.toMap());

  @override
  Future<void> deleteTag(String tagId) => _tags.doc(tagId).delete();

  @override
  String newTagId() => _tags.doc().id;

  @override
  Stream<List<NfcScan>> watchScans(String patientId, DateTime since) => _scans
      .where('patientId', isEqualTo: patientId)
      .where('scannedAt', isGreaterThanOrEqualTo: Timestamp.fromDate(since))
      .orderBy('scannedAt', descending: true)
      .limit(100)
      .snapshots()
      .map((s) => s.docs.map((d) => NfcScan.fromMap(d.data(), id: d.id)).toList());

  @override
  Future<List<NfcScan>> scansOf(String patientId, String tagId, DateTime since) async {
    final s = await _scans
        .where('patientId', isEqualTo: patientId)
        .where('tagId', isEqualTo: tagId)
        .where('scannedAt', isGreaterThanOrEqualTo: Timestamp.fromDate(since))
        .orderBy('scannedAt', descending: true)
        .limit(20)
        .get();
    return s.docs.map((d) => NfcScan.fromMap(d.data(), id: d.id)).toList();
  }

  @override
  Future<void> logScan(NfcScan scan) => _scans.doc(scan.scanId).set(scan.toMap());

  @override
  String newScanId() => _scans.doc().id;
}
