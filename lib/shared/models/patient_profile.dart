import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dementia_care/shared/models/firestore_model_helper.dart';
import 'package:dementia_care/shared/models/healthcare_models.dart';

/// Patient profile stored in `patients/{patientId}`.
class PatientProfile {
  const PatientProfile({
    required this.patientId,
    required this.patientUid,
    required this.fullName,
    required this.preferredName,
    required this.primaryCaregiverUid,
    required this.createdAt,
    required this.updatedAt,
    this.caregiverUids = const [],
    this.assignedHealthcareUids = const [],
    this.age,
    this.preferredLanguage = 'en',
    this.emergencyContactName,
    this.emergencyContactPhone,
    this.dailyActivityLimit = 5,
    this.preferredActivities = const [],
    this.clinicianDiagnosisNote,
    this.clinicianSeverityCategory,
    this.maxAllowedDifficulty = 'advanced',
    this.clinicalInfo,
    this.gender,
    this.aboutMe = const {},
  });

  final String patientId;
  final String patientUid;
  final String fullName;
  final String preferredName;
  final String primaryCaregiverUid;
  final List<String> caregiverUids;
  final List<String> assignedHealthcareUids;
  final int? age;
  final String preferredLanguage;
  final String? emergencyContactName;
  final String? emergencyContactPhone;
  final int dailyActivityLimit;
  final List<String> preferredActivities;

  /// Clinician-entered metadata (never generated or modified by AI).
  final String? clinicianDiagnosisNote;
  final String? clinicianSeverityCategory;
  final String maxAllowedDifficulty;

  /// Structured clinical information entered by an assigned professional.
  final ClinicalInfo? clinicalInfo;

  /// female | male | other | notSaid (null: not set).
  final String? gender;

  /// "About me" answers by topic key (see aboutMeTopics), written by the
  /// patient or a caregiver, like the Alzheimer's Society "This is me" form.
  final Map<String, String> aboutMe;


  final DateTime createdAt;
  final DateTime updatedAt;

  factory PatientProfile.fromMap(Map<String, dynamic> map, {String? id}) {
    return PatientProfile(
      patientId: id ?? (map['patientId'] as String? ?? ''),
      patientUid: map['patientUid'] as String? ?? '',
      fullName: map['fullName'] as String? ?? '',
      preferredName: map['preferredName'] as String? ?? '',
      primaryCaregiverUid: map['primaryCaregiverUid'] as String? ?? '',
      caregiverUids: FirestoreModelHelper.parseStringList(map['caregiverUids']),
      assignedHealthcareUids: FirestoreModelHelper.parseStringList(map['assignedHealthcareUids']),
      age: (map['age'] as num?)?.toInt(),
      preferredLanguage: map['preferredLanguage'] as String? ?? 'en',
      emergencyContactName: map['emergencyContactName'] as String?,
      emergencyContactPhone: map['emergencyContactPhone'] as String?,
      dailyActivityLimit: (map['dailyActivityLimit'] as num?)?.toInt() ?? 5,
      preferredActivities: FirestoreModelHelper.parseStringList(map['preferredActivities']),
      clinicianDiagnosisNote: map['clinicianDiagnosisNote'] as String?,
      clinicianSeverityCategory: map['clinicianSeverityCategory'] as String?,
      maxAllowedDifficulty: map['maxAllowedDifficulty'] as String? ?? 'advanced',
      clinicalInfo: map['clinicalInfo'] is Map
          ? ClinicalInfo.fromMap(Map<String, dynamic>.from(map['clinicalInfo'] as Map))
          : null,
      gender: map['gender'] as String?,
      aboutMe: map['aboutMe'] is Map
          ? {
              for (final e in (map['aboutMe'] as Map).entries)
                if (e.value is String && (e.value as String).trim().isNotEmpty) e.key.toString(): e.value as String,
            }
          : const {},
      createdAt: FirestoreModelHelper.parseDateTime(map['createdAt']),
      updatedAt: FirestoreModelHelper.parseDateTime(map['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'patientId': patientId,
      'patientUid': patientUid,
      'fullName': fullName,
      'preferredName': preferredName,
      'primaryCaregiverUid': primaryCaregiverUid,
      'caregiverUids': caregiverUids,
      'assignedHealthcareUids': assignedHealthcareUids,
      'age': age,
      'preferredLanguage': preferredLanguage,
      'emergencyContactName': emergencyContactName,
      'emergencyContactPhone': emergencyContactPhone,
      'dailyActivityLimit': dailyActivityLimit,
      'preferredActivities': preferredActivities,
      'clinicianDiagnosisNote': clinicianDiagnosisNote,
      'clinicianSeverityCategory': clinicianSeverityCategory,
      'maxAllowedDifficulty': maxAllowedDifficulty,
      'clinicalInfo': clinicalInfo?.toMap(),
      'gender': gender,
      'aboutMe': aboutMe,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }
}

/// Relationship linking a caregiver to a patient in `caregiverLinks/{linkId}`.
class CaregiverLink {
  const CaregiverLink({
    required this.linkId,
    required this.caregiverUid,
    required this.patientId,
    required this.patientUid,
    required this.relationship,
    required this.createdAt,
    this.isPrimary = true,
    this.status = 'active',
  });

  final String linkId;
  final String caregiverUid;
  final String patientId;
  final String patientUid;
  final String relationship;
  final bool isPrimary;
  final String status;
  final DateTime createdAt;

  factory CaregiverLink.fromMap(Map<String, dynamic> map, {String? id}) {
    return CaregiverLink(
      linkId: id ?? (map['linkId'] as String? ?? ''),
      caregiverUid: map['caregiverUid'] as String? ?? '',
      patientId: map['patientId'] as String? ?? '',
      patientUid: map['patientUid'] as String? ?? '',
      relationship: map['relationship'] as String? ?? 'Caregiver',
      isPrimary: map['isPrimary'] as bool? ?? true,
      status: map['status'] as String? ?? 'active',
      createdAt: FirestoreModelHelper.parseDateTime(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'linkId': linkId,
      'caregiverUid': caregiverUid,
      'patientId': patientId,
      'patientUid': patientUid,
      'relationship': relationship,
      'isPrimary': isPrimary,
      'status': status,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}

/// Assignment granting a healthcare professional access in `healthcareAssignments/{assignmentId}`.
class HealthcareAssignment {
  const HealthcareAssignment({
    required this.assignmentId,
    required this.healthcareUid,
    required this.patientId,
    required this.patientUid,
    required this.assignedByCaregiverUid,
    required this.createdAt,
    this.status = 'active',
    this.clinicName,
  });

  final String assignmentId;
  final String healthcareUid;
  final String patientId;
  final String patientUid;
  final String assignedByCaregiverUid;
  final String status;
  final String? clinicName;
  final DateTime createdAt;

  factory HealthcareAssignment.fromMap(Map<String, dynamic> map, {String? id}) {
    return HealthcareAssignment(
      assignmentId: id ?? (map['assignmentId'] as String? ?? ''),
      healthcareUid: map['healthcareUid'] as String? ?? '',
      patientId: map['patientId'] as String? ?? '',
      patientUid: map['patientUid'] as String? ?? '',
      assignedByCaregiverUid: map['assignedByCaregiverUid'] as String? ?? '',
      status: map['status'] as String? ?? 'active',
      clinicName: map['clinicName'] as String?,
      createdAt: FirestoreModelHelper.parseDateTime(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'assignmentId': assignmentId,
      'healthcareUid': healthcareUid,
      'patientId': patientId,
      'patientUid': patientUid,
      'assignedByCaregiverUid': assignedByCaregiverUid,
      'status': status,
      'clinicName': clinicName,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
