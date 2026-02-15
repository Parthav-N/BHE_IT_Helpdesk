// models/ticket.dart
import 'package:flutter/material.dart';

class Ticket {
  final String id;
  final String title;
  final String description;
  final String status;
  final String tnumber;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final String? priority;
  final String? category;

  Ticket({
    required this.id,
    required this.title,
    required this.description,
    required this.status,
    required this.tnumber,
    required this.createdAt,
    this.updatedAt,
    this.priority,
    this.category,
  });

  // Factory constructor to create from JSON (when backend is connected)
  factory Ticket.fromJson(Map<String, dynamic> json) {
    return Ticket(
      id: json['id'] ?? '',
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      status: json['status'] ?? 'Open',
      tnumber: json['tnumber'] ?? '',
      createdAt: json['createdAt'] != null 
          ? DateTime.parse(json['createdAt']) 
          : DateTime.now(),
      updatedAt: json['updatedAt'] != null 
          ? DateTime.parse(json['updatedAt']) 
          : null,
      priority: json['priority'],
      category: json['category'],
    );
  }

  // Convert to JSON (for sending to backend)
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'status': status,
      'tnumber': tnumber,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
      'priority': priority,
      'category': category,
    };
  }

  // Helper method to get status color
  Color getStatusColor() {
    switch (status.toLowerCase()) {
      case 'resolved':
      case 'closed':
        return Colors.green;
      case 'in progress':
      case 'working':
        return Colors.orange;
      case 'urgent':
      case 'escalated':
        return Colors.red;
      default:
        return Colors.blue;
    }
  }

  // Helper method to format time
  String getTimeAgo() {
    final now = DateTime.now();
    final difference = now.difference(createdAt);
    
    if (difference.inDays > 0) {
      return '${difference.inDays} day${difference.inDays > 1 ? 's' : ''} ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours} hour${difference.inHours > 1 ? 's' : ''} ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes} minute${difference.inMinutes > 1 ? 's' : ''} ago';
    } else {
      return 'Just now';
    }
  }
}