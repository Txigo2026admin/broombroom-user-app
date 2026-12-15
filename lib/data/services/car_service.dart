import 'dart:convert';
import '../models/car_category.dart';
import 'api_service.dart';

class CarService {
  static final List<CarCategory> _fallbackCategories = [
    CarCategory(id: 'cat-sedan', name: 'Sedan', displayName: 'Sedan (Dzire, Etios)', seater: 4, baseFare: 50, perKmRate: 15, status: 'Active'),
    CarCategory(id: 'cat-suv', name: 'SUV', displayName: 'SUV', seater: 6, baseFare: 80, perKmRate: 19, status: 'Active'),
    CarCategory(id: 'cat-suvplus', name: 'SUV+', displayName: 'SUV+', seater: 7, baseFare: 100, perKmRate: 23, status: 'Active'),
    CarCategory(id: 'cat-traveller13', name: '13 Seater Traveller', displayName: '13 Seater Traveller', seater: 13, baseFare: 150, perKmRate: 35, status: 'Active'),
    CarCategory(id: 'cat-traveller17', name: '17 Seater Traveller', displayName: '17 Seater Traveller', seater: 17, baseFare: 180, perKmRate: 40, status: 'Active'),
    CarCategory(id: 'cat-traveller24', name: '24 Seater Traveller', displayName: '24 Seater Traveller', seater: 24, baseFare: 220, perKmRate: 45, status: 'Active'),
  ];

  static const Duration _cacheTtl = Duration(minutes: 2);
  static List<CarCategory>? _cachedCategories;
  static DateTime? _categoriesCachedAt;
  static List<Map<String, dynamic>>? _cachedStateRules;
  static DateTime? _stateRulesCachedAt;

  static Future<List<CarCategory>> getCarCategories({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh &&
        _cachedCategories != null &&
        _categoriesCachedAt != null &&
        DateTime.now().difference(_categoriesCachedAt!) < _cacheTtl) {
      return List<CarCategory>.from(_cachedCategories!);
    }
    try {
      final response = await ApiService.get('/car-categories');
      if (response.statusCode == 200) {
        List<dynamic> data = jsonDecode(response.body);
        final list = data.map((item) {
          final cat = CarCategory.fromJson(item);
          if (cat.name.trim().toLowerCase() == 'sedan' ||
              cat.displayName.trim().toLowerCase() == 'sedan') {
            return CarCategory(
              id: cat.id,
              name: cat.name,
              displayName: 'Sedan (Dzire, Etios)',
              seater: cat.seater,
              baseFare: cat.baseFare,
              perKmRate: cat.perKmRate,
              status: cat.status,
            );
          }
          if (cat.seater == 25 ||
              cat.seater == 24 ||
              cat.name.contains('25') ||
              cat.displayName.contains('25') ||
              cat.name.contains('24') ||
              cat.displayName.contains('24')) {
            return CarCategory(
              id: cat.id,
              name: cat.name.replaceAll('25', '24').replaceAll('Urbania', 'Traveller'),
              displayName: cat.displayName.replaceAll('25', '24').replaceAll('Urbania', 'Traveller'),
              seater: 24,
              baseFare: cat.baseFare,
              perKmRate: cat.perKmRate,
              status: cat.status,
            );
          }
          if (cat.seater == 17 || cat.name.contains('17') || cat.displayName.contains('17')) {
            return CarCategory(
              id: cat.id,
              name: cat.name.replaceAll('Urbania', 'Traveller'),
              displayName: cat.displayName.replaceAll('Urbania', 'Traveller'),
              seater: 17,
              baseFare: cat.baseFare,
              perKmRate: cat.perKmRate,
              status: cat.status,
            );
          }
          return cat;
        }).toList();
        if (list.isNotEmpty) {
          _cachedCategories = list;
          _categoriesCachedAt = DateTime.now();
          return List<CarCategory>.from(list);
        }
      }
    } catch (e) {
      print('Error fetching car categories: $e');
    }
    return _fallbackCategories;
  }

  static Future<Map<String, dynamic>> calculatePrice({
    required String rideType,
    required String sourceCity,
    required String destinationCity,
    required String category,
    required double distance,
    double? oneWayDistance,
    double? pickupLat,
    double? pickupLng,
    double? dropLat,
    double? dropLng,
    int? days,
    String? state,
    String? city,
    int? packageHours,
    int? includedKms,
    String? petType,
    bool? carryingPet,
    Map<String, dynamic>? addons,
    String? pickupDate,
    String? pickupTime,
    String? returnDate,
    String? returnTime,
    String? airportName,
  }) async {
    try {
      final body = <String, dynamic>{
        'rideType': rideType,
        'sourceCity': sourceCity,
        'destinationCity': destinationCity,
        'category': category,
        'distance': distance,
        'days': days ?? 1,
        'state': state ?? '',
      };
      if (airportName != null) body['airportName'] = airportName;
      if (city != null && city.isNotEmpty) body['city'] = city;
      if (oneWayDistance != null) body['oneWayDistance'] = oneWayDistance;
      if (pickupLat != null) body['pickupLat'] = pickupLat;
      if (pickupLng != null) body['pickupLng'] = pickupLng;
      if (dropLat != null) body['dropLat'] = dropLat;
      if (dropLng != null) body['dropLng'] = dropLng;
      if (packageHours != null) body['packageHours'] = packageHours;
      if (includedKms != null) body['includedKms'] = includedKms;
      if (petType != null) body['petType'] = petType;
      if (carryingPet != null) body['carryingPet'] = carryingPet;
      if (addons != null) body['addons'] = addons;
      if (pickupDate != null) body['pickupDate'] = pickupDate;
      if (pickupTime != null) body['pickupTime'] = pickupTime;
      if (returnDate != null) body['returnDate'] = returnDate;
      if (returnTime != null) body['returnTime'] = returnTime;

      final response = await ApiService.post('/pricing-rules/calculate', body);

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
      return {};
    } catch (e) {
      print('Error calculating price: $e');
      return {};
    }
  }

  static const List<Map<String, dynamic>> defaultRentalPackages = [
    {'time': '5 hrs', 'dist': '50 kms', 'hours': 5, 'kms': 50},
    {'time': '8 hrs', 'dist': '80 kms', 'hours': 8, 'kms': 80},
    {'time': '10 hrs', 'dist': '100 kms', 'hours': 10, 'kms': 100},
    {'time': '12 hrs', 'dist': '120 kms', 'hours': 12, 'kms': 120},
  ];

  /// Fetches active rental packages configured in Admin via GET /api/pricing-rules/rental
  static Future<List<Map<String, dynamic>>> getRentalPackages() async {
    try {
      final response = await ApiService.get('/pricing-rules/rental');
      if (response.statusCode == 200) {
        final dynamic decoded = jsonDecode(response.body);
        List<dynamic> rawList = [];
        if (decoded is List) {
          rawList = decoded;
        } else if (decoded is Map<String, dynamic>) {
          if (decoded['rules'] is List) {
            rawList = decoded['rules'] as List;
          } else if (decoded['data'] is List) {
            rawList = decoded['data'] as List;
          } else if (decoded['packages'] is List) {
            rawList = decoded['packages'] as List;
          }
        }

        final Map<String, Map<String, dynamic>> unique = {};
        for (final item in rawList) {
          if (item is! Map) continue;
          final status = (item['status'] ?? 'Active').toString().toLowerCase();
          if (status == 'inactive' || status == 'disabled') continue;

          final int hours =
              int.tryParse(item['packageHours']?.toString() ?? '') ?? 0;
          final int kms =
              int.tryParse(item['includedKms']?.toString() ?? '') ?? 0;
          if (hours <= 0 || kms <= 0) continue;

          final key = '${hours}_$kms';
          unique.putIfAbsent(key, () => {
            'time': '$hours hrs',
            'dist': '$kms kms',
            'hours': hours,
            'kms': kms,
          });
        }

        if (unique.isNotEmpty) {
          final result = unique.values.toList();
          result.sort((a, b) {
            final cmp = (a['hours'] as int).compareTo(b['hours'] as int);
            return cmp != 0 ? cmp : (a['kms'] as int).compareTo(b['kms'] as int);
          });
          return result;
        }
      }
    } catch (e) {
      print('Error fetching rental packages: $e');
    }
    return List<Map<String, dynamic>>.from(defaultRentalPackages);
  }

  /// Fetches state pricing rules from GET /api/pricing-rules/state
  static Future<List<Map<String, dynamic>>> getStateRules({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh &&
        _cachedStateRules != null &&
        _stateRulesCachedAt != null &&
        DateTime.now().difference(_stateRulesCachedAt!) < _cacheTtl) {
      return _cachedStateRules!
          .map((m) => Map<String, dynamic>.from(m))
          .toList();
    }
    try {
      final response = await ApiService.get('/pricing-rules/state');
      if (response.statusCode == 200) {
        final dynamic decoded = jsonDecode(response.body);
        List<dynamic> rawList = [];
        if (decoded is List) {
          rawList = decoded;
        } else if (decoded is Map<String, dynamic>) {
          if (decoded['rules'] is List) {
            rawList = decoded['rules'] as List;
          } else if (decoded['data'] is List) {
            rawList = decoded['data'] as List;
          }
        }
        final rules = rawList
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();
        _cachedStateRules = rules;
        _stateRulesCachedAt = DateTime.now();
        return rules.map((m) => Map<String, dynamic>.from(m)).toList();
      }
    } catch (e) {
      print('Error fetching state rules: $e');
    }
    return [];
  }
}
