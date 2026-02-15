import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_profile.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Auth state changes stream
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // Get current user
  User? get currentUser => _auth.currentUser;

  // Get current user profile from Firestore
  Future<UserProfile?> getCurrentUserProfile() async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        print('No current user');
        return null;
      }

      print('Fetching profile for user: ${user.uid}');
      
      final doc = await _firestore
          .collection('users')
          .doc(user.uid)
          .get();

      if (doc.exists && doc.data() != null) {
        print('User profile found in Firestore');
        return UserProfile.fromFirestore(doc.data()!, user.uid);
      }
      
      print('User profile not found in Firestore');
      return null;
    } catch (e) {
      print('Error fetching user profile: $e');
      return null;
    }
  }

  // Validate T-number format (T followed by 7 digits)
  bool isValidTNumber(String tnumber) {
    final regex = RegExp(r'^T\d{7}$');
    return regex.hasMatch(tnumber.toUpperCase());
  }

  // Helper method to validate email
  bool _isValidEmail(String email) {
    return RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email);
  }

  // Register with all details and store in Firestore
  Future<(String?, UserProfile?)> register({
    required String tnumber,
    required String firstName,
    required String lastName,
    required String email,
    required String password,
    String? department,
  }) async {
    try {
      print('Starting registration process...');
      
      // Validate T-number format
      if (!isValidTNumber(tnumber)) {
        return ('Invalid T-number format. Must be T followed by 7 digits.', null);
      }

      // Validate email format
      if (!_isValidEmail(email)) {
        return ('Please enter a valid email address.', null);
      }

      // Check password strength
      if (password.length < 6) {
        return ('Password must be at least 6 characters.', null);
      }

      // Check if T-number already exists
      print('Checking if T-number exists...');
      final existingUserQuery = await _firestore
          .collection('users')
          .where('tnumber', isEqualTo: tnumber.toUpperCase())
          .limit(1)
          .get();
      
      if (existingUserQuery.docs.isNotEmpty) {
        return ('This T-number is already registered.', null);
      }

      // Create Firebase Auth account
      print('Creating Firebase Auth account...');
      UserCredential credential;
      try {
        credential = await _auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        print('Firebase Auth account created: ${credential.user?.uid}');
      } catch (e) {
        print('Firebase Auth Error: $e');
        if (e is FirebaseAuthException) {
          switch (e.code) {
            case 'email-already-in-use':
              return ('This email is already registered.', null);
            case 'weak-password':
              return ('Password is too weak.', null);
            case 'invalid-email':
              return ('Invalid email address.', null);
            default:
              return ('Registration failed: ${e.message}', null);
          }
        }
        return ('Registration failed. Please try again.', null);
      }

      if (credential.user != null) {
        // Set display name
        try {
          await credential.user!.updateDisplayName('$firstName $lastName');
          print('Display name updated');
        } catch (e) {
          print('Error updating display name: $e');
        }
        
        // Create user profile
        final userProfile = UserProfile(
          tnumber: tnumber.toUpperCase(),
          firstName: firstName,
          lastName: lastName,
          email: email,
          department: department,
          createdAt: DateTime.now(),
          userId: credential.user!.uid,
        );
        
        // Store user data in Firestore
        print('Saving user profile to Firestore...');
        try {
          await _firestore
              .collection('users')
              .doc(credential.user!.uid)
              .set(userProfile.toFirestore());
          print('User profile saved successfully!');
        } catch (e) {
          print('ERROR: Could not save to Firestore: $e');
          // If Firestore save fails, delete the auth account
          await credential.user!.delete();
          return ('Failed to save user data. Please try again.', null);
        }
        
        print('Registration completed successfully!');
        return (null, userProfile); // Success
      }
      
      return ('Registration failed. Please try again.', null);
    } catch (e) {
      print('Unexpected error in register: $e');
      return ('An unexpected error occurred. Please try again.', null);
    }
  }

  // Sign in and fetch user profile from Firestore
  Future<(String?, UserProfile?)> signIn({
    required String loginId,
    required String password,
  }) async {
    try {
      print('Starting sign in process...');
      String email;
      
      // Check if it's a T-number or email
      if (isValidTNumber(loginId)) {
        print('Login with T-number: $loginId');
        // Look up email by T-number in Firestore
        final userQuery = await _firestore
            .collection('users')
            .where('tnumber', isEqualTo: loginId.toUpperCase())
            .limit(1)
            .get();
        
        if (userQuery.docs.isEmpty) {
          return ('No account found with this T-number.', null);
        }
        
        email = userQuery.docs.first.data()['email'];
        print('Found email for T-number: $email');
      } else if (_isValidEmail(loginId)) {
        email = loginId;
        print('Login with email: $email');
      } else {
        return ('Please enter a valid email address or T-number.', null);
      }
      
      // Sign in with Firebase Auth
      print('Attempting Firebase Auth sign in...');
      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      print('Firebase Auth sign in successful: ${credential.user?.uid}');

      if (credential.user != null) {
        // Fetch user profile from Firestore
        print('Fetching user profile from Firestore...');
        final userProfile = await getCurrentUserProfile();
        
        if (userProfile != null) {
          print('Sign in completed successfully!');
          return (null, userProfile); // Success
        } else {
          print('User profile not found in Firestore');
          return ('User profile not found. Please contact support.', null);
        }
      }
      
      return ('Sign in failed. Please try again.', null);
    } on FirebaseAuthException catch (e) {
      print('FirebaseAuthException: ${e.code} - ${e.message}');
      switch (e.code) {
        case 'user-not-found':
          return ('No account found with this email.', null);
        case 'wrong-password':
          return ('Incorrect password.', null);
        case 'invalid-email':
          return ('Invalid email format.', null);
        case 'user-disabled':
          return ('This account has been disabled.', null);
        case 'too-many-requests':
          return ('Too many attempts. Please try again later.', null);
        case 'invalid-credential':
          return ('Invalid email or password.', null);
        default:
          return ('Sign in failed: ${e.message}', null);
      }
    } catch (e) {
      print('Unexpected error in signIn: $e');
      return ('An unexpected error occurred: $e', null);
    }
  }

  // Sign out
  Future<void> signOut() async {
    try {
      print('Signing out...');
      await _auth.signOut();
      print('Sign out successful');
    } catch (e) {
      print('Sign out error: $e');
    }
  }

  // Update user profile in Firestore
  Future<bool> updateUserProfile({
    String? firstName,
    String? lastName,
    String? department,
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return false;

      final updates = <String, dynamic>{};
      if (firstName != null) updates['firstName'] = firstName;
      if (lastName != null) updates['lastName'] = lastName;
      if (department != null) updates['department'] = department;

      await _firestore
          .collection('users')
          .doc(user.uid)
          .update(updates);

      // Update display name if name changed
      if (firstName != null || lastName != null) {
        final profile = await getCurrentUserProfile();
        if (profile != null) {
          await user.updateDisplayName(profile.fullName);
        }
      }

      return true;
    } catch (e) {
      print('Error updating profile: $e');
      return false;
    }
  }

  // Reset password
  Future<String?> resetPassword(String email) async {
    try {
      if (!_isValidEmail(email)) {
        return 'Invalid email format.';
      }

      await _auth.sendPasswordResetEmail(email: email);
      return null; // Success
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found') {
        return 'No account found with this email.';
      }
      return 'Failed to send reset email: ${e.message}';
    } catch (e) {
      return 'An unexpected error occurred.';
    }
  }
}