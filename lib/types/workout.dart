import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:rize/firestore.dart';
import 'package:rize/utils.dart' as utils;
import 'package:rize/types/muscle_group.dart';
import 'package:rize/helpers/muscle_group_labels.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

String youtubeVideoIdFromUrl(String? value) {
  final String rawValue = value?.trim() ?? '';
  if (rawValue.isEmpty) return '';

  final Uri? uri = Uri.tryParse(rawValue);
  if (uri == null) return '';

  final String host = uri.host.toLowerCase();
  String? candidate;
  if (host == 'youtu.be' || host.endsWith('.youtu.be')) {
    candidate = uri.pathSegments.firstOrNull;
  } else if (host == 'youtube.com' || host.endsWith('.youtube.com')) {
    candidate = uri.queryParameters['v'];
    if ((candidate == null || candidate.isEmpty) &&
        uri.pathSegments.length >= 2 &&
        const <String>{
          'embed',
          'shorts',
          'live',
        }.contains(uri.pathSegments.first.toLowerCase())) {
      candidate = uri.pathSegments[1];
    }
  }

  final String videoId = candidate?.trim() ?? '';
  return RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(videoId) ? videoId : '';
}

enum WorkoutType { static, dynamic }

WorkoutType workoutTypeFromString(String type) {
  switch (type.toLowerCase()) {
    case 'time':
    case 'static':
      return WorkoutType.static;
    case 'reps':
    case 'dynamic':
      return WorkoutType.dynamic;
    default:
      throw ArgumentError('Unknown workout type: $type');
  }
}

String workoutTypeToFirestoreString(WorkoutType type) =>
    type == WorkoutType.dynamic ? 'reps' : 'time';

enum ImpactLevel { low, medium, high }

class WorkoutProperty {
  String propertyType;
  String helpText;

  WorkoutProperty({required this.propertyType, required this.helpText});

  factory WorkoutProperty.nullProperty() {
    return WorkoutProperty(propertyType: '', helpText: '');
  }

  factory WorkoutProperty.fromJSON(Map<String, dynamic> json) {
    return WorkoutProperty(
      propertyType: json['propertyType'] as String? ?? '',
      helpText: json['helpText'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {'propertyType': propertyType, 'helpText': helpText};
  }
}

class Workout {
  String id;
  String name;
  String description;
  String coachingCues;
  List<String> usedMuscleGroups;
  List<String> tags;
  int? baseReps;
  int? baseSeconds;
  WorkoutType workoutType;
  double impactScore;
  String? videoExplanationUrl;
  List<WorkoutProperty>? properties;

  String get filterString {
    String tagString = tags.join(' ');
    String muscleGroupString = usedMuscleGroups.join(' ');
    String germanMuscleGroupString = usedMuscleGroups
        .map(muscleGroupLabel)
        .join(' ');
    String germanTagString = tags.map(muscleGroupLabel).join(' ');
    return '$name $description $tagString $muscleGroupString '
            '$germanMuscleGroupString $germanTagString'
        .toLowerCase();
  }

  bool get isUnilateral {
    for (WorkoutProperty prop in properties ?? []) {
      if (prop.propertyType == 'unilateral') {
        return true;
      }
    }
    return false;
  }

  String? get unilateralHelpText {
    for (WorkoutProperty prop in properties ?? []) {
      if (prop.propertyType == 'unilateral') {
        return prop.helpText;
      }
    }
    return null;
  }

  List<String> get countingHints => (properties ?? <WorkoutProperty>[])
      .where((property) => property.propertyType != 'unilateral')
      .map((property) => property.helpText.trim())
      .where((text) => text.isNotEmpty)
      .toSet()
      .toList(growable: false);

  String get youtubeVideoId => youtubeVideoIdFromUrl(videoExplanationUrl);

  /// Target for one side, reduced after intensity scaling for unilateral work.
  int targetForIntensity(int intensityFactor) {
    final int base = workoutType == WorkoutType.dynamic
        ? (baseReps ?? 0)
        : (baseSeconds ?? 0);
    return (base * intensityFactor * (isUnilateral ? 0.7 : 1.0)).round();
  }

  String get durationString => workoutType == WorkoutType.static
      ? '${targetForIntensity(1)} Sekunden'
      : '${targetForIntensity(1)} Wiederholungen';

  String get durationStringShort => workoutType == WorkoutType.static
      ? '${targetForIntensity(1)} Sek.'
      : '${targetForIntensity(1)} Wdh.';

  ImpactLevel get impactLevel {
    if (impactScore < 0.33) {
      return ImpactLevel.low;
    }
    if (impactScore < 0.67) {
      return ImpactLevel.medium;
    }
    return ImpactLevel.high;
  }

  Workout({
    required this.id,
    required this.name,
    required this.description,
    required this.coachingCues,
    required this.usedMuscleGroups,
    required this.tags,
    required this.workoutType,
    required this.impactScore,
    this.baseReps,
    this.baseSeconds,
    this.videoExplanationUrl,
    this.properties,
  });

  factory Workout.fromJson(Map<String, dynamic> json) {
    return Workout(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String,
      coachingCues: json['coachingCues'] as String? ?? '',
      usedMuscleGroups: (json['muscleGroups'] ?? [])
          .map<String>((e) => e as String)
          .toList(),
      tags: (json['tags'] ?? []).map<String>((e) => e as String).toList(),
      baseReps: json['baseReps'] as int?,
      baseSeconds: json['baseSeconds'] as int?,
      workoutType: workoutTypeFromString(json['type'] as String? ?? 'static'),
      impactScore: (json['impactScore'] as num?)?.toDouble() ?? 0.0,
      videoExplanationUrl: json['videoExplanationUrl'] as String?,
      properties: (json['properties'] ?? [])
          .map<WorkoutProperty>((e) => WorkoutProperty.fromJSON(e))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'coachingCues': coachingCues,
    'muscleGroups': usedMuscleGroups,
    'tags': tags,
    'baseReps': baseReps,
    'baseSeconds': baseSeconds,
    'impactLevel': impactLevel.name,
    'type': workoutTypeToFirestoreString(workoutType),
    'impactScore': impactScore,
    'videoExplanationUrl': videoExplanationUrl,
    'properties': properties != null
        ? properties!.map((e) => e.toJson()).toList()
        : [],
  };
}

enum TimeOfDay { any, morning, afternoon, evening }

class ScheduledWorkout extends Workout {
  /// (TimeOfDay, int, bool) = (time, planned reps/seconds/units, completed)
  List<WorkoutStep> schedule;
  int intensityFactor;
  DateTime? scheduledDay;

  /// Firestore document id of this concrete workout session. Unlike the
  /// immutable workout id this is unique for every execution.
  String? historyId;
  String? planId;
  int? planPosition;
  int? planExerciseCount;

  ScheduledWorkout({
    // super fields
    required super.id,
    required super.name,
    required super.description,
    required super.coachingCues,
    required super.usedMuscleGroups,
    required super.tags,
    required super.workoutType,
    required super.impactScore,
    super.baseReps,
    super.baseSeconds,
    super.videoExplanationUrl,
    super.properties,
    // own field
    required List<WorkoutStep> schedule,
    required this.intensityFactor,
    this.planPosition,
  }) : schedule = schedule
           .map((WorkoutStep step) => WorkoutStep.copy(step))
           .toList(growable: false);

  String get durationString => workoutType == WorkoutType.static
      ? '${targetForIntensity(intensityFactor)} Sekunden'
      : '${targetForIntensity(intensityFactor)} Wiederholungen';

  String get durationStringShort => workoutType == WorkoutType.static
      ? '${targetForIntensity(intensityFactor)} Sek.'
      : '${targetForIntensity(intensityFactor)} Wdh.';

  bool get hasActivity =>
      schedule.any((step) => (step.actualValue ?? step.completedUnits) > 0);

  /// Goal attainment is separate from whether a round has been submitted.
  /// Old history entries without actual values retain their round-based credit.
  double achievedUnits(WorkoutStep step) {
    final int target =
        step.targetValue ??
        (workoutType == WorkoutType.dynamic
            ? (baseReps ?? 0) * intensityFactor
            : (baseSeconds ?? 0) * intensityFactor);
    if (step.plannedUnits <= 0) return 0;
    if (step.actualValue == null || target <= 0) {
      return step.completedUnits.clamp(0, step.plannedUnits).toDouble();
    }
    return (step.actualValue! / target).clamp(
      0.0,
      step.plannedUnits.toDouble(),
    );
  }

  double get progress {
    final int planned = schedule.fold<int>(
      0,
      (sum, step) => sum + step.plannedUnits,
    );
    final double achieved = schedule.fold<double>(
      0,
      (sum, step) => sum + achievedUnits(step),
    );
    return planned <= 0 ? 0 : (achieved / planned).clamp(0.0, 1.0);
  }

  double get effectiveImpactScore => impactScore * progress;

  ImpactLevel get effectiveImpactLevel => effectiveImpactScore < 0.33
      ? ImpactLevel.low
      : effectiveImpactScore < 0.67
      ? ImpactLevel.medium
      : ImpactLevel.high;

  /// First round that can still accept a completion, including multi-unit steps.
  int? get nextIncompleteScheduleEntryIndex {
    for (final entry in schedule.indexed) {
      if (entry.$2.completedUnits < entry.$2.plannedUnits) return entry.$1;
    }
    return null;
  }

  bool get isCompleted {
    for (var entry in schedule) {
      if (entry.completedUnits < entry.plannedUnits) {
        return false;
      }
    }
    return true;
  }

  factory ScheduledWorkout.fromBaseWorkout(
    Workout base,
    List<WorkoutStep> schedule,
    int intensityFactor,
  ) {
    return ScheduledWorkout(
      id: base.id,
      name: base.name,
      description: base.description,
      coachingCues: base.coachingCues,
      usedMuscleGroups: base.usedMuscleGroups,
      tags: base.tags,
      workoutType: base.workoutType,
      impactScore: base.impactScore,
      baseReps: base.baseReps,
      baseSeconds: base.baseSeconds,
      videoExplanationUrl: base.videoExplanationUrl,
      properties: base.properties,
      schedule: schedule,
      intensityFactor:
          intensityFactor, // Default intensity factor, can be adjusted as needed
    );
  }

  factory ScheduledWorkout.fromJson(Map<String, dynamic> json) {
    Workout baseWorkout = Workout.fromJson(json);
    List<WorkoutStep> schedule = [];
    if (json['schedule'] != null) {
      for (var entry in json['schedule']) {
        TimeOfDay timeOfDay = TimeOfDay.values.firstWhere(
          (e) => e.name == (entry['timeOfDay'] as String? ?? 'any'),
          orElse: () => TimeOfDay.any,
        );
        int plannedUnits = entry['plannedUnits'] as int;
        int completed = entry['completedUnits'] as int;
        schedule.add(
          WorkoutStep(
            timeOfDay: timeOfDay,
            plannedUnits: plannedUnits,
            completedUnits: completed,
            actualValue: entry['actualValue'] as int?,
            targetValue: entry['targetValue'] as int?,
          ),
        );
      }
    }
    int intensityFactor = json['intensityFactor'] as int? ?? 1;

    final result = ScheduledWorkout.fromBaseWorkout(
      baseWorkout,
      schedule,
      intensityFactor,
    );
    result.historyId = json['historyId'] as String?;
    result.planId = json['planId'] as String?;
    result.planPosition = (json['planPosition'] as num?)?.toInt();
    result.planExerciseCount = (json['planExerciseCount'] as num?)?.toInt();
    final scheduledAt = json['scheduledAt'];
    if (scheduledAt is Timestamp) result.scheduledDay = scheduledAt.toDate();
    if (scheduledAt is String)
      result.scheduledDay = DateTime.tryParse(scheduledAt);
    return result;
  }

  Map<String, dynamic> toJson() {
    final baseJson = super.toJson();
    baseJson.addAll({
      'schedule': schedule
          .map(
            (entry) => {
              'timeOfDay': entry.timeOfDay.name,
              'plannedUnits': entry.plannedUnits,
              'completedUnits': entry.completedUnits,
              'actualValue': entry.actualValue,
              'targetValue': entry.targetValue,
            },
          )
          .toList(),
      'completionRatio': progress,
      'effectiveImpactScore': effectiveImpactScore,
      'intensityFactor': intensityFactor,
      'planId': planId,
      'planPosition': planPosition,
      'planExerciseCount': planExerciseCount,
    });
    return baseJson;
  }

  Future<void> saveAsDailyWorkoutPlan() async {
    print('FB usage indirect: Saving daily workout plan');
    // SharedPreferences prefs = await SharedPreferences.getInstance();
    // Map<String, dynamic> jsonData = toJson();
    // DateTime now = DateTime.now();
    // DateFormat df = DateFormat('yyyy-MM-dd');
    await uploadWorkoutToServer(this);
    // jsonData['day_planned'] = df.format(now);
    // String jsonString = jsonEncode(jsonData);
    // await prefs.setString('daily_workout_plan', jsonString);
  }
}

/// A Tagesaufgabe is a plan made up of one or more independent exercises.
/// The exercises remain separate history records, so several plans per day and
/// variable actual repetitions can be represented without changing `workouts`.
class DailyWorkoutPlan {
  DailyWorkoutPlan({required this.id, required this.workouts});

  final String id;
  final List<ScheduledWorkout> workouts;

  bool get isCompleted =>
      workouts.isNotEmpty &&
      workouts.every((ScheduledWorkout workout) => workout.isCompleted);

  double get progress {
    final int planned = workouts.fold<int>(
      0,
      (int total, ScheduledWorkout workout) =>
          total +
          workout.schedule.fold<int>(
            0,
            (int sum, WorkoutStep step) => sum + step.plannedUnits,
          ),
    );
    final double completed = workouts.fold<double>(
      0,
      (double total, ScheduledWorkout workout) =>
          total +
          workout.schedule.fold<double>(
            0,
            (double sum, WorkoutStep step) => sum + workout.achievedUnits(step),
          ),
    );
    return planned == 0 ? 0 : (completed / planned).clamp(0, 1);
  }
}

class WorkoutScheduleEntry {
  TimeOfDay timeOfDay;
  int plannedUnits;
  int completedUnits;

  WorkoutScheduleEntry({
    required this.timeOfDay,
    required this.plannedUnits,
    required this.completedUnits,
  });
}

class WorkoutStep {
  TimeOfDay timeOfDay;
  int plannedUnits;
  int completedUnits;
  int? actualValue;
  int? targetValue;

  WorkoutStep({
    required this.timeOfDay,
    required this.plannedUnits,
    required this.completedUnits,
    this.actualValue,
    this.targetValue,
  });

  WorkoutStep.copy(WorkoutStep other)
    : timeOfDay = other.timeOfDay,
      plannedUnits = other.plannedUnits,
      completedUnits = other.completedUnits,
      actualValue = other.actualValue,
      targetValue = other.targetValue;

  factory WorkoutStep.fromTuple((TimeOfDay, int, int) input) {
    return WorkoutStep(
      timeOfDay: input.$1,
      plannedUnits: input.$2,
      completedUnits: input.$3,
    );
  }
}
