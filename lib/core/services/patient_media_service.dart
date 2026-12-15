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
}

class FirebasePatientMediaService implements PatientMediaService {
  FirebasePatientMediaService({FirebaseStorage? storage})
      : _storage = storage ?? FirebaseStorage.instance;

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
      final file = File(localPath);
      if (!file.existsSync()) {
        throw StateError('Selected file could not be found.');
      }
      final fileName = '${DateTime.now().millisecondsSinceEpoch}_'
          '${localPath.split(Platform.pathSeparator).last}';
      final ref = _storage
          .ref()
          .child('patients/$patientId/journal/$folder/$fileName');

      // Bound the upload so an offline save falls back to the local file
      // instead of retrying for the SDK default of ten minutes.
      final task = ref.putFile(file, SettableMetadata(contentType: contentType));
      await task.timeout(
        uploadTimeout,
        onTimeout: () async {
          await task.cancel();
          throw TimeoutException('Journal media upload timed out', uploadTimeout);
        },
      );
      final downloadUrl = await ref.getDownloadURL();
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
        warningMessage:
            'Saved on this phone (cloud media sync requires internet & Firebase Storage setup).',
      );
    }
  }
}
