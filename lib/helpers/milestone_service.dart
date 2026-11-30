import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rize/helpers/auth_service.dart';
import 'package:rize/firestore.dart';
import 'package:rize/types/workout.dart';

enum MilestoneCategory { career, weekly, monthly }

enum MilestoneMetric {
  workouts,
  streak,
  repetitions,
  holdSeconds,
  rounds,
  activeDays,
  muscleGroups,
  completedTaskDays,
  successfulWeeks,
  repeatedExercises,
  comebackDays,
}

const _comebackTarget = 3;
const _comebackPauseDays = 7;
const _comebackWindowDays = 7;

class MilestoneDefinition {
  const MilestoneDefinition({
    required this.id,
    required this.category,
    required this.metric,
    required this.target,
    required this.emoji,
    required this.title,
    required this.message,
    this.description,
  });

  final String id;
  final MilestoneCategory category;
  final MilestoneMetric metric;
  final int target;
  final String emoji;
  final String title;
  final String message;
  final String? description;
}

class MilestoneState {
  const MilestoneState({
    required this.definition,
    required this.current,
    required this.storageId,
    this.periodLabel,
  });

  final MilestoneDefinition definition;
  final int current;
  final String storageId;
  final String? periodLabel;

  bool get reached => current >= definition.target;
  double get progress =>
      definition.target <= 0 ? 0 : (current / definition.target).clamp(0, 1);

  String get progressLabel {
    switch (definition.metric) {
      case MilestoneMetric.holdSeconds:
        return '${current ~/ 60} / ${definition.target ~/ 60} Min.';
      case MilestoneMetric.repetitions:
        return '$current / ${definition.target} Wdh.';
      case MilestoneMetric.activeDays:
      case MilestoneMetric.completedTaskDays:
      case MilestoneMetric.comebackDays:
        return '$current / ${definition.target} Tage';
      case MilestoneMetric.muscleGroups:
        return '$current / ${definition.target} Gruppen';
      case MilestoneMetric.successfulWeeks:
        return '$current / ${definition.target} Wochen';
      case MilestoneMetric.repeatedExercises:
        return '$current / ${definition.target} Übungen';
      default:
        return '$current / ${definition.target}';
    }
  }

  String get description =>
      definition.description ??
      switch (definition.category) {
        MilestoneCategory.career =>
          'Dieser Meilenstein zählt Deine gesamte RIZE-Reise.',
        MilestoneCategory.weekly =>
          'Dieser Meilenstein startet jede Woche neu und belohnt Deinen aktuellen Rhythmus.',
        MilestoneCategory.monthly =>
          'Dieser Meilenstein schaut auf Deinen aktuellen Monat und Deine langfristige Konstanz.',
      };

  String get comparison {
    final int visibleValue = current.clamp(0, definition.target).toInt();
    switch (definition.metric) {
      case MilestoneMetric.repetitions:
        final int floors = (visibleValue / 18).round().clamp(1, 9999);
        return 'Das ist ungefähr so, als wärst Du $floors Stockwerke bewusst nach oben gestiegen.';
      case MilestoneMetric.holdSeconds:
        final int songs = (visibleValue / 180).round().clamp(1, 9999);
        return 'Das entspricht etwa $songs Songs lang konzentriert stabil bleiben.';
      case MilestoneMetric.streak:
        return 'Eine Serie ist wie ein kleiner Vertrag mit Dir selbst – Tag für Tag verlängert.';
      case MilestoneMetric.activeDays:
        return 'Jeder aktive Tag ist ein sichtbares Kreuz im Kalender: Du warst da.';
      case MilestoneMetric.muscleGroups:
        return 'Je mehr Muskelgruppen Du bewegst, desto vielseitiger werden Deine Impulse.';
      case MilestoneMetric.rounds:
        return 'Runden sind kleine abgeschlossene Siege – kurz, konkret und ehrlich.';
      case MilestoneMetric.workouts:
        return 'Jede Tagesaufgabe ist ein gesetzter Impuls. Aus Impulsen wird Routine.';
      case MilestoneMetric.completedTaskDays:
        return 'Pro Kalendertag zählt eine vollständig abgeschlossene Tagesaufgabe.';
      case MilestoneMetric.successfulWeeks:
        return 'Eine Woche zählt, sobald Du an drei Tagen von Montag bis Sonntag eine Tagesaufgabe abgeschlossen hast. Die Wochen dürfen auseinanderliegen.';
      case MilestoneMetric.repeatedExercises:
        return 'Eine Übung zählt, sobald Du sie an zwei verschiedenen Tagen abgeschlossen hast.';
      case MilestoneMetric.comebackDays:
        return 'Nach mindestens sieben trainingsfreien Tagen hast Du ab dem Wiedereinstieg sieben Tage Zeit für drei abgeschlossene Tagesaufgaben.';
    }
  }
}

const List<MilestoneDefinition> milestoneDefinitions = <MilestoneDefinition>[
  MilestoneDefinition(
    id: 'first_workout',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.workouts,
    target: 1,
    emoji: '🚀',
    title: 'Der Anfang ist gemacht',
    message: 'Du hast den wichtigsten Schritt genommen: den ersten.',
  ),
  MilestoneDefinition(
    id: 'workouts_5',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.workouts,
    target: 5,
    emoji: '⭐',
    title: 'Du bleibst dran',
    message: 'Fünf Impulse – aus einem Start wird eine Gewohnheit.',
  ),
  MilestoneDefinition(
    id: 'workouts_25',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.workouts,
    target: 25,
    emoji: '🏅',
    title: '25-mal stärker',
    message: 'Du hast Dir bereits 25 starke Momente geschenkt.',
  ),
  MilestoneDefinition(
    id: 'workouts_75',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.workouts,
    target: 75,
    emoji: '🏆',
    title: 'RIZE Veteran',
    message: '75 Impulse. Das ist keine Phase mehr – das bist Du.',
  ),
  MilestoneDefinition(
    id: 'streak_3',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.streak,
    target: 3,
    emoji: '🔥',
    title: 'Funke entfacht',
    message: 'Drei aktive Tage am Stück. Deine Serie lebt.',
  ),
  MilestoneDefinition(
    id: 'streak_7',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.streak,
    target: 7,
    emoji: '🔥',
    title: 'Eine starke Woche',
    message: 'Sieben Tage Serie – Du hältst Dein Versprechen an Dich.',
  ),
  MilestoneDefinition(
    id: 'streak_14',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.streak,
    target: 14,
    emoji: '❤️‍🔥',
    title: 'Unaufhaltsam',
    message: 'Zwei Wochen konsequent. Genau so entsteht Veränderung.',
  ),
  MilestoneDefinition(
    id: 'streak_30',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.streak,
    target: 30,
    emoji: '👑',
    title: '30 Tage RIZE',
    message: 'Einen ganzen Monat lang bist Du für Dich aufgestanden.',
  ),
  MilestoneDefinition(
    id: 'reps_100',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.repetitions,
    target: 100,
    emoji: '🔁',
    title: 'Die ersten Hundert',
    message: '100 Wiederholungen gesammelt – jede einzelne zählt.',
  ),
  MilestoneDefinition(
    id: 'reps_500',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.repetitions,
    target: 500,
    emoji: '💪',
    title: '500 Wiederholungen',
    message: 'Deine Ausdauer wächst mit jeder Wiederholung.',
  ),
  MilestoneDefinition(
    id: 'reps_1000',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.repetitions,
    target: 1000,
    emoji: '⚡',
    title: 'Vierstellig stark',
    message: '1.000 Wiederholungen – eine beeindruckende Leistung.',
  ),
  MilestoneDefinition(
    id: 'reps_5000',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.repetitions,
    target: 5000,
    emoji: '🚀',
    title: 'Bewegungsmaschine',
    message: '5.000 Wiederholungen. Dein Einsatz spricht für sich.',
  ),
  MilestoneDefinition(
    id: 'hold_5',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.holdSeconds,
    target: 300,
    emoji: '⏱️',
    title: 'Fünf Minuten Kontrolle',
    message: 'Insgesamt fünf Minuten gehalten – Ruhe kann stark sein.',
  ),
  MilestoneDefinition(
    id: 'hold_15',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.holdSeconds,
    target: 900,
    emoji: '⏳',
    title: '15 Minuten Fokus',
    message: 'Deine Haltekraft und Dein Fokus wachsen gemeinsam.',
  ),
  MilestoneDefinition(
    id: 'hold_60',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.holdSeconds,
    target: 3600,
    emoji: '🗿',
    title: 'Eine Stunde Stabilität',
    message:
        '60 Minuten mit zeitbasierten Übungen – echte Kontrolle, Stück für Stück.',
  ),
  MilestoneDefinition(
    id: 'rounds_10',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.rounds,
    target: 10,
    emoji: '✅',
    title: '10 Runden geschafft',
    message: 'Zehnmal angefangen und bis zum Ende durchgezogen.',
  ),
  MilestoneDefinition(
    id: 'rounds_25',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.rounds,
    target: 25,
    emoji: '🏁',
    title: '25 starke Runden',
    message: 'Du sammelst keine Ausreden, sondern abgeschlossene Runden.',
  ),
  MilestoneDefinition(
    id: 'rounds_50',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.rounds,
    target: 50,
    emoji: '🎯',
    title: 'Halbes Jahrhundert',
    message: '50 Runden – Deine Konstanz zahlt sich aus.',
  ),
  MilestoneDefinition(
    id: 'week_days_3',
    category: MilestoneCategory.weekly,
    metric: MilestoneMetric.activeDays,
    target: 3,
    emoji: '🌱',
    title: 'Dreifach stark',
    message: 'Drei aktive Tage in dieser Woche. Stark dosiert!',
  ),
  MilestoneDefinition(
    id: 'week_days_5',
    category: MilestoneCategory.weekly,
    metric: MilestoneMetric.activeDays,
    target: 5,
    emoji: '🔥',
    title: 'Wochenheld',
    message: 'Fünf aktive Tage – Du hast diese Woche gerockt.',
  ),
  MilestoneDefinition(
    id: 'week_rounds_10',
    category: MilestoneCategory.weekly,
    metric: MilestoneMetric.rounds,
    target: 10,
    emoji: '🎯',
    title: 'Rundenjäger',
    message: 'Zehn Runden in einer Woche. Saubere Arbeit.',
  ),
  MilestoneDefinition(
    id: 'week_muscles_4',
    category: MilestoneCategory.weekly,
    metric: MilestoneMetric.muscleGroups,
    target: 4,
    emoji: '🧩',
    title: 'Rundum bewegt',
    message: 'Vier Muskelgruppen in einer Woche – schön ausgewogen.',
  ),
  MilestoneDefinition(
    id: 'month_days_12',
    category: MilestoneCategory.monthly,
    metric: MilestoneMetric.activeDays,
    target: 12,
    emoji: '📆',
    title: 'Monat in Bewegung',
    message: 'Zwölf aktive Tage – Bewegung hat einen festen Platz.',
  ),
  MilestoneDefinition(
    id: 'month_workouts_20',
    category: MilestoneCategory.monthly,
    metric: MilestoneMetric.workouts,
    target: 20,
    emoji: '🏆',
    title: '20 Impulse im Monat',
    message: 'Du hast diesen Monat außergewöhnlich konsequent trainiert.',
  ),
  MilestoneDefinition(
    id: 'month_reps_1000',
    category: MilestoneCategory.monthly,
    metric: MilestoneMetric.repetitions,
    target: 1000,
    emoji: '⚡',
    title: 'Monat der Tausend',
    message: '1.000 Wiederholungen in einem Monat – wow.',
  ),
  MilestoneDefinition(
    id: 'month_hold_30',
    category: MilestoneCategory.monthly,
    metric: MilestoneMetric.holdSeconds,
    target: 1800,
    emoji: '⏱️',
    title: '30 Minuten Stabilität',
    message:
        'Eine halbe Stunde mit zeitbasierten Übungen in diesem Monat gesammelt.',
  ),
  MilestoneDefinition(
    id: 'month_muscles_8',
    category: MilestoneCategory.monthly,
    metric: MilestoneMetric.muscleGroups,
    target: 8,
    emoji: '🌈',
    title: 'Ganzheitlich stark',
    message: 'Acht Muskelgruppen bewegt – Dein Monat war vielseitig.',
  ),
  MilestoneDefinition(
    id: 'month_days_3',
    category: MilestoneCategory.monthly,
    metric: MilestoneMetric.activeDays,
    target: 3,
    emoji: '🌱',
    title: 'Dein Monat beginnt',
    message: 'Drei aktive Tage. Du legst den Grundstein für Deinen Monat.',
  ),
  MilestoneDefinition(
    id: 'month_days_5',
    category: MilestoneCategory.monthly,
    metric: MilestoneMetric.activeDays,
    target: 5,
    emoji: '✨',
    title: 'Fünf Tage für Dich',
    message:
        'Du hast Dir diesen Monat schon fünfmal Zeit für Bewegung genommen.',
  ),
  MilestoneDefinition(
    id: 'month_days_8',
    category: MilestoneCategory.monthly,
    metric: MilestoneMetric.activeDays,
    target: 8,
    emoji: '📆',
    title: 'Ein guter Rhythmus',
    message: 'Acht aktive Tage in diesem Monat. Deine Routine wächst.',
  ),
  MilestoneDefinition(
    id: 'month_days_20',
    category: MilestoneCategory.monthly,
    metric: MilestoneMetric.activeDays,
    target: 20,
    emoji: '👑',
    title: 'Ein Monat voller Konstanz',
    message: '20 aktive Tage. Du hast Bewegung zu Deinem Alltag gemacht.',
  ),
  MilestoneDefinition(
    id: 'month_reps_100',
    category: MilestoneCategory.monthly,
    metric: MilestoneMetric.repetitions,
    target: 100,
    emoji: '🔁',
    title: 'Hundert gute Gründe',
    message: 'Die ersten 100 Wiederholungen dieses Monats gehören Dir.',
  ),
  MilestoneDefinition(
    id: 'month_reps_300',
    category: MilestoneCategory.monthly,
    metric: MilestoneMetric.repetitions,
    target: 300,
    emoji: '💪',
    title: '300-mal in Bewegung',
    message: 'Jede Wiederholung hat zu diesem Monat beigetragen.',
  ),
  MilestoneDefinition(
    id: 'month_reps_500',
    category: MilestoneCategory.monthly,
    metric: MilestoneMetric.repetitions,
    target: 500,
    emoji: '⚡',
    title: 'Ein halbes Tausend',
    message: '500 Wiederholungen in diesem Monat. Dein Einsatz summiert sich.',
  ),
  MilestoneDefinition(
    id: 'month_reps_2000',
    category: MilestoneCategory.monthly,
    metric: MilestoneMetric.repetitions,
    target: 2000,
    emoji: '🚀',
    title: 'Zweitausend Schritte weiter',
    message: '2.000 Wiederholungen. Du hast diesen Monat viel bewegt.',
  ),
  MilestoneDefinition(
    id: 'month_hold_5',
    category: MilestoneCategory.monthly,
    metric: MilestoneMetric.holdSeconds,
    target: 300,
    emoji: '⏱️',
    title: 'Fünf Minuten Fokus',
    message: 'Fünf Minuten gehalten in diesem Monat. Stark und kontrolliert.',
  ),
  MilestoneDefinition(
    id: 'month_hold_15',
    category: MilestoneCategory.monthly,
    metric: MilestoneMetric.holdSeconds,
    target: 900,
    emoji: '⏳',
    title: 'Deine stabile Viertelstunde',
    message: '15 Minuten Haltezeit in diesem Monat gesammelt.',
  ),
  MilestoneDefinition(
    id: 'month_hold_60',
    category: MilestoneCategory.monthly,
    metric: MilestoneMetric.holdSeconds,
    target: 3600,
    emoji: '🗿',
    title: 'Eine Stunde für Deine Stabilität',
    message:
        '60 Minuten Haltezeit in diesem Monat. Stück für Stück erarbeitet.',
  ),
  MilestoneDefinition(
    id: 'month_rounds_10',
    category: MilestoneCategory.monthly,
    metric: MilestoneMetric.rounds,
    target: 10,
    emoji: '🎯',
    title: 'Zehn kleine Siege',
    message: 'Zehn abgeschlossene Runden in diesem Monat. Jede zählt.',
  ),
  MilestoneDefinition(
    id: 'month_rounds_30',
    category: MilestoneCategory.monthly,
    metric: MilestoneMetric.rounds,
    target: 30,
    emoji: '🏁',
    title: '30 Runden weiter',
    message: 'Du hast diesen Monat 30 Runden geschafft.',
  ),
  MilestoneDefinition(
    id: 'month_rounds_60',
    category: MilestoneCategory.monthly,
    metric: MilestoneMetric.rounds,
    target: 60,
    emoji: '🏆',
    title: 'Dein Monat läuft rund',
    message: '60 Runden in diesem Monat. Konstanz, die sichtbar wird.',
  ),
  MilestoneDefinition(
    id: 'month_muscles_4',
    category: MilestoneCategory.monthly,
    metric: MilestoneMetric.muscleGroups,
    target: 4,
    emoji: '🧩',
    title: 'Vielseitig gestartet',
    message: 'Vier Muskelgruppen in diesem Monat trainiert.',
  ),
  MilestoneDefinition(
    id: 'month_muscles_12',
    category: MilestoneCategory.monthly,
    metric: MilestoneMetric.muscleGroups,
    target: 12,
    emoji: '🌈',
    title: 'Bewegung von Kopf bis Fuß',
    message: 'Zwölf Muskelgruppen in einem Monat. Rundum gut für Dich.',
  ),
  MilestoneDefinition(
    id: 'week_reps_100',
    category: MilestoneCategory.weekly,
    metric: MilestoneMetric.repetitions,
    target: 100,
    emoji: '💪',
    title: 'Hundert in dieser Woche',
    message: '100 Wiederholungen diese Woche. Ein guter Rhythmus.',
  ),
  MilestoneDefinition(
    id: 'week_hold_5',
    category: MilestoneCategory.weekly,
    metric: MilestoneMetric.holdSeconds,
    target: 300,
    emoji: '⏱️',
    title: 'Stabile Woche',
    message: 'Fünf Minuten Haltezeit in dieser Woche gesammelt.',
  ),
  MilestoneDefinition(
    id: 'workouts_10',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.workouts,
    target: 10,
    emoji: '⭐',
    title: 'Zehnmal für Dich',
    message: 'Zehn Impulse. Du bist drangeblieben.',
  ),
  MilestoneDefinition(
    id: 'workouts_50',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.workouts,
    target: 50,
    emoji: '🏅',
    title: '50 starke Momente',
    message: '50 Impulse. Deine Routine trägt Dich.',
  ),
  MilestoneDefinition(
    id: 'task_days_100',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.completedTaskDays,
    target: 100,
    emoji: '💯',
    title: '100 Tage für Dich',
    description: 'Schließe an 100 verschiedenen Tagen eine Tagesaufgabe ab.',
    message: 'An 100 Tagen hast Du Dir Zeit für Bewegung genommen.',
  ),
  MilestoneDefinition(
    id: 'task_days_250',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.completedTaskDays,
    target: 250,
    emoji: '🎯',
    title: '250 Impulse gesetzt',
    description: 'Schließe an 250 verschiedenen Tagen eine Tagesaufgabe ab.',
    message:
        '250 Tage mit einer abgeschlossenen Tagesaufgabe. Bewegung hat einen festen Platz in Deinem Alltag.',
  ),
  MilestoneDefinition(
    id: 'task_days_500',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.completedTaskDays,
    target: 500,
    emoji: '🏆',
    title: '500 Tage in Bewegung',
    description: 'Schließe an 500 verschiedenen Tagen eine Tagesaufgabe ab.',
    message:
        'Du hast an 500 Tagen eine Tagesaufgabe abgeschlossen. Schau, was über die Zeit zusammengekommen ist.',
  ),
  MilestoneDefinition(
    id: 'successful_weeks_4',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.successfulWeeks,
    target: 4,
    emoji: '📅',
    title: 'Vier starke Wochen',
    description: 'Sammle vier erfolgreiche Wochen.',
    message:
        'In vier Wochen hast Du an jeweils mindestens drei Tagen Deine Tagesaufgabe abgeschlossen.',
  ),
  MilestoneDefinition(
    id: 'successful_weeks_12',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.successfulWeeks,
    target: 12,
    emoji: '🗓️',
    title: '12 Wochen im Rhythmus',
    description: 'Sammle zwölf erfolgreiche Wochen.',
    message:
        'Zwölf erfolgreiche Wochen. Du hast einen Rhythmus gefunden, der in Deinen Alltag passt.',
  ),
  MilestoneDefinition(
    id: 'successful_weeks_26',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.successfulWeeks,
    target: 26,
    emoji: '🧭',
    title: '26 Wochen drangeblieben',
    description: 'Sammle 26 erfolgreiche Wochen.',
    message:
        '26 erfolgreiche Wochen ergeben zusammen ein halbes Jahr regelmäßiger Bewegung.',
  ),
  MilestoneDefinition(
    id: 'successful_weeks_52',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.successfulWeeks,
    target: 52,
    emoji: '🏅',
    title: '52 Wochen voller Bewegung',
    description: 'Sammle 52 erfolgreiche Wochen.',
    message:
        'Du hast 52 erfolgreiche Wochen gesammelt. Das entspricht einem ganzen Jahr mit mindestens drei Bewegungstagen pro Woche.',
  ),
  MilestoneDefinition(
    id: 'repeated_exercises_5',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.repeatedExercises,
    target: 5,
    emoji: '🧩',
    title: 'Fünf Übungen im Repertoire',
    description: 'Baue Dir ein Repertoire aus fünf verschiedenen Übungen auf.',
    message:
        'Fünf verschiedene Übungen hast Du wiederholt. Dein Training wird vielseitiger.',
  ),
  MilestoneDefinition(
    id: 'repeated_exercises_10',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.repeatedExercises,
    target: 10,
    emoji: '🌈',
    title: 'Zehn Übungen im Repertoire',
    description: 'Baue Dir ein Repertoire aus zehn verschiedenen Übungen auf.',
    message:
        'Du hast zehn verschiedene Übungen an mehreren Tagen abgeschlossen. Damit bringst Du Abwechslung in Dein Training.',
  ),
  MilestoneDefinition(
    id: 'comeback_3_days',
    category: MilestoneCategory.career,
    metric: MilestoneMetric.comebackDays,
    target: _comebackTarget,
    emoji: '🔄',
    title: 'Zurück im Rhythmus',
    description:
        'Schließe nach einer Trainingspause wieder regelmäßig Tagesaufgaben ab.',
    message:
        'Nach Deiner Pause hast Du innerhalb einer Woche drei Tagesaufgaben abgeschlossen. Schön, dass Du wieder dabei bist.',
  ),
];

Future<List<MilestoneState>> evaluateMilestonesForCelebration({
  List<ScheduledWorkout>? history,
  ScheduledWorkout? completedWorkout,
  ScheduledWorkout? previousWorkout,
}) async {
  final String userId = authServiceNotifier.value.currentUser?.uid ?? '';
  if (userId.isEmpty) return const <MilestoneState>[];
  final loadedHistory = history ?? await loadWorkoutHistoryFromServer();
  final List<MilestoneState> states =
      completedWorkout != null && previousWorkout != null
      ? milestonesReachedByCompletion(
          loadedHistory,
          previousWorkout,
          completedWorkout,
        )
      : buildMilestoneStates(loadedHistory);
  final CollectionReference<Map<String, dynamic>> collection = FirebaseFirestore
      .instance
      .collection('users')
      .doc(userId)
      .collection('milestones');
  final preferences = await SharedPreferences.getInstance();
  final locallyShown =
      preferences.getStringList('milestones_shown_$userId') ?? [];
  final claimed = <String, bool>{};
  try {
    final snapshot = await collection.get();
    for (final doc in snapshot.docs) {
      final data = doc.data();
      claimed[doc.id] =
          data['celebrationPending'] == true || data['celebratedAt'] == null;
    }
  } on FirebaseException catch (error) {
    // A separate achievements permission/read failure must not hide a reached
    // milestone. Local acknowledgements keep retries from repeating popups.
    debugPrint('Milestone acknowledgements unavailable: ${error.code}');
  }
  for (final id in locallyShown) {
    claimed[id] = false;
  }
  final celebrations = milestonesRequiringCelebration(states, claimed);
  // A failed write must not suppress the popup. Persist the achievement only
  // after acknowledgement; workout history remains the source of truth.
  return celebrations;
}

Future<void> markMilestoneCelebrationsShown(
  Iterable<MilestoneState> milestones,
) async {
  final List<MilestoneState> shown = milestones.toList(growable: false);
  final String userId = authServiceNotifier.value.currentUser?.uid ?? '';
  if (userId.isEmpty || shown.isEmpty) return;

  final preferences = await SharedPreferences.getInstance();
  final key = 'milestones_shown_$userId';
  final ids = {
    ...?preferences.getStringList(key),
    ...shown.map((state) => state.storageId),
  };
  await preferences.setStringList(key, ids.toList());
  final CollectionReference<Map<String, dynamic>> collection = FirebaseFirestore
      .instance
      .collection('users')
      .doc(userId)
      .collection('milestones');
  final WriteBatch batch = FirebaseFirestore.instance.batch();
  for (final MilestoneState milestone in shown) {
    batch.set(collection.doc(milestone.storageId), <String, dynamic>{
      'milestoneId': milestone.definition.id,
      'category': milestone.definition.category.name,
      'title': milestone.definition.title,
      'current': milestone.current,
      'target': milestone.definition.target,
      'periodLabel': milestone.periodLabel,
      'achievedAt': FieldValue.serverTimestamp(),
      'celebrationPending': false,
      'celebratedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
  try {
    await batch.commit();
  } on FirebaseException catch (error) {
    debugPrint('Milestone acknowledgement retained locally: ${error.code}');
  }
}

/// Compare the same history with just this session replaced. The just-saved
/// session is authoritative even if the history query still has an older copy.
List<MilestoneState> milestonesReachedByCompletion(
  List<ScheduledWorkout> history,
  ScheduledWorkout previous,
  ScheduledWorkout completed,
) {
  final now = DateTime.now();
  final others = history
      .where(
        (workout) => completed.historyId != null
            ? workout.historyId != completed.historyId
            : !identical(workout, completed),
      )
      .toList();
  final previousStates = buildMilestoneStates([
    ...others,
    previous,
  ], referenceTime: now);
  final before = {
    for (final state in previousStates) state.storageId: state.reached,
  };
  return buildMilestoneStates([...others, completed], referenceTime: now)
      .where((state) => state.reached && before[state.storageId] != true)
      .toList(growable: false);
}

List<MilestoneState> milestonesRequiringCelebration(
  Iterable<MilestoneState> states,
  Map<String, bool> claimedMilestones,
) {
  return states
      .where(
        (MilestoneState state) =>
            state.reached &&
            (!claimedMilestones.containsKey(state.storageId) ||
                claimedMilestones[state.storageId] == true),
      )
      .toList(growable: false);
}

List<MilestoneState> buildMilestoneStates(
  List<ScheduledWorkout> history, {
  DateTime? referenceTime,
}) {
  final DateTime now = referenceTime ?? DateTime.now();
  final DateTime weekStart = _startOfWeek(now);
  final DateTime monthStart = DateTime(now.year, now.month);
  final career = {
    ..._summarize(history),
    ..._summarizeCareerGoals(history, now),
  };
  final week = _summarize(
    history.where((workout) => _isOnOrAfter(workout.scheduledDay, weekStart)),
  );
  final month = _summarize(
    history.where((workout) => _isOnOrAfter(workout.scheduledDay, monthStart)),
  );
  final String weekKey = _dateKey(weekStart);
  final String monthKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';

  return milestoneDefinitions
      .map((definition) {
        final summary = switch (definition.category) {
          MilestoneCategory.career => career,
          MilestoneCategory.weekly => week,
          MilestoneCategory.monthly => month,
        };
        final String suffix = switch (definition.category) {
          MilestoneCategory.career => '',
          MilestoneCategory.weekly => '_$weekKey',
          MilestoneCategory.monthly => '_$monthKey',
        };
        final String? periodLabel = switch (definition.category) {
          MilestoneCategory.career => null,
          MilestoneCategory.weekly => 'Diese Woche',
          MilestoneCategory.monthly => 'Dieser Monat',
        };
        return MilestoneState(
          definition: definition,
          current: summary[definition.metric]!,
          storageId: '${definition.id}$suffix',
          periodLabel: periodLabel,
        );
      })
      .toList(growable: false);
}

Map<MilestoneMetric, int> _summarize(Iterable<ScheduledWorkout> workouts) {
  int completedWorkouts = 0;
  int repetitions = 0;
  int holdSeconds = 0;
  int rounds = 0;
  final Set<DateTime> activeDays = <DateTime>{};
  final Set<String> muscles = <String>{};

  for (final ScheduledWorkout workout in workouts) {
    final int completedRounds = workout.schedule.fold<int>(
      0,
      (total, step) => total + step.completedUnits,
    );
    if (completedRounds <= 0) continue;
    rounds += completedRounds;
    if (workout.isCompleted) completedWorkouts++;
    if (workout.scheduledDay != null) {
      activeDays.add(_day(workout.scheduledDay!));
    }
    muscles.addAll(workout.usedMuscleGroups);
    for (final WorkoutStep step in workout.schedule) {
      final int fallback = workout.workoutType == WorkoutType.dynamic
          ? (workout.baseReps ?? 0) *
                workout.intensityFactor *
                step.completedUnits
          : (workout.baseSeconds ?? 0) *
                workout.intensityFactor *
                step.completedUnits;
      if (workout.workoutType == WorkoutType.dynamic) {
        repetitions += step.actualValue ?? fallback;
      } else {
        holdSeconds += step.actualValue ?? fallback;
      }
    }
  }

  return {
    MilestoneMetric.workouts: completedWorkouts,
    MilestoneMetric.streak: _bestStreak(activeDays),
    MilestoneMetric.repetitions: repetitions,
    MilestoneMetric.holdSeconds: holdSeconds,
    MilestoneMetric.rounds: rounds,
    MilestoneMetric.activeDays: activeDays.length,
    MilestoneMetric.muscleGroups: muscles.length,
  };
}

Map<MilestoneMetric, int> _summarizeCareerGoals(
  List<ScheduledWorkout> history,
  DateTime now,
) {
  final today = _calendarDay(now);
  final plans = <(DateTime, String), List<ScheduledWorkout>>{};
  final completedTaskDays = <DateTime>{};
  final daysByExercise = <String, Set<DateTime>>{};
  final trainingDays = <DateTime>{};

  for (final workout in history) {
    final date = workout.scheduledDay;
    if (date == null) continue;
    final day = _calendarDay(date);
    if (day.isAfter(today)) continue;

    if (workout.schedule.any(
      (step) => (step.actualValue ?? step.completedUnits) > 0,
    )) {
      trainingDays.add(day);
    }

    final completed = _isCompletedExercise(workout);
    if (completed) {
      daysByExercise.putIfAbsent(workout.id, () => <DateTime>{}).add(day);
    }

    final planId = workout.planId;
    if (planId == null || planId.isEmpty) {
      // Older entries store one exercise per daily task.
      if (completed) completedTaskDays.add(day);
    } else {
      plans.putIfAbsent((day, planId), () => <ScheduledWorkout>[]).add(workout);
    }
  }

  for (final plan in plans.entries) {
    final exercises = plan.value;
    if (exercises.every(
      (workout) =>
          exercises.length >= (workout.planExerciseCount ?? 1) &&
          _isCompletedExercise(workout),
    )) {
      completedTaskDays.add(plan.key.$1);
    }
  }

  final daysPerWeek = <DateTime, int>{};
  for (final day in completedTaskDays) {
    final monday = day.subtract(Duration(days: day.weekday - DateTime.monday));
    daysPerWeek.update(monday, (days) => days + 1, ifAbsent: () => 1);
  }
  trainingDays.addAll(completedTaskDays);

  return {
    MilestoneMetric.completedTaskDays: completedTaskDays.length,
    MilestoneMetric.successfulWeeks: daysPerWeek.values
        .where((days) => days >= 3)
        .length,
    MilestoneMetric.repeatedExercises: daysByExercise.values
        .where((days) => days.length >= 2)
        .length,
    MilestoneMetric.comebackDays: _comebackProgress(
      trainingDays,
      completedTaskDays,
      today,
    ),
  };
}

bool _isCompletedExercise(ScheduledWorkout workout) =>
    workout.isCompleted &&
    workout.schedule.any((step) => step.completedUnits > 0);

int _comebackProgress(
  Set<DateTime> trainingDays,
  Set<DateTime> completedTaskDays,
  DateTime today,
) {
  final days = trainingDays.toList()..sort();
  DateTime? previousDay;
  DateTime? comebackStart;
  int completedInWindow = 0;
  for (final day in days) {
    if (previousDay != null &&
        day.difference(previousDay).inDays > _comebackPauseDays) {
      comebackStart = day;
      completedInWindow = 0;
    }
    if (comebackStart != null &&
        day.difference(comebackStart).inDays < _comebackWindowDays &&
        completedTaskDays.contains(day)) {
      completedInWindow++;
      if (completedInWindow == _comebackTarget) return _comebackTarget;
    }
    previousDay = day;
  }
  return comebackStart != null &&
          today.difference(comebackStart).inDays < _comebackWindowDays
      ? completedInWindow
      : 0;
}

int _bestStreak(Set<DateTime> days) {
  if (days.isEmpty) return 0;
  final List<DateTime> sorted = days.toList()..sort();
  int best = 1;
  int current = 1;
  for (int index = 1; index < sorted.length; index++) {
    if (sorted[index].difference(sorted[index - 1]).inDays == 1) {
      current++;
      if (current > best) best = current;
    } else {
      current = 1;
    }
  }
  return best;
}

DateTime _startOfWeek(DateTime date) =>
    _day(date).subtract(Duration(days: date.weekday - DateTime.monday));
DateTime _day(DateTime date) => DateTime(date.year, date.month, date.day);
// Store calendar dates in UTC for comparisons across daylight saving changes.
DateTime _calendarDay(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day);
bool _isOnOrAfter(DateTime? value, DateTime start) =>
    value != null && !_day(value).isBefore(start);
String _dateKey(DateTime date) =>
    '${date.year}${date.month.toString().padLeft(2, '0')}${date.day.toString().padLeft(2, '0')}';
