import 'dart:async';
import 'dart:io';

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
    required String area, // 'memories' | 'people'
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
    if (kIsWeb) {
      return UploadedMediaResult(
        urlOrPath: localPath,
        uploadedToCloud: false,
        warningMessage: 'Saved locally (web file upload skipped).',
      );
    }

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
    if (kIsWeb) throw UnsupportedError('Queued uploads are not supported on the web.');
    return _upload(localPath: localPath, storagePath: 'patients/$patientId/journal/$folder', contentType: contentType);
  }

  @override
  Future<String> uploadCuratedFile({
    required String patientId,
    required String localPath,
    required String area,
    required String contentType,
  }) {
    if (kIsWeb) {
      throw UnsupportedError('Uploading photos and audio from the web app is not supported yet.');
    }
    if (area != 'memories' && area != 'people') {
      throw ArgumentError.value(area, 'area', 'must be memories or people');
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
    final file = File(localPath);
    if (!file.existsSync()) {
      throw StateError('Selected file could not be found.');
    }
    final fileName = '${DateTime.now().millisecondsSinceEpoch}_'
        '${localPath.split(Platform.pathSeparator).last}';
    final ref = _storage.ref().child('$storagePath/$fileName');

    // Bound the upload instead of retrying for the SDK default of ten minutes.
    final task = ref.putFile(file, SettableMetadata(contentType: contentType));
    await task.timeout(
      uploadTimeout,
      onTimeout: () async {
        await task.cancel();
        throw TimeoutException('Media upload timed out', uploadTimeout);
      },
    );
    return ref.getDownloadURL();
  }
}
