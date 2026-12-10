import 'package:flutter/material.dart';
import 'package:rize/globals.dart' as globals;
import 'package:rize/helpers/external_link.dart';
import 'package:rize/widgets/pro_upgrade_cta.dart';
import 'package:rize/helpers/rize_style_helpers.dart';
import 'package:rize/youtube.dart';

typedef WorkoutRoutineVideo = ({String id, String title, String duration});

enum WorkoutRoutine {
  warmUp(
    'Aufwärmen',
    'Vor dem Training',
    Icons.wb_sunny_outlined,
    rizeOrange,
    'PLBOnvYR3gx_5ukqcdT_97h3iup0ok6wvB',
    [
      (id: '3bLWCfHNXoE', title: 'Aufwärmroutine', duration: '7:37'),
      (id: 'JHKkTAP-IeQ', title: 'Dynamisch aufwärmen', duration: '5:43'),
      (id: 'CKVEBC52llg', title: 'Aufwärmroutine – Teil 2', duration: '8:18'),
    ],
  ),
  coolDown(
    'Ausklang',
    'Nach dem Training',
    Icons.air_rounded,
    rizeCyan,
    'PLBOnvYR3gx_7GHq0hooGPVN55gvz_0-3n',
    [
      (id: 'bSIVT9eu-qs', title: 'Sanfter Ausklang', duration: '14:05'),
      (
        id: 'TDnqZ8wQARU',
        title: 'Fließende Beweglichkeitsübungen',
        duration: '15:05',
      ),
      (
        id: 'uHi0QxvR0jg',
        title: 'Den ganzen Körper mobilisieren',
        duration: '10:41',
      ),
      (id: 'c_9a2UbyM_M', title: 'Ausklang im Stehen', duration: '15:15'),
      (
        id: 'Y6OGjkiWH1k',
        title: 'Ganzkörper-Routine für den Morgen',
        duration: '7:36',
      ),
      (
        id: 'UX4xmtruDrA',
        title: 'Sanfter Ausklang – Teil 2',
        duration: '12:44',
      ),
      (
        id: 'IMCDxvtcqjQ',
        title: 'Sanfte Bewegungen nach Feldenkrais',
        duration: '20:59',
      ),
      (id: 'NZVv0Fd1de4', title: 'Die Wirbelsäule bewegen', duration: '6:26'),
    ],
  );

  const WorkoutRoutine(
    this.title,
    this.timing,
    this.icon,
    this.accent,
    this.playlistId,
    this.videos,
  );

  final String title;
  final String timing;
  final IconData icon;
  final Color accent;
  final String playlistId;
  final List<WorkoutRoutineVideo> videos;
}

class WorkoutRoutineCard extends StatelessWidget {
  const WorkoutRoutineCard(this.routine, {super.key});
  final WorkoutRoutine routine;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: globals.currentUserData,
    child: _playableCard(context),
    builder: (context, user, playableCard) =>
        user?.isPro == true ? playableCard! : _lockedCard(context, routine),
  );

  Widget _playableCard(BuildContext context) {
    final accent = routine.accent;
    return Material(
      color: const Color(0xFF132D48),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: accent.withValues(alpha: .35)),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: CircleAvatar(
          backgroundColor: accent.withValues(alpha: .12),
          foregroundColor: accent,
          child: Icon(routine.icon),
        ),
        title: Text(
          routine.title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          '${routine.timing} · optional',
          style: const TextStyle(color: rizeMutedText),
        ),
        trailing: Icon(
          Icons.play_circle_outline_rounded,
          color: accent,
          size: 28,
        ),
        onTap: () => Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => _WorkoutRoutinePage(routine: routine),
          ),
        ),
      ),
    );
  }
}

Widget _lockedCard(BuildContext context, WorkoutRoutine routine) =>
    ProFeatureLock(
      title: routine.title,
      description: '${routine.timing} · mit RIZE Pro',
      onTap: () =>
          showProUpgradeSheet(context, source: 'routine_${routine.name}'),
    );

class _WorkoutRoutinePage extends StatefulWidget {
  const _WorkoutRoutinePage({required this.routine});
  final WorkoutRoutine routine;
  @override
  State<_WorkoutRoutinePage> createState() => _WorkoutRoutinePageState();
}

class _WorkoutRoutinePageState extends State<_WorkoutRoutinePage> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: globals.currentUserData,
    builder: (context, user, _) => user?.isPro == true
        ? _playerPage(context)
        : Scaffold(
            backgroundColor: const Color(0xFF102339),
            appBar: AppBar(title: Text(widget.routine.title)),
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: _lockedCard(context, widget.routine),
                ),
              ),
            ),
          ),
  );

  Widget _playerPage(BuildContext context) {
    final routine = widget.routine;
    final selected = routine.videos[_selected];
    const background = Color(0xFF102339);
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        title: Text(routine.title),
        backgroundColor: background,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Playlist auf YouTube öffnen',
            icon: const Icon(Icons.open_in_new_rounded),
            onPressed: () => openExternalLink(
              context,
              'https://www.youtube.com/watch?v=${selected.id}&list=${routine.playlistId}',
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: LayoutBuilder(
              builder: (context, bounds) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ColoredBox(
                      color: Colors.black,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: bounds.maxHeight * .48,
                          ),
                          child: AspectRatio(
                            aspectRatio: 16 / 9,
                            child: YoutubeVideo(
                              key: ValueKey(selected.id),
                              videoId: selected.id,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(12, 14, 12, 20),
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                            child: Text(
                              'Video auswählen · ${routine.videos.length}',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                          for (final (index, video) in routine.videos.indexed)
                            ListTile(
                              selected: index == _selected,
                              selectedTileColor: routine.accent.withValues(
                                alpha: .12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              leading: Icon(
                                index == _selected
                                    ? Icons.play_circle_filled_rounded
                                    : Icons.play_circle_outline_rounded,
                                color: index == _selected
                                    ? routine.accent
                                    : rizeMutedText,
                              ),
                              title: Text(
                                video.title,
                                style: const TextStyle(color: Colors.white),
                              ),
                              trailing: Text(
                                video.duration,
                                style: const TextStyle(color: rizeMutedText),
                              ),
                              onTap: () => setState(() => _selected = index),
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
