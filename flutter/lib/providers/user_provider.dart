import 'package:flutter/material.dart';
import '../models/user_profile.dart';

class UserProvider extends ChangeNotifier {
  UserProfile? _currentUser;
  
  UserProfile? get currentUser => _currentUser;
  
  // Getters for easy access to user properties
  String get tnumber => _currentUser?.tnumber ?? '';
  String get firstName => _currentUser?.firstName ?? '';
  String get lastName => _currentUser?.lastName ?? '';
  String get fullName => _currentUser?.fullName ?? '';
  String get email => _currentUser?.email ?? '';
  String? get department => _currentUser?.department;
  
  // Check if user is logged in
  bool get isLoggedIn => _currentUser != null;
  
  // Set the current user (called after login/register)
  void setUser(UserProfile user) {
    _currentUser = user;
    notifyListeners();
  }
  
  // Update user details
  void updateUser({
    String? firstName,
    String? lastName,
    String? email,
    String? department,
  }) {
    if (_currentUser != null) {
      _currentUser = UserProfile(
        tnumber: _currentUser!.tnumber,
        firstName: firstName ?? _currentUser!.firstName,
        lastName: lastName ?? _currentUser!.lastName,
        email: email ?? _currentUser!.email,
        department: department ?? _currentUser!.department,
      );
      notifyListeners();
    }
  }
  
  // Clear user (logout)
  void clearUser() {
    _currentUser = null;
    notifyListeners();
  }
  
  // Get user data as Map for API calls
  Map<String, dynamic> getUserDataForAPI() {
    if (_currentUser == null) return {};
    
    return {
      'tnumber': tnumber,
      'firstName': firstName,
      'lastName': lastName,
      'fullName': fullName,
      'email': email,
      'department': department,
    };
  }
}