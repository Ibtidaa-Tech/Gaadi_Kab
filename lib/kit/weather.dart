// Weather for the user's area.
//  * Runs only after the user turns it on; location is approximate.
//  * Forecast: MET Norway (CC BY 4.0). Place name: BigDataCloud.
//  * The last result is kept so it still shows in airplane mode.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../l10n/strings.dart';
import 'brand.dart';
import 'store.dart';

// If the app grows large, point this at your own caching proxy
// (MET Norway asks high-traffic apps to do so).
const String kWeatherHost = 'https://api.met.no';

class WeatherNow {
  final double tempC, wind, humidity, lat, lon;
  final String symbol, place;
  final DateTime at;
  const WeatherNow(
    this.tempC,
    this.wind,
    this.humidity,
    this.lat,
    this.lon,
    this.symbol,
    this.place,
    this.at,
  );

  Map<String, Object> toJson() => <String, Object>{
    't': tempC, 'w': wind, 'h': humidity, 'la': lat, 'lo': lon,
    's': symbol, 'p': place, 'at': at.millisecondsSinceEpoch, //
  };
  static WeatherNow? from(dynamic j) {
    if (j is! Map) return null;
    try {
      double n(String k) => (j[k] as num).toDouble();
      return WeatherNow(
        n('t'),
        n('w'),
        n('h'),
        n('la'),
        n('lo'),
        j['s'] as String,
        j['p'] as String,
        DateTime.fromMillisecondsSinceEpoch(j['at'] as int),
      );
    } catch (_) {
      return null;
    }
  }

  String get temp => settings.fahrenheit
      ? '${(tempC * 9 / 5 + 32).round()}°F'
      : '${tempC.round()}°C';

  bool get stale => DateTime.now().difference(at).inMinutes > 90;

  String get label {
    final String s = symbol;
    if (s.contains('thunder'))
      return tr('Thunderstorm', 'आँधी-तूफ़ान', 'آندھی طوفان');
    if (s.contains('snow')) return tr('Snow', 'बर्फ़', 'برف');
    if (s.contains('sleet')) return tr('Sleet', 'ओले-बारिश', 'اولے بارش');
    if (s.contains('heavyrain'))
      return tr('Heavy rain', 'तेज़ बारिश', 'تیز بارش');
    if (s.contains('rain')) return tr('Rain', 'बारिश', 'بارش');
    if (s.contains('fog')) return tr('Fog', 'कोहरा', 'دھند');
    if (s.startsWith('cloudy')) return tr('Cloudy', 'बादल', 'بادل');
    if (s.startsWith('partlycloudy'))
      return tr('Partly cloudy', 'कुछ बादल', 'کچھ بادل');
    if (s.startsWith('fair'))
      return tr('Mostly clear', 'लगभग साफ़', 'تقریباً صاف');
    if (s.startsWith('clearsky')) return tr('Clear', 'साफ़', 'صاف');
    return tr('Weather', 'मौसम', 'موسم');
  }

  IconData get icon {
    final String s = symbol;
    final bool night = s.endsWith('_night');
    if (s.contains('thunder')) return Icons.thunderstorm_outlined;
    if (s.contains('snow') || s.contains('sleet')) return Icons.ac_unit;
    if (s.contains('rain')) return Icons.water_drop_outlined;
    if (s.contains('fog')) return Icons.foggy;
    if (s.startsWith('cloudy')) return Icons.cloud_outlined;
    if (s.startsWith('partlycloudy')) {
      return night ? Icons.nights_stay_outlined : Icons.wb_cloudy_outlined;
    }
    return night ? Icons.nightlight_outlined : Icons.wb_sunny_outlined;
  }
}

/// Reads the "now" entry of a MET Norway locationforecast reply.
({double t, double w, double h, String symbol})? parseForecast(String body) {
  try {
    final dynamic e =
        (((jsonDecode(body) as Map)['properties'] as Map)['timeseries']
            as List<dynamic>)[0];
    final Map<dynamic, dynamic> data = (e as Map)['data'] as Map;
    final Map<dynamic, dynamic> d = (data['instant'] as Map)['details'] as Map;
    final dynamic next =
        data['next_1_hours'] ?? data['next_6_hours'] ?? data['next_12_hours'];
    double n(String k) => ((d[k] ?? 0) as num).toDouble();
    return (
      t: (d['air_temperature'] as num).toDouble(),
      w: n('wind_speed'),
      h: n('relative_humidity'),
      symbol: next is Map
          ? ((next['summary'] as Map)['symbol_code'] as String? ?? '')
          : '',
    );
  } catch (_) {
    return null;
  }
}

class Weather extends ChangeNotifier {
  WeatherNow? now;
  String? problem; // short reason shown to the user
  bool busy = false;
  DateTime? _tried;

  void loadCache() {
    now = WeatherNow.from(Store.json('cache.weather', null));
    notifyListeners();
  }

  /// Ask for permission, then switch the weather on.
  Future<void> enable() async {
    settings.update((Settings s) => s.weatherOn = true);
    await refresh(force: true, ask: true);
  }

  Future<void> refresh({bool force = false, bool ask = false}) async {
    if (!settings.weatherOn || settings.lowData || busy) return;
    final DateTime t = DateTime.now();
    if (_tried != null && t.difference(_tried!).inSeconds < 20) return;
    if (!force && now != null && t.difference(now!.at).inMinutes < 30) return;
    _tried = t;
    busy = true;
    problem = null;
    notifyListeners();
    try {
      final Position? p = await _position(ask);
      if (p != null) await _load(p.latitude, p.longitude);
    } catch (_) {
      problem = tr('No internet', 'इंटरनेट नहीं है', 'انٹرنیٹ نہیں ہے');
    }
    busy = false;
    notifyListeners();
  }

  Future<Position?> _position(bool ask) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      problem = tr('Location is off', 'लोकेशन बंद है', 'لوکیشن بند ہے');
      return null;
    }
    LocationPermission perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied && ask) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      problem = tr(
        'Allow location',
        'लोकेशन की अनुमति दें',
        'لوکیشن کی اجازت دیں',
      );
      return null;
    }
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 15),
        ),
      );
    } catch (_) {
      final Position? last = await Geolocator.getLastKnownPosition();
      if (last == null)
        problem = tr(
          'Location not found',
          'लोकेशन नहीं मिली',
          'لوکیشن نہیں ملی',
        );
      return last;
    }
  }

  Future<void> _load(double lat, double lon) async {
    // Two decimals (about 1 km) is enough for weather and more private.
    final String la = lat.toStringAsFixed(2), lo = lon.toStringAsFixed(2);
    final http.Response r = await http
        .get(
          Uri.parse(
            '$kWeatherHost/weatherapi/locationforecast/2.0/compact'
            '?lat=$la&lon=$lo',
          ),
          headers: <String, String>{
            'User-Agent':
                '${appInfo.name}/${AppInfo.version} ibtidaatech.com ibtidaatech@gmail.com',
          },
        )
        .timeout(const Duration(seconds: 15));
    final f = r.statusCode == 200 || r.statusCode == 203
        ? parseForecast(r.body)
        : null;
    if (f == null) {
      problem = tr('Weather unavailable', 'मौसम नहीं मिला', 'موسم نہیں ملا');
      return;
    }
    String place = now?.place ?? '';
    try {
      final http.Response g = await http
          .get(
            Uri.parse(
              'https://api.bigdatacloud.net/data/'
              'reverse-geocode-client?latitude=$la&longitude=$lo'
              '&localityLanguage=en',
            ),
          )
          .timeout(const Duration(seconds: 8));
      final dynamic j = jsonDecode(g.body);
      if (j is Map) {
        for (final String k in <String>[
          'city', 'locality', 'principalSubdivision', //
        ]) {
          final dynamic v = j[k];
          if (v is String && v.isNotEmpty) {
            place = v;
            break;
          }
        }
      }
    } catch (_) {}
    now = WeatherNow(f.t, f.w, f.h, lat, lon, f.symbol, place, DateTime.now());
    Store.putJson('cache.weather', now!.toJson());
  }
}

final Weather weather = Weather();
