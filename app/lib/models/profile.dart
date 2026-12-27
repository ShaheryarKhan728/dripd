class Profile {
  Profile({
    required this.id,
    this.displayName,
    this.birthYear,
    this.country = 'PK',
    this.city,
    this.homeLat,
    this.homeLon,
    this.timezone = 'Asia/Karachi',
    this.units = 'metric',
    this.largeText = false,
    this.plan = 'free',
    this.onboardedAt,
  });

  final String id;
  String? displayName;
  int? birthYear;
  String country;
  String? city;
  double? homeLat;
  double? homeLon;
  String timezone;
  String units;
  bool largeText;
  final String plan;
  DateTime? onboardedAt;

  bool get onboarded => onboardedAt != null;
  bool get fahrenheit => units == 'imperial';

  factory Profile.fromRow(Map<String, dynamic> r) => Profile(
        id: r['id'] as String,
        displayName: r['display_name'] as String?,
        birthYear: r['birth_year'] as int?,
        country: (r['country'] as String?) ?? 'PK',
        city: r['city'] as String?,
        homeLat: (r['home_lat'] as num?)?.toDouble(),
        homeLon: (r['home_lon'] as num?)?.toDouble(),
        timezone: (r['timezone'] as String?) ?? 'Asia/Karachi',
        units: (r['units'] as String?) ?? 'metric',
        largeText: (r['large_text'] as bool?) ?? false,
        plan: (r['plan'] as String?) ?? 'free',
        onboardedAt: r['onboarded_at'] == null ? null : DateTime.parse(r['onboarded_at'] as String),
      );

  /// Only the columns users may update (the database refuses the rest).
  Map<String, dynamic> toRow() => {
        'display_name': displayName,
        'birth_year': birthYear,
        'country': country,
        'city': city,
        'home_lat': homeLat,
        'home_lon': homeLon,
        'timezone': timezone,
        'units': units,
        'large_text': largeText,
        'onboarded_at': onboardedAt?.toUtc().toIso8601String(),
      };
}

class Country {
  const Country(this.code, this.name, this.timezone, this.units, this.defaultLat, this.defaultLon, this.city);
  final String code;
  final String name;
  final String timezone;
  final String units;
  // Used for weather until the user shares a location.
  final double defaultLat;
  final double defaultLon;
  final String city;
}

const countries = [
  Country('PK', 'Pakistan', 'Asia/Karachi', 'metric', 31.52, 74.36, 'Lahore'),
  Country('GB', 'United Kingdom', 'Europe/London', 'metric', 51.51, -0.13, 'London'),
  Country('US', 'United States', 'America/New_York', 'imperial', 40.71, -74.01, 'New York'),
  Country('CA', 'Canada', 'America/Toronto', 'metric', 43.65, -79.38, 'Toronto'),
  Country('AU', 'Australia', 'Australia/Sydney', 'metric', -33.87, 151.21, 'Sydney'),
];

Country countryFor(String code) => countries.firstWhere((c) => c.code == code, orElse: () => countries.first);
