import '../models/item.dart';

class ClosetFilter {
  const ClosetFilter({this.role, this.colour, this.season, this.status});
  final String? role;
  final String? colour;
  final String? season;
  final String? status; // null = all, 'clean', 'laundry'

  bool matches(Item i) =>
      (role == null || i.role == role) &&
      (colour == null || i.colours.contains(colour)) &&
      (season == null || i.seasons.isEmpty || i.seasons.contains(season)) &&
      (status == null || i.status == status);

  List<Item> apply(List<Item> items) => items.where(matches).toList();

  ClosetFilter copyWith({String? role, String? colour, String? season, String? status, bool clearRole = false,
          bool clearColour = false, bool clearSeason = false, bool clearStatus = false}) =>
      ClosetFilter(
        role: clearRole ? null : role ?? this.role,
        colour: clearColour ? null : colour ?? this.colour,
        season: clearSeason ? null : season ?? this.season,
        status: clearStatus ? null : status ?? this.status,
      );
}
