import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:ndef_record/ndef_record.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager_ndef/nfc_manager_ndef.dart';
import 'package:dementia_care/features/nfc_tags/domain/nfc_tag.dart';

enum NfcState { ready, off, unsupported }

/// The phone's NFC reader, abstracted so tests don't need hardware.
abstract class NfcDevice {
  Future<NfcState> state();

  /// Listens for tags while the app is in front. [onTag] gets the cogne tag
  /// id, or null for a tag that isn't a cogne tag.
  Future<void> startListening(void Function(String? tagId) onTag);
  Future<void> stopListening();

  /// Writes [records] to the next tag held to the phone. Returns null on
  /// success, or what went wrong.
  Future<String?> writeNextTag(List<TagRecord> records, {Duration timeout});

  /// The tag id that opened the app (tapped while it was closed), once.
  Future<String?> takeLaunchTagId();
}

class PhoneNfcDevice implements NfcDevice {
  static const _launch = MethodChannel('cogne/nfc_launch');
  bool _listening = false;

  bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<NfcState> state() async {
    if (!_android) return NfcState.unsupported;
    try {
      return switch (await NfcManager.instance.checkAvailability()) {
        NfcAvailability.enabled => NfcState.ready,
        NfcAvailability.disabled => NfcState.off,
        _ => NfcState.unsupported,
      };
    } catch (e) {
      debugPrint('NFC availability failed: $e');
      return NfcState.unsupported;
    }
  }

  static List<TagRecord> _records(NdefMessage? m) => [
        for (final r in m?.records ?? const <NdefRecord>[])
          TagRecord(
            switch (r.typeNameFormat) {
              TypeNameFormat.wellKnown => 1,
              TypeNameFormat.external => 4,
              _ => 0,
            },
            r.type,
            r.payload,
          ),
      ];

  @override
  Future<void> startListening(void Function(String? tagId) onTag) async {
    if (_listening || await state() != NfcState.ready) return;
    _listening = true;
    await NfcManager.instance.startSession(
      pollingOptions: {NfcPollingOption.iso14443, NfcPollingOption.iso15693},
      onDiscovered: (tag) async {
        final ndef = Ndef.from(tag);
        NdefMessage? message = ndef?.cachedMessage;
        try {
          message ??= await ndef?.read();
        } catch (e) {
          debugPrint('NFC read failed: $e');
        }
        onTag(tagIdFromRecords(_records(message)));
      },
    );
  }

  @override
  Future<void> stopListening() async {
    if (!_listening) return;
    _listening = false;
    try {
      await NfcManager.instance.stopSession();
    } catch (e) {
      debugPrint('NFC stop failed: $e');
    }
  }

  @override
  Future<String?> writeNextTag(List<TagRecord> records, {Duration timeout = const Duration(seconds: 30)}) async {
    final s = await state();
    if (s == NfcState.unsupported) return 'This device can\'t write NFC tags. Use an Android phone with NFC.';
    if (s == NfcState.off) return 'NFC is off. Turn it on in the phone\'s settings.';
    await stopListening();
    final done = Completer<String?>();
    final message = NdefMessage(records: [
      for (final r in records)
        NdefRecord(
          typeNameFormat: r.tnf == 4 ? TypeNameFormat.external : TypeNameFormat.wellKnown,
          type: r.type,
          identifier: Uint8List(0),
          payload: r.payload,
        ),
    ]);
    await NfcManager.instance.startSession(
      pollingOptions: {NfcPollingOption.iso14443, NfcPollingOption.iso15693},
      onDiscovered: (tag) async {
        final ndef = Ndef.from(tag);
        String? error;
        if (ndef == null) {
          error = 'This tag can\'t store links. Use an NTAG213/215/216 sticker or card.';
        } else if (!ndef.isWritable) {
          error = 'This tag is locked and can\'t be changed.';
        } else if (ndef.maxSize < message.byteLength) {
          error = 'This tag is too small (${ndef.maxSize} bytes; needs ${message.byteLength}). Use a bigger tag.';
        } else {
          try {
            await ndef.write(message: message);
          } catch (e) {
            error = 'Writing failed. Hold the phone still on the tag and try again.';
          }
        }
        await NfcManager.instance.stopSession();
        if (!done.isCompleted) done.complete(error);
      },
    );
    return done.future.timeout(timeout, onTimeout: () async {
      await NfcManager.instance.stopSession();
      return 'No tag found. Hold the back of the phone flat on the tag.';
    });
  }

  @override
  Future<String?> takeLaunchTagId() async {
    if (!_android) return null;
    try {
      return tagIdFromUri(await _launch.invokeMethod<String>('take'));
    } catch (_) {
      return null;
    }
  }
}
