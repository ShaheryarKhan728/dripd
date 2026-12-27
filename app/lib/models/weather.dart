class DayWeather {
  const DayWeather({required this.tempC, this.feelsLikeC, this.precipitationMm = 0, this.windMs = 0});

  final double tempC;
  final double? feelsLikeC;
  final double precipitationMm;
  final double windMs;

  factory DayWeather.fromJson(Map<String, dynamic> j) => DayWeather(
        tempC: (j['temp_c'] as num).toDouble(),
        feelsLikeC: (j['feels_like_c'] as num?)?.toDouble(),
        precipitationMm: ((j['precipitation_mm'] as num?) ?? 0).toDouble(),
        windMs: ((j['wind_ms'] as num?) ?? 0).toDouble(),
      );

  Map<String, dynamic> toJson() => {
        'temp_c': tempC,
        'feels_like_c': feelsLikeC,
        'precipitation_mm': precipitationMm,
        'wind_ms': windMs,
      };

  bool get rainy => precipitationMm >= 0.5;

  /// "34°C, feels 38°C, rain likely" or the °F version for US users.
  String describe({required bool fahrenheit}) {
    String t(double c) => fahrenheit ? '${(c * 9 / 5 + 32).round()}°F' : '${c.round()}°C';
    final parts = [t(tempC)];
    if (feelsLikeC != null && (feelsLikeC! - tempC).abs() >= 2) parts.add('feels ${t(feelsLikeC!)}');
    if (rainy) parts.add('rain likely');
    if (windMs >= 10) parts.add('windy');
    return parts.join(', ');
  }
}
