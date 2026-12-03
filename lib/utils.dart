library;

import 'dart:convert';

import 'package:rize/firestore.dart';
import 'package:rize/globals.dart' as globals;
import 'package:rize/types/workout.dart';
import 'package:shared_preferences/shared_preferences.dart';

Duration parseDuration(String input) {
  input = input.trim().toLowerCase();

  if (input.endsWith('ms')) {
    final value = int.parse(input.substring(0, input.length - 2));
    return Duration(milliseconds: value);
  } else if (input.endsWith('s')) {
    final value = int.parse(input.substring(0, input.length - 1));
    return Duration(seconds: value);
  } else if (input.endsWith('m')) {
    final value = int.parse(input.substring(0, input.length - 1));
    return Duration(minutes: value);
  } else if (input.endsWith('h')) {
    final value = int.parse(input.substring(0, input.length - 1));
    return Duration(hours: value);
  } else {
    // fallback: treat as seconds if no unit
    final value = int.parse(input);
    return Duration(seconds: value);
  }
}

bool timeOfDayIsCurrent(TimeOfDay timeOfDay) {
  DateTime now = DateTime.now();
  bool inCorrectTime =
      (timeOfDay == TimeOfDay.any) ||
      ((timeOfDay == TimeOfDay.morning && (now.hour <= 12)) ||
          (timeOfDay == TimeOfDay.afternoon &&
              (now.hour >= 12 && now.hour <= 17)) ||
          (timeOfDay == TimeOfDay.evening && (now.hour >= 17)));
  return inCorrectTime;
}

bool timeOfDayIsPast(TimeOfDay timeOfDay) {
  DateTime now = DateTime.now();
  if ((timeOfDay == TimeOfDay.any) || (timeOfDay == TimeOfDay.evening)) {
    return false;
  }
  bool isPast =
      ((timeOfDay == TimeOfDay.morning && (now.hour >= 12)) ||
      (timeOfDay == TimeOfDay.afternoon && (now.hour >= 17)));
  return isPast;
}

String workoutScheduleToString(List<WorkoutStep> schedule) {
  int anyUnits = 0;
  String timeOfDayNames = '';
  for (WorkoutStep element in schedule) {
    if (element.timeOfDay == TimeOfDay.any) {
      anyUnits += element.plannedUnits;
    } else {
      if (timeOfDayNames.isEmpty) {
        timeOfDayNames = element.timeOfDay.name;
      } else {
        timeOfDayNames += ' / ' + element.timeOfDay.name;
      }
    }
  }

  if (anyUnits == 0) {
    return timeOfDayNames;
  }
  if (timeOfDayNames.isEmpty) {
    return '$anyUnits x';
  } else {
    return '$timeOfDayNames + $anyUnits x';
  }
}

int computeCurrentStreakFromHistory(List<ScheduledWorkout> history) {
  return computeCurrentStreakFromHistoryAt(history, DateTime.now());
}

int computeCurrentStreakFromHistoryAt(
  Iterable<ScheduledWorkout> history,
  DateTime today,
) {
  final Set<DateTime> activeDays = history
      .where(
        (ScheduledWorkout workout) =>
            workout.scheduledDay != null &&
            workout.schedule.any((WorkoutStep step) => step.completedUnits > 0),
      )
      .map(
        (ScheduledWorkout workout) => DateTime(
          workout.scheduledDay!.year,
          workout.scheduledDay!.month,
          workout.scheduledDay!.day,
        ),
      )
      .toSet();

  if (activeDays.isEmpty) return 0;

  DateTime cursor = DateTime(today.year, today.month, today.day);
  if (!activeDays.contains(cursor)) {
    cursor = cursor.subtract(const Duration(days: 1));
    if (!activeDays.contains(cursor)) return 0;
  }

  int streak = 0;
  while (activeDays.contains(cursor)) {
    streak++;
    cursor = cursor.subtract(const Duration(days: 1));
  }
  return streak;
}

class Time {
  const Time(this.hour, this.minute)
    : assert(hour >= 0 && hour < 24),
      assert(minute >= 0 && minute < 60);

  final int hour;
  final int minute;

  static Time? tryParse(Object? input) {
    if (input is! String) return null;
    final parts = input.split(':');
    if (parts.length != 2) return null;

    final hour = int.tryParse(parts[0], radix: 10);
    final minute = int.tryParse(parts[1], radix: 10);
    if (hour == null ||
        hour < 0 ||
        hour >= 24 ||
        minute == null ||
        minute < 0 ||
        minute >= 60) {
      return null;
    }
    return Time(hour, minute);
  }

  TimeOfDay toTimeOfDay() {
    if (hour < 12) {
      return TimeOfDay.morning;
    }
    if (hour < 17) {
      return TimeOfDay.afternoon;
    }
    return TimeOfDay.evening;
  }
}
