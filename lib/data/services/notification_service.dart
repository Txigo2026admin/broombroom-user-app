import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';

class AppNotification {
  final String id;
  final String title;
  final String message;
  final String type;
  final DateTime createdAt;

  const AppNotification({
    required this.id,
    required this.title,
    this.message = '',
    this.type = 'general',
    required this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final desc =
        (json['description'] ??
                json['message'] ??
                json['body'] ??
                json['desc'] ??
                json['content'] ??
                json['text'] ??
                '')
            .toString()
            .trim();
    final title = (json['title'] ?? desc).toString().trim();

    return AppNotification(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      title: title,
      message: desc == title && json['title'] == null ? '' : desc,
      type: (json['type'] ?? 'general').toString().trim(),
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

class NotificationService {
  /// Fetches active notifications created in Admin via GET /api/notifications
  static Future<List<AppNotification>> getNotifications({
    String? phone,
    String? email,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final resolvedPhone =
          (phone != null && phone.trim().isNotEmpty)
              ? phone.trim()
              : (prefs.getString('phone_number') ??
                  prefs.getString('user_phone') ??
                  prefs.getString('userPhone') ??
                  '');
      final resolvedEmail =
          (email != null && email.trim().isNotEmpty)
              ? email.trim()
              : (prefs.getString('user_email') ??
                  prefs.getString('userEmail') ??
                  '');

      final params = <String>[];
      if (resolvedPhone.isNotEmpty) {
        params.add('phone=${Uri.encodeComponent(resolvedPhone)}');
      }
      if (resolvedEmail.isNotEmpty) {
        params.add('email=${Uri.encodeComponent(resolvedEmail)}');
      }
      final path =
          params.isEmpty ? '/notifications' : '/notifications?${params.join('&')}';

      final response = await ApiService.get(path);
      if (response.statusCode == 200) {
        final dynamic decoded = jsonDecode(response.body);
        List<dynamic> rawList = [];
        if (decoded is List) {
          rawList = decoded;
        } else if (decoded is Map<String, dynamic>) {
          if (decoded['notifications'] is List) {
            rawList = decoded['notifications'] as List;
          } else if (decoded['data'] is List) {
            rawList = decoded['data'] as List;
          }
        }

        return rawList
            .whereType<Map>()
            .map(
              (m) => AppNotification.fromJson(Map<String, dynamic>.from(m)),
            )
            .where((n) => n.title.isNotEmpty)
            .toList();
      }
    } catch (e) {
      if (kDebugMode) {
        print('[NotificationService] Error fetching notifications: $e');
      }
    }
    return [];
  }
}
