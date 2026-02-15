// models/user_profile.dart
class UserProfile {
  final String tnumber;
  final String firstName;
  final String lastName;
  final String email;
  final String? department;
  final DateTime? createdAt;
  final String? userId;  // Firebase Auth UID

  UserProfile({
    required this.tnumber,
    required this.firstName,
    required this.lastName,
    required this.email,
    this.department,
    this.createdAt,
    this.userId,
  });

  // Computed property for full name
  String get fullName => '$firstName $lastName';

  // Create from Firestore document
  factory UserProfile.fromFirestore(Map<String, dynamic> json, String uid) {
    return UserProfile(
      tnumber: json['tnumber'] ?? '',
      firstName: json['firstName'] ?? '',
      lastName: json['lastName'] ?? '',
      email: json['email'] ?? '',
      department: json['department'],
      createdAt: json['createdAt'] != null 
          ? (json['createdAt'] as dynamic).toDate() 
          : null,
      userId: uid,
    );
  }

  // Convert to Map for Firestore
  Map<String, dynamic> toFirestore() {
    return {
      'tnumber': tnumber,
      'firstName': firstName,
      'lastName': lastName,
      'email': email,
      'department': department,
      'createdAt': createdAt ?? DateTime.now(),
    };
  }

  // Convert to Map for API calls
  Map<String, dynamic> toJson() {
    return {
      'tnumber': tnumber,
      'firstName': firstName,
      'lastName': lastName,
      'fullName': fullName,
      'email': email,
      'department': department,
      'userId': userId,
    };
  }
}