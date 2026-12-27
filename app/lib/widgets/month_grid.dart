import 'package:material_ui/material_ui.dart';

/// A plain month calendar: weeks start on Monday, days with entries get a dot.
class MonthGrid extends StatelessWidget {
  const MonthGrid({super.key, required this.month, required this.selected, required this.onSelect,
      required this.onMonth, required this.hasEntries});
  final DateTime month;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<DateTime> onMonth;
  final bool Function(DateTime) hasEntries;

  static const _names = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August',
    'September', 'October', 'November', 'December'];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final first = DateTime(month.year, month.month);
    final lead = first.weekday - 1;
    final days = DateTime(month.year, month.month + 1, 0).day;
    final cells = ((lead + days) / 7).ceil() * 7;
    final today = DateTime.now();
    bool same(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
    return Column(children: [
      Row(children: [
        IconButton(
          tooltip: 'Previous month',
          icon: const Icon(Icons.chevron_left),
          onPressed: () => onMonth(DateTime(month.year, month.month - 1)),
        ),
        Expanded(
          child: Text('${_names[month.month - 1]} ${month.year}',
              textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
        ),
        IconButton(
          tooltip: 'Next month',
          icon: const Icon(Icons.chevron_right),
          onPressed: () => onMonth(DateTime(month.year, month.month + 1)),
        ),
      ]),
      Row(children: [
        for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
          Expanded(child: Text(d, textAlign: TextAlign.center, style: Theme.of(context).textTheme.labelSmall)),
      ]),
      GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (var i = 0; i < cells; i++)
            if (i < lead || i >= lead + days)
              const SizedBox.shrink()
            else
              Builder(builder: (context) {
                final day = DateTime(month.year, month.month, i - lead + 1);
                final isSel = same(day, selected);
                return InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => onSelect(day),
                  child: Container(
                    margin: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSel ? scheme.primary : null,
                      border: same(day, today) && !isSel ? Border.all(color: scheme.primary) : null,
                    ),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text('${day.day}', style: TextStyle(color: isSel ? scheme.onPrimary : null)),
                      if (hasEntries(day))
                        Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                              shape: BoxShape.circle, color: isSel ? scheme.onPrimary : scheme.primary),
                        ),
                    ]),
                  ),
                );
              }),
        ],
      ),
    ]);
  }
}
