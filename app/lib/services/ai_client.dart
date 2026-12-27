import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/weather.dart';

class TagGuess {
  const TagGuess(this.value, this.score);
  final String value;
  final double score;
}

class AnalyzedGarment {
  AnalyzedGarment({required this.cutoutPng, required this.guesses, this.embedding, this.modelVersions = const {}});
  final Uint8List cutoutPng;
  final Map<String, List<TagGuess>> guesses;
  final List<double>? embedding;
  final Map<String, String> modelVersions;

  String? top(String field) {
    final g = guesses[field];
    return g == null || g.isEmpty ? null : g.first.value;
  }
}

class Suggestion {
  Suggestion({required this.itemIds, required this.score, required this.reasons, required this.notes});
  final List<String> itemIds;
  final double score;
  final List<String> reasons;
  final List<String> notes;
}

class SuggestResult {
  SuggestResult(this.outfits, this.emptyReason);
  final List<Suggestion> outfits;
  final String? emptyReason;
}

class AiException implements Exception {
  AiException(this.status, this.message);
  final int status;
  final String message;
  @override
  String toString() => 'AI service error $status: $message';
}

/// Talks to the Dripd AI service. Every call carries the user's Supabase token.
class AiClient {
  AiClient({required this.baseUrl, required this.token, http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  final String baseUrl;
  final String? Function() token;
  final http.Client _http;

  Map<String, String> get _headers => {
        'Authorization': 'Bearer ${token() ?? ''}',
        'Content-Type': 'application/json',
      };

  Uri _u(String path, [Map<String, String>? q]) => Uri.parse('$baseUrl$path').replace(queryParameters: q);

  Never _fail(http.Response r) {
    String msg = r.body;
    try {
      msg = (jsonDecode(r.body) as Map)['detail'].toString();
    } catch (_) {}
    throw AiException(r.statusCode, msg);
  }

  Future<List<AnalyzedGarment>> analyze(Uint8List photo, String filename, {bool multi = false}) async {
    final req = http.MultipartRequest('POST', _u('/v1/items/analyze'))
      ..headers['Authorization'] = 'Bearer ${token() ?? ''}'
      ..fields['multi'] = multi.toString()
      ..files.add(http.MultipartFile.fromBytes('photo', photo, filename: filename));
    final r = await http.Response.fromStream(await _http.send(req));
    if (r.statusCode != 200) _fail(r);
    final body = jsonDecode(r.body) as Map<String, dynamic>;
    final versions = Map<String, String>.from(body['model_versions'] as Map);
    return [
      for (final g in body['garments'] as List)
        AnalyzedGarment(
          cutoutPng: base64Decode((g as Map)['cutout_png_b64'] as String),
          guesses: {
            for (final e in (g['guesses'] as Map).entries)
              e.key as String: [
                for (final t in e.value as List)
                  TagGuess((t as Map)['value'] as String, (t['score'] as num).toDouble())
              ]
          },
          embedding: (g['embedding'] as List?)?.map((e) => (e as num).toDouble()).toList(),
          modelVersions: versions,
        )
    ];
  }

  Future<SuggestResult> suggest(Map<String, dynamic> request) async {
    final r = await _http.post(_u('/v1/outfits/suggest'), headers: _headers, body: jsonEncode(request));
    if (r.statusCode != 200) _fail(r);
    final body = jsonDecode(r.body) as Map<String, dynamic>;
    return SuggestResult([
      for (final o in body['outfits'] as List)
        Suggestion(
          itemIds: List<String>.from((o as Map)['item_ids'] as List),
          score: (o['score'] as num).toDouble(),
          reasons: List<String>.from(o['reasons'] as List),
          notes: List<String>.from(o['notes'] as List),
        )
    ], body['empty_reason'] as String?);
  }

  Future<List<String>> validate(List<Map<String, dynamic>> items, Map<String, dynamic> modesty) async {
    final r = await _http.post(_u('/v1/outfits/validate'),
        headers: _headers, body: jsonEncode({'items': items, 'modesty': modesty}));
    if (r.statusCode != 200) _fail(r);
    return List<String>.from((jsonDecode(r.body) as Map)['problems'] as List);
  }

  /// Null when the weather service is down: the app carries on without it.
  Future<DayWeather?> weather(double lat, double lon, String date, String tz) async {
    try {
      final r = await _http.get(_u('/v1/weather', {'lat': '$lat', 'lon': '$lon', 'on': date, 'tz': tz}),
          headers: _headers);
      if (r.statusCode != 200) return null;
      return DayWeather.fromJson(jsonDecode(r.body) as Map<String, dynamic>);
    } on http.ClientException {
      return null;
    }
  }
}
