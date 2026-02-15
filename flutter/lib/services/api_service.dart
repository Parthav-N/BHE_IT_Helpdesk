import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/ticket.dart';
import '../models/user_profile.dart';

class ApiService {
  // ⚠️ YOUR NGROK URL
  static const String baseUrl = 'https://jayme-evaluable-aryanna.ngrok-free.dev';
  
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  Map<String, String> get headers => {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  // ============================================
  // USER CONTEXT
  // ============================================
  
  Future<Map<String, dynamic>> _getUserContext() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return {
        'uid': 'anonymous',
        'firstName': 'Guest',
        'tnumber': 'T000000'
      };

      final doc = await _firestore.collection('users').doc(user.uid).get();
      
      if (doc.exists && doc.data() != null) {
        final profile = UserProfile.fromFirestore(doc.data()!, user.uid);
        return profile.toJson();
      }
      
      return {
        'uid': user.uid,
        'firstName': 'User',
        'tnumber': 'T000000'
      };
    } catch (e) {
      print('Error getting user context: $e');
      return {
        'uid': 'anonymous',
        'firstName': 'Guest',
        'tnumber': 'T000000'
      };
    }
  }

  // ============================================
  // CHAT OPERATIONS
  // ============================================
  
  Future<ChatResponse> sendChatMessage({
    required String message,
    Map<String, dynamic>? userContext,
  }) async {
    try {
      final context = userContext ?? await _getUserContext();
      
      final url = '$baseUrl/api/chat';
      print('🌐 Sending to: $url');
      print('📦 Message: $message');
      print('👤 User context: $context');
      
      final response = await http.post(
        Uri.parse(url),
        headers: headers,
        body: json.encode({
          'message': message,
          'user': context,
        }),
      ).timeout(const Duration(seconds: 30));

      print('✅ Response status: ${response.statusCode}');
      print('📄 Response body: ${response.body}');

      if (response.statusCode == 200) {
        final jsonData = json.decode(response.body);
        return ChatResponse(
          message: jsonData['response'] ?? '',
          ticketId: jsonData['ticket_id'],
          confidence: (jsonData['confidence'] ?? 0.0).toDouble(),
        );
      } else {
        print('❌ Error response: ${response.statusCode}');
        throw Exception('Server returned ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Exception in sendChatMessage: $e');
      rethrow;
    }
  }

  // ============================================
  // TICKET OPERATIONS
  // ============================================
  
  /// Fetch all tickets for a T-number
  Future<List<Ticket>> fetchTickets(String tnumber) async {
    try {
      print('📋 Fetching tickets for: $tnumber');
      
      // TODO: Implement actual API call when Remedy integration is ready
      // For now, return empty list (no backend endpoint yet)
      /*
      final response = await http.get(
        Uri.parse('$baseUrl/api/tickets/$tnumber'),
        headers: headers,
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final List<dynamic> jsonData = json.decode(response.body);
        return jsonData.map((json) => Ticket.fromJson(json)).toList();
      }
      */
      
      await Future.delayed(const Duration(milliseconds: 500));
      return [];
    } catch (e) {
      print('❌ Error fetching tickets: $e');
      return [];
    }
  }

  /// Get single ticket details
  Future<Ticket?> getTicket(String ticketId) async {
    try {
      print('🎫 Fetching ticket: $ticketId');
      
      // TODO: Implement actual API call
      /*
      final response = await http.get(
        Uri.parse('$baseUrl/api/ticket/$ticketId'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        return Ticket.fromJson(json.decode(response.body));
      }
      */
      
      return null;
    } catch (e) {
      print('❌ Error fetching ticket details: $e');
      return null;
    }
  }

  /// Create a new ticket
  Future<String?> createTicket({
    required String tnumber,
    required String title,
    required String description,
    String? category,
    String? priority,
  }) async {
    try {
      print('✉️ Creating ticket for: $tnumber');
      
      // TODO: Implement actual API call
      /*
      final response = await http.post(
        Uri.parse('$baseUrl/api/tickets'),
        headers: headers,
        body: json.encode({
          'tnumber': tnumber,
          'title': title,
          'description': description,
          'category': category,
          'priority': priority,
        }),
      );

      if (response.statusCode == 201) {
        final jsonData = json.decode(response.body);
        return jsonData['ticket_id'];
      }
      */
      
      return null;
    } catch (e) {
      print('❌ Error creating ticket: $e');
      return null;
    }
  }

  // ============================================
  // HEALTH CHECK
  // ============================================
  
  Future<bool> healthCheck() async {
    try {
      print('🏥 Health check: $baseUrl/health');
      
      final response = await http.get(
        Uri.parse('$baseUrl/health'),
        headers: headers,
      ).timeout(const Duration(seconds: 5));

      print('🏥 Health status: ${response.statusCode}');
      return response.statusCode == 200;
    } catch (e) {
      print('❌ Health check failed: $e');
      return false;
    }
  }
}

// ============================================
// RESPONSE MODELS
// ============================================

class ChatResponse {
  final String message;
  final String? ticketId;
  final double confidence;

  ChatResponse({
    required this.message,
    this.ticketId,
    required this.confidence,
  });
}