import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

/// What tapping a tag does.
enum NfcCategory {
  /// Shows the medicine, dose and how to take it; logs "taken" and warns
  /// against a second dose too soon.
  medicine,

  /// Plays a short recorded message in a familiar voice.
  voice,

  /// Shows a note in large text and reads it aloud.
  text,

  /// Opens a favourite song or playlist.
  music,

  /// Who the person is and whom to call. Also written as plain text on the
  /// tag itself, so any phone can read it without the app.
  emergency,
}

extension NfcCategoryInfo on NfcCategory {
  String get label => switch (this) {
        NfcCategory.medicine => 'Medicine',
        NfcCategory.voice => 'Voice message',
        NfcCategory.text => 'Text note',
        NfcCategory.music => 'Music',
        NfcCategory.emergency => 'Emergency info',
      };

  /// Where it might go and why, for the caregiver.
  String get hint => switch (this) {
        NfcCategory.medicine =>
          'On the pill box. Shows the dose, notes when it was taken, and warns before a second dose.',
        NfcCategory.voice => 'On the fridge or front door. Plays your voice: "Lunch is in the fridge, Appa."',
        NfcCategory.text => 'On a cupboard or the kettle. Big, simple steps, read aloud.',
        NfcCategory.music => 'By the bed or chair. One touch starts a favourite song.',
        NfcCategory.emergency => 'On a keychain, wallet or bag. Any phone can read who they are and whom to call.',
      };

  IconData get icon => switch (this) {
        NfcCategory.medicine => Icons.medication_rounded,
        NfcCategory.voice => Icons.record_voice_over_rounded,
        NfcCategory.text => Icons.sticky_note_2_rounded,
        NfcCategory.music => Icons.music_note_rounded,
        NfcCategory.emergency => Icons.emergency_rounded,
      };
}

NfcCategory nfcCategoryFrom(String? name) =>
    NfcCategory.values.where((c) => c.name == name).firstOrNull ?? NfcCategory.text;

/// A tag's set-up: `nfcTags/{tagId}`. The physical tag holds only
/// `cogne://tag/{tagId}` (plus plain text for emergency tags).
class NfcTagConfig {
  const NfcTagConfig({
    required this.tagId,
    required this.patientId,
    required this.category,
    required this.label,
    required this.createdByUid,
    required this.updatedAt,
    this.message = '',
    this.medicineName = '',
    this.dose = '',
    this.minGapHours = 4,
    this.audioUrl,
    this.musicTitle = '',
    this.musicLink = '',
    this.writtenAt,
  });

  final String tagId;
  final String patientId;
  final NfcCategory category;

  /// Short name for lists, e.g. "Morning pills" or "Fridge".
  final String label;
  final String createdByUid;
  final DateTime updatedAt;

  /// Text note; extra instructions for medicine; extra details for emergency.
  final String message;

  final String medicineName;
  final String dose;

  /// A second "taken" within this many hours is warned against.
  final int minGapHours;

  /// Voice message recording.
  final String? audioUrl;

  final String musicTitle;

  /// A YouTube, Spotify, JioSaavn… link.
  final String musicLink;

  /// When it was last written to a physical tag.
  final DateTime? writtenAt;

  factory NfcTagConfig.fromMap(Map<String, dynamic> m, {required String id}) {
    DateTime? ts(Object? v) => v is Timestamp ? v.toDate() : null;
    return NfcTagConfig(
      tagId: id,
      patientId: m['patientId'] as String? ?? '',
      category: nfcCategoryFrom(m['category'] as String?),
      label: m['label'] as String? ?? '',
      createdByUid: m['createdByUid'] as String? ?? '',
      updatedAt: ts(m['updatedAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      message: m['message'] as String? ?? '',
      medicineName: m['medicineName'] as String? ?? '',
      dose: m['dose'] as String? ?? '',
      minGapHours: (m['minGapHours'] as num?)?.toInt() ?? 4,
      audioUrl: m['audioUrl'] as String?,
      musicTitle: m['musicTitle'] as String? ?? '',
      musicLink: m['musicLink'] as String? ?? '',
      writtenAt: ts(m['writtenAt']),
    );
  }

  Map<String, dynamic> toMap() => {
        'patientId': patientId,
        'category': category.name,
        'label': label,
        'createdByUid': createdByUid,
        'updatedAt': Timestamp.fromDate(updatedAt),
        'message': message,
        'medicineName': medicineName,
        'dose': dose,
        'minGapHours': minGapHours,
        'audioUrl': audioUrl,
        'musicTitle': musicTitle,
        'musicLink': musicLink,
        if (writtenAt != null) 'writtenAt': Timestamp.fromDate(writtenAt!),
      };
}

/// One tap of a tag: `nfcScans/{scanId}`.
class NfcScan {
  const NfcScan({
    required this.scanId,
    required this.patientId,
    required this.tagId,
    required this.category,
    required this.label,
    required this.scannedAt,
    this.action = 'opened',
  });

  final String scanId;
  final String patientId;
  final String tagId;
  final NfcCategory category;
  final String label;
  final DateTime scannedAt;

  /// opened | taken (medicine confirmed) | skipped
  final String action;

  factory NfcScan.fromMap(Map<String, dynamic> m, {required String id}) => NfcScan(
        scanId: id,
        patientId: m['patientId'] as String? ?? '',
        tagId: m['tagId'] as String? ?? '',
        category: nfcCategoryFrom(m['category'] as String?),
        label: m['label'] as String? ?? '',
        scannedAt: (m['scannedAt'] as Timestamp?)?.toDate() ?? DateTime.fromMillisecondsSinceEpoch(0),
        action: m['action'] as String? ?? 'opened',
      );

  Map<String, dynamic> toMap() => {
        'patientId': patientId,
        'tagId': tagId,
        'category': category.name,
        'label': label,
        'scannedAt': Timestamp.fromDate(scannedAt),
        'action': action,
      };
}

/// The latest "taken" for this medicine within its safe gap, if any — when
/// set, the app warns instead of offering "I Took It" straight away.
NfcScan? recentDose(List<NfcScan> scans, NfcTagConfig tag, DateTime now) {
  final cutoff = now.subtract(Duration(hours: tag.minGapHours));
  final taken = scans.where((s) => s.tagId == tag.tagId && s.action == 'taken' && s.scannedAt.isAfter(cutoff)).toList()
    ..sort((a, b) => b.scannedAt.compareTo(a.scannedAt));
  return taken.firstOrNull;
}

// ---------------------------------------------------------------- the tag

const String tagUriPrefix = 'cogne://tag/';
const String androidPackage = 'com.smriticare.dementia_care';

/// The tag id from `cogne://tag/{id}`, or null for other tags.
String? tagIdFromUri(String? uri) {
  if (uri == null || !uri.startsWith(tagUriPrefix)) return null;
  final id = uri.substring(tagUriPrefix.length).split(RegExp(r'[/?#]')).first;
  return RegExp(r'^[A-Za-z0-9_-]{1,64}$').hasMatch(id) ? id : null;
}

/// The plain text written on an emergency tag, readable by any phone.
String emergencyTagText({
  required String name,
  required String contactName,
  required String contactPhone,
  String notes = '',
}) {
  final b = StringBuffer('I have memory loss (dementia) and may be confused. Please be patient with me.\n');
  b.write('My name: $name\n');
  if (contactPhone.isNotEmpty) {
    b.write('Please call: ${contactName.isEmpty ? 'my family' : contactName} $contactPhone\n');
  }
  if (notes.trim().isNotEmpty) b.write('${notes.trim()}\n');
  b.write('Emergency: 112');
  return b.toString();
}

/// One NDEF record, kept platform-free so it can be tested.
class TagRecord {
  const TagRecord(this.tnf, this.type, this.payload);

  /// 1 = well known, 4 = external.
  final int tnf;
  final Uint8List type;
  final Uint8List payload;

  static TagRecord uri(String uri) =>
      TagRecord(1, Uint8List.fromList([0x55]), Uint8List.fromList([0x00, ...utf8.encode(uri)]));

  static TagRecord text(String text, {String lang = 'en'}) {
    final l = utf8.encode(lang);
    return TagRecord(1, Uint8List.fromList([0x54]), Uint8List.fromList([l.length, ...l, ...utf8.encode(text)]));
  }

  /// Android Application Record: tapping opens cogne (or its store page).
  static TagRecord androidApp(String package) =>
      TagRecord(4, Uint8List.fromList(utf8.encode('android.com:pkg')), Uint8List.fromList(utf8.encode(package)));
}

/// What gets written to a tag for [tag].
///
/// Emergency tags start with the plain text and leave out the app record, so
/// a stranger's phone shows the text instead of trying to open an app they
/// don't have. Other tags open cogne when the phone is unlocked.
List<TagRecord> tagRecords(NfcTagConfig tag, {String? emergencyText}) => [
      if (tag.category == NfcCategory.emergency && emergencyText != null) TagRecord.text(emergencyText),
      TagRecord.uri('$tagUriPrefix${tag.tagId}'),
      if (tag.category != NfcCategory.emergency) TagRecord.androidApp(androidPackage),
    ];

/// Reads the tag id back out of raw records (well-known URI records).
String? tagIdFromRecords(List<TagRecord> records) {
  for (final r in records) {
    if (r.tnf == 1 && r.type.length == 1 && r.type.first == 0x55 && r.payload.isNotEmpty) {
      final id = tagIdFromUri(utf8.decode(r.payload.sublist(1), allowMalformed: true));
      if (id != null) return id;
    }
  }
  return null;
}

/// Bytes a tag must hold (NTAG213 has 144; NTAG215 has 504).
int tagBytes(List<TagRecord> records) => records.fold(
      0,
      (total, r) => total + 3 + r.type.length + r.payload.length + (r.payload.length > 255 ? 3 : 0),
    );
