import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';

class ReviewService {
  /// Submits a customer experience review to POST /api/reviews
  static Future<Map<String, dynamic>> submitReview({
    required int rating,
    List<String> tags = const [],
    String comment = '',
    String? bookingId,
    String source = 'BroomBoom App',
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final customerName =
          prefs.getString('user_name') ?? prefs.getString('userName') ?? '';
      final customerMobile =
          prefs.getString('phone_number') ??
          prefs.getString('user_phone') ??
          prefs.getString('userPhone') ??
          '';
      final customerEmail =
          prefs.getString('user_email') ?? prefs.getString('userEmail') ?? '';

      final payload = <String, dynamic>{
        'rating': rating.clamp(1, 5),
        'tags': tags,
        'comment': comment.trim(),
        'source': source,
        if (customerName.trim().isNotEmpty)
          'customerName': customerName.trim(),
        if (customerMobile.trim().isNotEmpty)
          'customerMobile': customerMobile.trim(),
        if (customerEmail.trim().isNotEmpty)
          'customerEmail': customerEmail.trim(),
        if (bookingId != null && bookingId.trim().isNotEmpty)
          'bookingId': bookingId.trim(),
      };

      final response = await ApiService.post('/reviews', payload);
      final dynamic decoded = jsonDecode(response.body);
      final bool ok =
          (response.statusCode == 200 || response.statusCode == 201) &&
          (decoded is Map && decoded['success'] == true);

      return {
        'success': ok,
        'message':
            (decoded is Map ? decoded['message']?.toString() : null) ??
            (ok ? 'Thank you for your review!' : 'Failed to submit review'),
        if (decoded is Map && decoded['review'] != null)
          'review': decoded['review'],
      };
    } catch (e) {
      if (kDebugMode) {
        print('[ReviewService] Error submitting review: $e');
      }
      return {
        'success': false,
        'message': 'Unable to submit review right now.',
      };
    }
  }

  /// Fetches published reviews & average rating from GET /api/reviews
  static Future<Map<String, dynamic>> getReviews() async {
    try {
      final response = await ApiService.get('/reviews');
      if (response.statusCode == 200) {
        final dynamic decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
      }
    } catch (e) {
      if (kDebugMode) {
        print('[ReviewService] Error fetching reviews: $e');
      }
    }
    return {'success': false, 'reviews': <dynamic>[], 'totalReviews': 0};
  }
}
