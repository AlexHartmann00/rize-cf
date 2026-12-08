import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:rize/types/workout.dart';
import 'date_helpers.dart';
import 'progress_statistics.dart';
import 'value_parsing_helpers.dart';

List<WorkoutDayEntry> parseWorkoutHistory(
  Iterable<QueryDocumentSnapshot<Map<String, Object?>>> documents,
) {
  final List<WorkoutDayEntry> entries = <WorkoutDayEntry>[];

  for (final QueryDocumentSnapshot<Map<String, Object?>> document
      in documents) {
    final Map<String, Object?> data = document.data();
    final Object? scheduledAt = data['scheduledAt'];
    // Use the recorded training day even when viewing history in another timezone.
    DateTime? date = data['dayKey'] is String
        ? tryParseDateKey(data['dayKey']! as String)
        : null;
    date ??= scheduledAt is Timestamp
        ? scheduledAt.toDate()
        : scheduledAt is String
        ? DateTime.tryParse(scheduledAt)
        : null;
    date ??= tryParseDateKey(document.id);
    if (date == null) continue;
    date = normalizeDate(date.toLocal());

    try {
      entries.add(
        WorkoutDayEntry(
          date: date,
          workout: ScheduledWorkout.fromJson(toDynamicMap(data))
            ..historyId = document.id
            ..scheduledDay = date,
        ),
      );
    } on Object {
      // Ignore malformed legacy records rather than breaking the entire page.
    }
  }

  entries.sort(
    (WorkoutDayEntry a, WorkoutDayEntry b) => a.date.compareTo(b.date),
  );
  return entries;
}

const anamnesisScoreEventType = 'anamnesis';

({Map<DateTime, double> scoresByDay, Set<DateTime> segmentStarts})
parseScoreHistory(Iterable<Map<String, Object?>> events) {
  final records = <_ScoreRecord>[];

  for (final data in events) {
    final DateTime? timestamp = data['ts'] is Timestamp
        ? (data['ts'] as Timestamp).toDate()
        : null;

    DateTime? day;
    final Object? workoutId = data['workoutId'];
    if (workoutId is String) day = tryParseDateKey(workoutId);
    day ??= timestamp == null ? null : normalizeDate(timestamp.toLocal());

    final double? score = asDouble(data['newScore']);
    if (day == null || score == null || !score.isFinite) continue;

    records.add(
      _ScoreRecord(
        day: day,
        value: score,
        timestamp: timestamp,
        previousScore: asDouble(data['previousScore']),
        isAnamnesis: data['type'] == anamnesisScoreEventType,
      ),
    );
  }

  records.sort(
    (a, b) => (a.timestamp ?? a.day).compareTo(b.timestamp ?? b.day),
  );
  final scoresByDay = <DateTime, double>{};
  final segmentStarts = <DateTime>{};
  double? latestTimestampedScore;
  for (final record in records) {
    final previous = record.previousScore;
    // Older clients saved the assessment without a score history entry.
    // The next event can still reveal that its starting score changed.
    if (record.isAnamnesis ||
        (record.timestamp != null &&
            previous != null &&
            latestTimestampedScore != null &&
            (previous - latestTimestampedScore).abs() > 1e-8)) {
      segmentStarts.add(record.day);
    }
    scoresByDay[record.day] = record.value;
    if (record.timestamp != null) latestTimestampedScore = record.value;
  }

  return (scoresByDay: scoresByDay, segmentStarts: segmentStarts);
}

class _ScoreRecord {
  const _ScoreRecord({
    required this.day,
    required this.value,
    required this.timestamp,
    required this.previousScore,
    required this.isAnamnesis,
  });

  final DateTime day;
  final double value;
  final DateTime? timestamp;
  final double? previousScore;
  final bool isAnamnesis;
}
