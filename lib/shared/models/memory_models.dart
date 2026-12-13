import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dementia_care/shared/models/firestore_model_helper.dart';

/// Caregiver-approved album in `memoryAlbums/{albumId}`.
class MemoryAlbum {
  const MemoryAlbum({
    required this.albumId,
    required this.patientId,
    required this.title,
    required this.createdByUid,
    required this.updatedAt,
    this.description,
    this.coverPhotoUrl,
    this.category = 'family',
    this.isApproved = true,
  });

  final String albumId;
  final String patientId;
  final String title;
  final String? description;
  final String? coverPhotoUrl;
  final String category;
  final bool isApproved;
  final String createdByUid;
  final DateTime updatedAt;

  factory MemoryAlbum.fromMap(Map<String, dynamic> map, {String? id}) {
    return MemoryAlbum(
      albumId: id ?? (map['albumId'] as String? ?? ''),
      patientId: map['patientId'] as String? ?? '',
      title: map['title'] as String? ?? '',
      description: map['description'] as String?,
      coverPhotoUrl: map['coverPhotoUrl'] as String?,
      category: map['category'] as String? ?? 'family',
      isApproved: map['isApproved'] as bool? ?? true,
      createdByUid: map['createdByUid'] as String? ?? '',
      updatedAt: FirestoreModelHelper.parseDateTime(map['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'albumId': albumId,
      'patientId': patientId,
      'title': title,
      'description': description,
      'coverPhotoUrl': coverPhotoUrl,
      'category': category,
      'isApproved': isApproved,
      'createdByUid': createdByUid,
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }
}

/// Memory photo & story in `memories/{memoryId}`.
class MemoryItem {
  const MemoryItem({
    required this.memoryId,
    required this.albumId,
    required this.patientId,
    required this.title,
    required this.story,
    required this.createdByUid,
    required this.updatedAt,
    this.photoUrl,
    this.personName,
    this.relationship,
    this.lifeEvent,
    this.placeName,
    this.gentlePrompt,
    this.isApproved = true,
  });

  final String memoryId;
  final String albumId;
  final String patientId;
  final String title;
  final String story;
  final String? photoUrl;
  final String? personName;
  final String? relationship;
  final String? lifeEvent;
  final String? placeName;
  final String? gentlePrompt;
  final bool isApproved;
  final String createdByUid;
  final DateTime updatedAt;

  factory MemoryItem.fromMap(Map<String, dynamic> map, {String? id}) {
    return MemoryItem(
      memoryId: id ?? (map['memoryId'] as String? ?? ''),
      albumId: map['albumId'] as String? ?? '',
      patientId: map['patientId'] as String? ?? '',
      title: map['title'] as String? ?? '',
      story: map['story'] as String? ?? '',
      photoUrl: map['photoUrl'] as String?,
      personName: map['personName'] as String?,
      relationship: map['relationship'] as String?,
      lifeEvent: map['lifeEvent'] as String?,
      placeName: map['placeName'] as String?,
      gentlePrompt: map['gentlePrompt'] as String?,
      isApproved: map['isApproved'] as bool? ?? true,
      createdByUid: map['createdByUid'] as String? ?? '',
      updatedAt: FirestoreModelHelper.parseDateTime(map['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'memoryId': memoryId,
      'albumId': albumId,
      'patientId': patientId,
      'title': title,
      'story': story,
      'photoUrl': photoUrl,
      'personName': personName,
      'relationship': relationship,
      'lifeEvent': lifeEvent,
      'placeName': placeName,
      'gentlePrompt': gentlePrompt,
      'isApproved': isApproved,
      'createdByUid': createdByUid,
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }
}

/// Familiar person card in `familiarPeople/{personId}`.
class FamiliarPerson {
  const FamiliarPerson({
    required this.personId,
    required this.patientId,
    required this.name,
    required this.relationship,
    required this.category,
    required this.createdByUid,
    required this.updatedAt,
    this.photoUrl,
    this.audioIntroUrl,
    this.notes,
  });

  final String personId;
  final String patientId;
  final String name;
  final String relationship;
  final String category;
  final String? photoUrl;
  final String? audioIntroUrl;
  final String? notes;
  final String createdByUid;
  final DateTime updatedAt;

  factory FamiliarPerson.fromMap(Map<String, dynamic> map, {String? id}) {
    return FamiliarPerson(
      personId: id ?? (map['personId'] as String? ?? ''),
      patientId: map['patientId'] as String? ?? '',
      name: map['name'] as String? ?? '',
      relationship: map['relationship'] as String? ?? '',
      category: map['category'] as String? ?? 'family',
      photoUrl: map['photoUrl'] as String?,
      audioIntroUrl: map['audioIntroUrl'] as String?,
      notes: map['notes'] as String?,
      createdByUid: map['createdByUid'] as String? ?? '',
      updatedAt: FirestoreModelHelper.parseDateTime(map['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'personId': personId,
      'patientId': patientId,
      'name': name,
      'relationship': relationship,
      'category': category,
      'photoUrl': photoUrl,
      'audioIntroUrl': audioIntroUrl,
      'notes': notes,
      'createdByUid': createdByUid,
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }
}
