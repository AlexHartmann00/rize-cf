import 'dart:math';

import 'package:rize/types/workout.dart';

/// Replayed from the user's saved activity so missed days are settled even
/// when the app was closed. UTC date fields keep calendar gaps independent of DST.
class WorkoutStreak {
  const WorkoutStreak._(this.current, this.best, this.rings, this.earnedToday);

  static const maxRings = 2;

  final int current;
  final int best;
  final int rings;
  final bool earnedToday;

  factory WorkoutStreak.fromHistory(
    Iterable<ScheduledWorkout> history,
    DateTime today,
  ) => WorkoutStreak.fromDays(
    history
        .where((w) => w.hasActivity && w.scheduledDay != null)
        .map((w) => w.scheduledDay!),
    today,
  );

  factory WorkoutStreak.fromDays(
    Iterable<DateTime> activeDays,
    DateTime today,
  ) {
    DateTime day(DateTime d) => DateTime.utc(d.year, d.month, d.day);
    final end = day(today);
    final dates =
        activeDays.map(day).where((d) => !d.isAfter(end)).toSet().toList()
          ..sort();
    int current = 0;
    int best = 0;
    int rings = 0;
    int daysTowardRing = 0;
    bool earnedToday = false;

    void coverGap(int missedDays) {
      if (missedDays <= 0) return;
      if (missedDays > rings) current = 0;
      rings -= min(missedDays, rings);
      daysTowardRing = 0;
    }

    DateTime? previous;
    for (final date in dates) {
      if (previous != null) coverGap(date.difference(previous).inDays - 1);
      previous = date;
      current++;
      best = max(best, current);
      daysTowardRing++;
      if (daysTowardRing == 5) {
        daysTowardRing = 0;
        if (rings < maxRings) {
          rings++;
          earnedToday = date == end;
        }
      }
    }
    // Today can still become active until midnight.
    if (previous != null) coverGap(end.difference(previous).inDays - 1);
    return WorkoutStreak._(current, best, rings, earnedToday);
  }
}
