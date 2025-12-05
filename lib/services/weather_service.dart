import 'dart:convert';
import 'package:http/http.dart' as http;

class WeatherService {
  // -------------------------------------------------------
  // 1️⃣ GEOCODING — Convert city name → latitude & longitude
  // -------------------------------------------------------
  Future<Map<String, dynamic>?> geocodeCity(String city) async {
    final uri = Uri.parse(
      'https://geocoding-api.open-meteo.com/v1/search'
      '?name=${Uri.encodeComponent(city)}'
      '&count=1',
    );

    final res = await http.get(uri);
    if (res.statusCode != 200) return null;

    final data = json.decode(res.body);

    // No results?
    if (data['results'] == null || (data['results'] as List).isEmpty) {
      return null;
    }

    final r = data['results'][0];

    return {
      'lat': (r['latitude'] as num).toDouble(),
      'lon': (r['longitude'] as num).toDouble(),
      'name': r['name'],
      'country': r['country'] ?? '',
    };
  }

  // -------------------------------------------------------
  // 2️⃣ DAILY FORECAST + CURRENT WEATHER (7 days)
  // -------------------------------------------------------
  Future<Map<String, dynamic>?> fetchWeather(double lat, double lon) async {
    final uri = Uri.parse(
      'https://api.open-meteo.com/v1/forecast'
      '?latitude=$lat'
      '&longitude=$lon'
      '&current_weather=true'
      '&daily=temperature_2m_max,temperature_2m_min,weathercode,sunrise,sunset'
      '&timezone=auto',
    );

    final res = await http.get(uri);
    if (res.statusCode != 200) return null;

    return json.decode(res.body) as Map<String, dynamic>;
  }

  // -------------------------------------------------------
  // 3️⃣ HOURLY + DAILY (optional, use only if needed)
  // -------------------------------------------------------
  Future<Map<String, dynamic>?> fetchWeatherWithHourly(
      double lat, double lon) async {
    final uri = Uri.parse(
      'https://api.open-meteo.com/v1/forecast'
      '?latitude=$lat'
      '&longitude=$lon'
      '&current_weather=true'
      '&daily=temperature_2m_max,temperature_2m_min,weathercode,sunrise,sunset'
      '&hourly=temperature_2m,weathercode'
      '&timezone=auto',
    );

    final res = await http.get(uri);
    if (res.statusCode != 200) return null;

    return json.decode(res.body) as Map<String, dynamic>;
  }
}
