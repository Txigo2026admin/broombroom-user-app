import 'dart:convert';
import 'package:http/http.dart' as http;
import '../cities.dart';
import 'api_service.dart';

class LocationService {
  static const String nominatimUrl =
      'https://nominatim.openstreetmap.org/search';

  static final Map<String, List<Map<String, dynamic>>> _searchCache = {};

  static List<Map<String, dynamic>>? getCachedSuggestions(String query) {
    final key = query.trim().toLowerCase();
    if (key.isEmpty) return null;
    return _searchCache[key];
  }

  /// Instant 0ms local city prefix/contains matching from `allCities`
  static List<Map<String, dynamic>> getLocalSuggestions(
    String query, {
    int limit = 6,
  }) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return [];

    final List<Map<String, dynamic>> startsWith = [];
    final List<Map<String, dynamic>> contains = [];

    for (final city in allCities) {
      final lowerName = city.name.toLowerCase();
      final lowerState = city.state.toLowerCase();
      if (lowerName.startsWith(q)) {
        startsWith.add({
          'name': city.name,
          'state': city.state,
          'display_name': '${city.name}, ${city.state}, India',
          'displayName': '${city.name}, ${city.state}, India',
          'source': 'local',
        });
      } else if (lowerName.contains(q) || lowerState.contains(q)) {
        contains.add({
          'name': city.name,
          'state': city.state,
          'display_name': '${city.name}, ${city.state}, India',
          'displayName': '${city.name}, ${city.state}, India',
          'source': 'local',
        });
      }
      if (startsWith.length >= limit) break;
    }

    return [...startsWith, ...contains].take(limit).toList();
  }

  static void _putCache(String key, List<Map<String, dynamic>> results) {
    if (_searchCache.length >= 60) {
      _searchCache.remove(_searchCache.keys.first);
    }
    _searchCache[key] = results;
  }

  static Future<List<Map<String, dynamic>>> searchCities(String query) async {
    final clean = query.trim();
    if (clean.isEmpty) return [];

    final cacheKey = clean.toLowerCase();
    final cached = _searchCache[cacheKey];
    if (cached != null) return cached;

    // 1. Try backend search endpoint with fast 4s timeout for snappy autocomplete
    try {
      final response = await ApiService.get(
        '/cities/search?q=${Uri.encodeComponent(clean)}',
      ).timeout(const Duration(seconds: 4));
      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        if (data.isNotEmpty) {
          final parsed =
              data.map((item) {
                final m = Map<String, dynamic>.from(item as Map);
                m['display_name'] = m['displayName'] ?? m['name'] ?? '';
                return m;
              }).toList();
          _putCache(cacheKey, parsed);
          return parsed;
        }
      }
    } catch (e) {
      print('Backend searchCities notice: $e');
    }

    // 2. Direct Nominatim fallback with 4s timeout
    try {
      final isPin = RegExp(r'^[1-9][0-9]{5}$').hasMatch(clean);
      final url =
          isPin
              ? '$nominatimUrl?postalcode=${Uri.encodeComponent(clean)}&country=in&format=json&addressdetails=1&limit=6'
              : '$nominatimUrl?q=${Uri.encodeComponent(clean)}&format=json&addressdetails=1&limit=6&countrycodes=in';

      final response = await http
          .get(
            Uri.parse(url),
            headers: {'User-Agent': 'BroomBoomUserApp/1.0'},
          )
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        final parsed = data.cast<Map<String, dynamic>>();
        if (parsed.isNotEmpty) {
          _putCache(cacheKey, parsed);
        }
        return parsed;
      }
    } catch (e) {
      print('Error searching cities directly: $e');
    }
    return getLocalSuggestions(clean);
  }

  static Future<void> saveCityToBackend(Map<String, dynamic> cityData) async {
    try {
      final body = {
        'name':
            cityData['name'] ??
            (cityData['display_name'] ?? '').toString().split(',')[0],
        'displayName':
            cityData['display_name'] ?? cityData['displayName'] ?? '',
        'lat': cityData['lat']?.toString(),
        'lon': (cityData['lon'] ?? cityData['lng'])?.toString(),
        'state': cityData['address']?['state'] ?? cityData['state'] ?? '',
        'country':
            cityData['address']?['country'] ?? cityData['country'] ?? 'India',
        'placeId':
            cityData['place_id']?.toString() ?? cityData['placeId']?.toString(),
      };

      await ApiService.post('/cities', body);
    } catch (e) {
      print('Error saving city to backend: $e');
    }
  }
}
