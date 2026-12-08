import 'package:flutter_test/flutter_test.dart';
import 'package:rize/helpers/workout_streak.dart';
import 'package:rize/types/workout.dart';

DateTime day(int number) => DateTime(2026, 3, number);
List<DateTime> days(int first, int last) => [
  for (int n = first; n <= last; n++) day(n),
];

void main() {
  test(
    'awards once per five active dates and never stockpiles a third ring',
    () {
      final history = [
        ...days(1, 15).reversed,
        day(5),
        DateTime(2026, 3, 5, 23),
      ];
      for (final (n, rings, earned) in [
        (4, 0, false),
        (5, 1, true),
        (6, 1, false),
        (10, 2, true),
        (15, 2, false),
      ]) {
        final result = WorkoutStreak.fromDays(history, day(n));
        expect(result.current, n);
        expect(result.rings, rings);
        expect(result.earnedToday, earned);
      }
    },
  );

  test(
    'spends only on finished days and breaks on the first uncovered gap',
    () {
      final history = days(1, 15);
      for (final (n, rings, current) in [
        (16, 2, 15),
        (17, 1, 15),
        (18, 0, 15),
        (19, 0, 0),
      ]) {
        final result = WorkoutStreak.fromDays(history, day(n));
        expect(result.rings, rings);
        expect(result.current, current);
        expect(result.best, 15);
      }
      expect(WorkoutStreak.fromDays([...history, day(19)], day(19)).current, 1);
    },
  );

  test(
    'a rescue restarts earning while preserving active days in the streak',
    () {
      final history = [...days(20, 26), ...days(28, 32)];
      final fourth = WorkoutStreak.fromDays(history, day(31));
      expect(fourth.current, 11);
      expect(fourth.rings, 0);
      final fifth = WorkoutStreak.fromDays(history, day(32));
      expect(fifth.rings, 1);
      expect(fifth.earnedToday, isTrue);
      expect(fifth.current, 12);
      expect(fifth.best, 12);
    },
  );

  test(
    'an unprotected gap resets progress and zero repetitions earn no credit',
    () {
      ScheduledWorkout workout(int n, int? actual) =>
          ScheduledWorkout.fromJson({
            'id': 'w',
            'name': 'workout',
            'description': '',
            'schedule': [
              {'plannedUnits': 1, 'completedUnits': 1, 'actualValue': actual},
            ],
          })..scheduledDay = day(n);
      final result = WorkoutStreak.fromHistory([
        for (int n = 1; n <= 4; n++) workout(n, null),
        workout(5, 0),
        workout(6, 1),
      ], day(6));
      expect(result.current, 1);
      expect(result.best, 4);
      expect(result.rings, 0);
    },
  );
}
