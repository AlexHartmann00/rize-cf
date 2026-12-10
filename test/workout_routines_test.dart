import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rize/widgets/workout_routines.dart';
import 'package:rize/widgets/youtube_consent.dart';
import 'package:rize/youtube.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

void main() {
  for (final (routine, first, last) in [
    (WorkoutRoutine.warmUp, '3bLWCfHNXoE', 'CKVEBC52llg'),
    (WorkoutRoutine.coolDown, 'bSIVT9eu-qs', 'NZVv0Fd1de4'),
  ]) {
    testWidgets(
      '${routine.title} opens on demand and switches videos behind consent',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(360, 640);
        addTearDown(tester.view.reset);
        youtubeConsent.value = false;
        addTearDown(() => youtubeConsent.value = null);
        await tester.pumpWidget(
          MaterialApp(home: Scaffold(body: WorkoutRoutineCard(routine))),
        );
        expect(find.byType(YoutubeVideo), findsNothing);
        await tester.tap(find.text(routine.title));
        await tester.pumpAndSettle();

        final video = find.byType(YoutubeVideo);
        expect(tester.widget<YoutubeVideo>(video).videoId, first);
        expect(tester.getSize(video), const Size(360, 202.5));
        expect(find.byType(YoutubePlayer), findsNothing);
        expect(find.textContaining('Video einmal anzeigen'), findsOneWidget);
        expect(find.byTooltip('Playlist auf YouTube öffnen'), findsOneWidget);

        final lastTitle = find.text(routine.videos.last.title);
        await tester.scrollUntilVisible(
          lastTitle.hitTestable(),
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(lastTitle.hitTestable());
        await tester.pumpAndSettle();
        expect(tester.widget<YoutubeVideo>(video).videoId, last);
        expect(find.byType(YoutubePlayer), findsNothing);
        expect(tester.getTopLeft(video).dy, lessThan(100));
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byType(YoutubeVideo), findsNothing);
        expect(find.byType(WorkoutRoutineCard), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
