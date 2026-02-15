class UserProfile {
  final String tnumber;
  final String firstName;
  final String lastName;
  final String email;
  final String? department;

  UserProfile({
    required this.tnumber,
    required this.firstName,
    required this.lastName,
    required this.email,
    this.department,
  });

  String get fullName => '$firstName $lastName';

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      tnumber: json['tnumber'] ?? '',
      firstName: json['firstName'] ?? '',
      lastName: json['lastName'] ?? '',
      email: json['email'] ?? '',
      department: json['department'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'tnumber': tnumber,
      'firstName': firstName,
      'lastName': lastName,
      'email': email,
      'department': department,
    };
  }
}