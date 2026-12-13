import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dementia_care/shared/models/firestore_model_helper.dart';

/// Doctor profile stored in `doctors/{doctorUid}`.
class DoctorProfile {
  const DoctorProfile({
    required this.doctorUid,
    required this.name,
    required this.specialization,
    required this.contactPhone,
    required this.hospitalOrClinic,
    required this.updatedAt,
    this.email,
  });

  final String doctorUid;
  final String name;
  final String specialization;
  final String contactPhone;
  final String hospitalOrClinic;
  final String? email;
  final DateTime updatedAt;

  factory DoctorProfile.fromMap(Map<String, dynamic> map, {String? id}) {
    return DoctorProfile(
      doctorUid: id ?? (map['doctorUid'] as String? ?? ''),
      name: map['name'] as String? ?? '',
      specialization: map['specialization'] as String? ?? '',
      contactPhone: map['contactPhone'] as String? ?? '',
      hospitalOrClinic: map['hospitalOrClinic'] as String? ?? '',
      email: map['email'] as String?,
      updatedAt: FirestoreModelHelper.parseDateTime(map['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'doctorUid': doctorUid,
      'name': name,
      'specialization': specialization,
      'contactPhone': contactPhone,
      'hospitalOrClinic': hospitalOrClinic,
      'email': email,
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }
}

/// Medical appointment record in `appointments/{appointmentId}`.
class AppointmentRecord {
  const AppointmentRecord({
    required this.appointmentId,
    required this.patientId,
    required this.doctorUid,
    required this.doctorName,
    required this.hospitalOrClinic,
    required this.scheduledAt,
    required this.updatedAt,
    this.reason,
    this.notes,
    this.status = 'upcoming',
  });

  final String appointmentId;
  final String patientId;
  final String doctorUid;
  final String doctorName;
  final String hospitalOrClinic;
  final DateTime scheduledAt;
  final String? reason;
  final String? notes;
  final String status; // upcoming | completed | cancelled
  final DateTime updatedAt;

  factory AppointmentRecord.fromMap(Map<String, dynamic> map, {String? id}) {
    return AppointmentRecord(
      appointmentId: id ?? (map['appointmentId'] as String? ?? ''),
      patientId: map['patientId'] as String? ?? '',
      doctorUid: map['doctorUid'] as String? ?? '',
      doctorName: map['doctorName'] as String? ?? '',
      hospitalOrClinic: map['hospitalOrClinic'] as String? ?? '',
      scheduledAt: FirestoreModelHelper.parseDateTime(map['scheduledAt']),
      reason: map['reason'] as String?,
      notes: map['notes'] as String?,
      status: map['status'] as String? ?? 'upcoming',
      updatedAt: FirestoreModelHelper.parseDateTime(map['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'appointmentId': appointmentId,
      'patientId': patientId,
      'doctorUid': doctorUid,
      'doctorName': doctorName,
      'hospitalOrClinic': hospitalOrClinic,
      'scheduledAt': Timestamp.fromDate(scheduledAt),
      'reason': reason,
      'notes': notes,
      'status': status,
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }
}

/// Uploaded PDF/image medical report metadata in `medicalReports/{reportId}`.
class MedicalReport {
  const MedicalReport({
    required this.reportId,
    required this.patientId,
    required this.uploadedByUid,
    required this.title,
    required this.fileUrl,
    required this.fileType,
    required this.reportDate,
    required this.createdAt,
    this.notes,
  });

  final String reportId;
  final String patientId;
  final String uploadedByUid;
  final String title;
  final String fileUrl;
  final String fileType; // pdf | image
  final DateTime reportDate;
  final String? notes;
  final DateTime createdAt;

  factory MedicalReport.fromMap(Map<String, dynamic> map, {String? id}) {
    return MedicalReport(
      reportId: id ?? (map['reportId'] as String? ?? ''),
      patientId: map['patientId'] as String? ?? '',
      uploadedByUid: map['uploadedByUid'] as String? ?? '',
      title: map['title'] as String? ?? '',
      fileUrl: map['fileUrl'] as String? ?? '',
      fileType: map['fileType'] as String? ?? 'pdf',
      reportDate: FirestoreModelHelper.parseDateTime(map['reportDate']),
      notes: map['notes'] as String?,
      createdAt: FirestoreModelHelper.parseDateTime(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'reportId': reportId,
      'patientId': patientId,
      'uploadedByUid': uploadedByUid,
      'title': title,
      'fileUrl': fileUrl,
      'fileType': fileType,
      'reportDate': Timestamp.fromDate(reportDate),
      'notes': notes,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
