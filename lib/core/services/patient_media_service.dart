import 'dart:async';
import 'dart:io';

import 'package:cross_file/cross_file.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

/// Result of uploading patient journal media (cloud URL or local fallback path).
class UploadedMediaResult {
  const UploadedMediaResult({
    required this.urlOrPath,
    required this.uploadedToCloud,
    this.warningMessage,
  });

  final String urlOrPath;
  final bool uploadedToCloud;
  final String? warningMessage;
}

/// Uploads patient journal photos and voice notes to Firebase Storage.
abstract class PatientMediaService {
  Future<UploadedMediaResult> uploadJournalFile({
    required String patientId,
    required String localPath,
    required String folder, // 'photos' | 'voice'
    required String contentType,
  });

  /// Retries a journal upload that was saved on the phone while offline.
  /// Unlike [uploadJournalFile] it never falls back: it returns the cloud URL
  /// or throws, so the sync outbox knows whether to keep the item.
  Future<String> uploadJournalFileOrThrow({
    required String patientId,
    required String localPath,
    required String folder,
    required String contentType,
  });

  /// Uploads caregiver-curated Memory Lane / My People media.
  ///
  /// Unlike journal media there is no local fallback: the patient's phone could
  /// never open a file stored on the caregiver's phone. Throws on failure.
  Future<String> uploadCuratedFile({
    required String patientId,
    required String localPath,
    required String area, // 'memories' | 'people' | 'nfc'
    required String contentType,
  });
}

class FirebasePatientMediaService implements PatientMediaService {
  FirebasePatientMediaService({FirebaseStorage? storage}) : _storage = storage ?? FirebaseStorage.instance;

  final FirebaseStorage _storage;

  static const Duration uploadTimeout = Duration(seconds: 25);

  @override
  Future<UploadedMediaResult> uploadJournalFile({
    required String patientId,
    required String localPath,
    required String folder,
    required String contentType,
  }) async {
    try {
      final downloadUrl = await _upload(
        localPath: localPath,
        storagePath: 'patients/$patientId/journal/$folder',
        contentType: contentType,
      );
      return UploadedMediaResult(
        urlOrPath: downloadUrl,
        uploadedToCloud: true,
      );
    } catch (error) {
      // Keep the local path when offline or before Firebase Storage bucket setup
      // so patient journal content is never lost.
      debugPrint('Journal media upload fallback to local path: $error');
      return UploadedMediaResult(
        urlOrPath: localPath,
        uploadedToCloud: false,
        warningMessage: 'Saved on this phone (cloud media sync requires internet & Firebase Storage setup).',
      );
    }
  }

  @override
  Future<String> uploadJournalFileOrThrow({
    required String patientId,
    required String localPath,
    required String folder,
    required String contentType,
  }) {
    return _upload(localPath: localPath, storagePath: 'patients/$patientId/journal/$folder', contentType: contentType);
  }

  @override
  Future<String> uploadCuratedFile({
    required String patientId,
    required String localPath,
    required String area,
    required String contentType,
  }) {
    if (area != 'memories' && area != 'people' && area != 'nfc') {
      throw ArgumentError.value(area, 'area', 'must be memories, people or nfc');
    }
    return _upload(
      localPath: localPath,
      storagePath: 'patients/$patientId/$area',
      contentType: contentType,
    );
  }

  Future<String> _upload({
    required String localPath,
    required String storagePath,
    required String contentType,
  }) async {
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final metadata = SettableMetadata(contentType: contentType);
    final UploadTask Function(Reference ref) start;
    final String fileName;
    if (kIsWeb) {
      // In the browser a picked or recorded file is a temporary blob: URL,
      // not a path on disk, so read its bytes and upload those.
      final bytes = await XFile(localPath).readAsBytes();
      if (bytes.isEmpty) throw StateError('Selected file could not be read.');
      fileName = '${stamp}_upload.${_extensionFor(contentType)}';
      start = (ref) => ref.putData(bytes, metadata);
    } else {
      final file = File(localPath);
      if (!file.existsSync()) {
        throw StateError('Selected file could not be found.');
      }
      fileName = '${stamp}_${localPath.split(Platform.pathSeparator).last}';
      start = (ref) => ref.putFile(file, metadata);
    }
    final ref = _storage.ref().child('$storagePath/$fileName');

    // Bound the upload instead of retrying for the SDK default of ten minutes.
    final task = start(ref);
    await task.timeout(
      uploadTimeout,
      onTimeout: () async {
        await task.cancel();
        throw TimeoutException('Media upload timed out', uploadTimeout);
      },
    );
    return ref.getDownloadURL();
  }

  static String _extensionFor(String contentType) => switch (contentType) {
        'image/png' => 'png',
        'image/webp' => 'webp',
        'image/jpeg' => 'jpg',
        'audio/mp4' || 'audio/aac' || 'audio/m4a' => 'm4a',
        'audio/webm' => 'webm',
        'audio/mpeg' => 'mp3',
        _ => 'bin',
      };
}
