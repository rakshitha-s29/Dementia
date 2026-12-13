import 'package:cloud_firestore/cloud_firestore.dart';

/// Shared helper to parse Firestore [Timestamp], ISO-8601 [String], or [DateTime]
/// consistently across all shared models.
class FirestoreModelHelper {
  FirestoreModelHelper._();

  static DateTime parseDateTime(dynamic value, {DateTime? fallback}) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String && value.isNotEmpty) {
      final parsed = DateTime.tryParse(value);
      if (parsed != null) return parsed;
    }
    return fallback ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }

  static DateTime? parseNullableDateTime(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value);
    }
    return null;
  }

  static List<String> parseStringList(dynamic value) {
    if (value is Iterable) {
      return value.whereType<String>().toList();
    }
    return const [];
  }
}
