import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';

class WalletTransactionItem {
  final String id;
  final String type; // CREDIT, DEBIT, REFUND, CASHBACK, ADJUSTMENT
  final double amount;
  final double balanceAfter;
  final String description;
  final String? bookingId;
  final DateTime createdAt;

  const WalletTransactionItem({
    required this.id,
    required this.type,
    required this.amount,
    this.balanceAfter = 0,
    this.description = '',
    this.bookingId,
    required this.createdAt,
  });

  bool get isCredit =>
      type == 'CREDIT' || type == 'REFUND' || type == 'CASHBACK';

  factory WalletTransactionItem.fromJson(Map<String, dynamic> json) {
    double parseNum(dynamic v) {
      if (v is num) return v.toDouble();
      return double.tryParse(v?.toString() ?? '0') ?? 0.0;
    }

    return WalletTransactionItem(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      type: (json['type'] ?? 'CREDIT').toString().toUpperCase(),
      amount: parseNum(json['amount']),
      balanceAfter: parseNum(json['balanceAfter'] ?? json['balance']),
      description:
          (json['description'] ?? json['reason'] ?? json['note'] ?? '')
              .toString(),
      bookingId: json['bookingId']?.toString(),
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

class WalletData {
  final String id;
  final double balance;
  final double totalCredited;
  final double totalDebited;
  final String status;
  final List<WalletTransactionItem> transactions;

  const WalletData({
    required this.id,
    required this.balance,
    this.totalCredited = 0,
    this.totalDebited = 0,
    this.status = 'ACTIVE',
    this.transactions = const [],
  });

  factory WalletData.empty() =>
      const WalletData(id: '', balance: 0, transactions: []);

  factory WalletData.fromResponse(Map<String, dynamic> json) {
    double parseNum(dynamic v) {
      if (v is num) return v.toDouble();
      return double.tryParse(v?.toString() ?? '0') ?? 0.0;
    }

    final walletMap =
        json['wallet'] is Map
            ? Map<String, dynamic>.from(json['wallet'] as Map)
            : <String, dynamic>{};

    final rawTxns =
        json['transactions'] is List ? json['transactions'] as List : const [];
    final txns =
        rawTxns
            .whereType<Map>()
            .map(
              (m) => WalletTransactionItem.fromJson(
                Map<String, dynamic>.from(m),
              ),
            )
            .toList();

    return WalletData(
      id: (walletMap['id'] ?? walletMap['_id'] ?? '').toString(),
      balance: parseNum(walletMap['balance']),
      totalCredited: parseNum(walletMap['totalCredited']),
      totalDebited: parseNum(walletMap['totalDebited']),
      status: (walletMap['status'] ?? 'ACTIVE').toString(),
      transactions: txns,
    );
  }
}

class WalletService {
  static Future<Map<String, String>> _resolveIdentifiers({
    String? phone,
    String? email,
    String? name,
    String? userId,
  }) async {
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
    final resolvedName =
        (name != null && name.trim().isNotEmpty)
            ? name.trim()
            : (prefs.getString('user_name') ??
                prefs.getString('userName') ??
                '');
    final resolvedUserId =
        (userId != null && userId.trim().isNotEmpty)
            ? userId.trim()
            : (prefs.getString('user_id') ?? prefs.getString('userId') ?? '');

    return {
      'phone': resolvedPhone,
      'email': resolvedEmail,
      'name': resolvedName,
      'userId': resolvedUserId,
    };
  }

  /// Fetches or initializes customer wallet & ledger from GET /api/wallet
  static Future<WalletData> getWallet({
    String? phone,
    String? email,
    String? name,
    String? userId,
  }) async {
    try {
      final ids = await _resolveIdentifiers(
        phone: phone,
        email: email,
        name: name,
        userId: userId,
      );

      final params = <String>[];
      if (ids['phone']!.isNotEmpty) {
        params.add('phone=${Uri.encodeComponent(ids['phone']!)}');
      }
      if (ids['email']!.isNotEmpty) {
        params.add('email=${Uri.encodeComponent(ids['email']!)}');
      }
      if (ids['name']!.isNotEmpty) {
        params.add('name=${Uri.encodeComponent(ids['name']!)}');
      }
      if (ids['userId']!.isNotEmpty) {
        params.add('userId=${Uri.encodeComponent(ids['userId']!)}');
      }

      if (params.isEmpty) {
        return WalletData.empty();
      }

      final response = await ApiService.get('/wallet?${params.join('&')}');
      if (response.statusCode == 200) {
        final dynamic decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> && decoded['success'] == true) {
          return WalletData.fromResponse(decoded);
        }
      }
    } catch (e) {
      if (kDebugMode) {
        print('[WalletService] Error fetching wallet: $e');
      }
    }
    return WalletData.empty();
  }

  /// Creates a wallet transaction via POST /api/wallet/transactions
  static Future<Map<String, dynamic>> createTransaction({
    required String type,
    required double amount,
    String description = '',
    String? bookingId,
    String? phone,
    String? email,
  }) async {
    try {
      final ids = await _resolveIdentifiers(phone: phone, email: email);
      final body = <String, dynamic>{
        'type': type.toUpperCase(),
        'amount': amount,
        if (description.trim().isNotEmpty) 'description': description.trim(),
        if (bookingId != null && bookingId.trim().isNotEmpty)
          'bookingId': bookingId.trim(),
        if (ids['phone']!.isNotEmpty) 'phone': ids['phone'],
        if (ids['email']!.isNotEmpty) 'email': ids['email'],
        if (ids['userId']!.isNotEmpty) 'userId': ids['userId'],
      };

      final response = await ApiService.post('/wallet/transactions', body);
      final dynamic decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } catch (e) {
      if (kDebugMode) {
        print('[WalletService] Error creating transaction: $e');
      }
    }
    return {'success': false, 'message': 'Unable to process wallet transaction'};
  }
}
