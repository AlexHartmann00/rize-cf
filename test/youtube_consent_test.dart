import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rize/widgets/youtube_consent.dart';
import 'package:rize/youtube.dart';
import 'package:rize/helpers/video_preferences.dart';
import 'package:rize/pages/settings_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await loadYoutubeConsent();
    await loadVideoPreferences();
  });

  for (final consent in [true, false]) {
    testWidgets(
      'autoplay persists independently of YouTube consent: $consent',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'youtubeAlwaysAllowed.v1': consent,
        });
        await loadYoutubeConsent();
        await loadVideoPreferences();
        expect(videoAutoplay.value, isTrue);
        await tester.pumpWidget(const MaterialApp(home: SettingsPage()));
        await tester.ensureVisible(find.text('Videos automatisch abspielen'));
        await tester.tap(find.text('Videos automatisch abspielen'));
        await tester.pumpAndSettle();
        expect(videoAutoplay.value, isFalse);
        expect(youtubeConsent.value, consent);
        videoAutoplay.value = true;
        await loadVideoPreferences();
        expect(videoAutoplay.value, isFalse);
        await loadYoutubeConsent();
        expect(youtubeConsent.value, consent);
        await tester.tap(find.text('Videos automatisch abspielen'));
        await tester.pumpAndSettle();
        expect(videoAutoplay.value, isTrue);
        expect(youtubeConsent.value, consent);
      },
    );
  }

  testWidgets(
    'disabled autoplay still requires consent before loading videos',
    (tester) async {
      await setVideoAutoplay(false);
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: YoutubeVideo(videoId: 'test')),
        ),
      );
      expect(find.textContaining('Video einmal anzeigen'), findsOneWidget);
      expect(find.byType(YoutubePlayer), findsNothing);
      expect(youtubeConsent.value, isNull);
    },
  );

  testWidgets('consent survives restart and can be withdrawn in settings', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await loadYoutubeConsent();
    expect(youtubeConsent.value, isNull);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: YoutubeConsentDialog())),
    );
    await tester.tap(find.text('Immer erlauben'));
    await tester.pumpAndSettle();
    youtubeConsent.value = null;
    await loadYoutubeConsent();
    expect(youtubeConsent.value, isTrue);

    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));
    await tester.ensureVisible(find.text('YouTube-Videos'));
    await tester.tap(find.text('YouTube-Videos'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Nur einzeln freigeben'));
    await tester.tap(find.text('Nur einzeln freigeben'));
    await tester.pumpAndSettle();
    youtubeConsent.value = null;
    await loadYoutubeConsent();
    expect(youtubeConsent.value, isFalse);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              YoutubeVideo(videoId: 'first'),
              YoutubeVideo(videoId: 'second'),
            ],
          ),
        ),
      ),
    );
    expect(find.textContaining('Video einmal anzeigen'), findsNWidgets(2));
    expect(find.byType(YoutubePlayer), findsNothing);
  });
}
