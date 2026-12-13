import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dementia_care/shared/models/firestore_model_helper.dart';
import 'package:dementia_care/shared/models/user_role.dart';

/// Authenticated application user stored in `users/{uid}`.
class AppUser {
  const AppUser({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.role,
    required this.createdAt,
    required this.updatedAt,
    this.phoneNumber,
    this.preferredLanguage = 'en',
    this.linkedPatientId,
    this.isActive = true,
  });

  final String uid;
  final String email;
  final String displayName;
  final UserRole role;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? phoneNumber;
  final String preferredLanguage;

  /// Set for patient accounts so they resolve directly to `patients/{linkedPatientId}`.
  final String? linkedPatientId;
  final bool isActive;

  factory AppUser.fromMap(Map<String, dynamic> map, {String? id}) {
    final role = UserRole.fromValue(map['role'] as String?) ?? UserRole.patient;
    return AppUser(
      uid: id ?? (map['uid'] as String? ?? ''),
      email: map['email'] as String? ?? '',
      displayName: map['displayName'] as String? ?? '',
      role: role,
      createdAt: FirestoreModelHelper.parseDateTime(map['createdAt']),
      updatedAt: FirestoreModelHelper.parseDateTime(map['updatedAt']),
      phoneNumber: map['phoneNumber'] as String?,
      preferredLanguage: map['preferredLanguage'] as String? ?? 'en',
      linkedPatientId: map['linkedPatientId'] as String?,
      isActive: map['isActive'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'displayName': displayName,
      'role': role.firestoreValue,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'phoneNumber': phoneNumber,
      'preferredLanguage': preferredLanguage,
      'linkedPatientId': linkedPatientId,
      'isActive': isActive,
    };
  }

  AppUser copyWith({
    String? displayName,
    String? phoneNumber,
    String? preferredLanguage,
    String? linkedPatientId,
    bool? isActive,
    DateTime? updatedAt,
  }) {
    return AppUser(
      uid: uid,
      email: email,
      displayName: displayName ?? this.displayName,
      role: role,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      preferredLanguage: preferredLanguage ?? this.preferredLanguage,
      linkedPatientId: linkedPatientId ?? this.linkedPatientId,
      isActive: isActive ?? this.isActive,
    );
  }
}
