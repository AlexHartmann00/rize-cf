import 'dart:async';

import 'package:flutter/material.dart';
import 'package:rize/helpers/screen_awake_service.dart';
import 'package:rize/helpers/video_preferences.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import 'package:rize/widgets/youtube_consent.dart';

class YoutubeVideo extends StatelessWidget {
  const YoutubeVideo({super.key, required this.videoId});
  final String videoId;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool?>(
    valueListenable: youtubeConsent,
    builder: (context, allowed, _) => allowed == true
        ? _YoutubePlayer(key: ValueKey(videoId), videoId: videoId)
        : _SingleVideoConsent(key: ValueKey(videoId), videoId: videoId),
  );
}

class _SingleVideoConsent extends StatefulWidget {
  const _SingleVideoConsent({super.key, required this.videoId});
  final String videoId;
  @override
  State<_SingleVideoConsent> createState() => _SingleVideoConsentState();
}

class _SingleVideoConsentState extends State<_SingleVideoConsent> {
  bool _allowed = false;
  @override
  Widget build(BuildContext context) => _allowed
      ? _YoutubePlayer(videoId: widget.videoId)
      : Padding(
          padding: const EdgeInsets.all(12),
          child: Center(
            child: FilledButton(
              onPressed: () => setState(() => _allowed = true),
              child: const Text(
                'Video einmal anzeigen und YouTube-Cookies akzeptieren',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        );
}

class _YoutubePlayer extends StatefulWidget {
  final String videoId; // e.g. "dQw4w9WgXcQ"
  const _YoutubePlayer({super.key, required this.videoId});

  @override
  State<_YoutubePlayer> createState() => _YoutubeVideoState();
}

class _YoutubeVideoState extends State<_YoutubePlayer>
    with WidgetsBindingObserver {
  late final YoutubePlayerController _controller;
  late final StreamSubscription<YoutubePlayerValue> _playerSubscription;
  final ScreenAwakeHandle _screenAwake = ScreenAwakeHandle();
  bool _appIsActive = true;

  @override
  void initState() {
    super.initState();
    _controller = YoutubePlayerController.fromVideoId(
      videoId: widget.videoId,
      autoPlay: videoAutoplay.value,
      params: const YoutubePlayerParams(
        showFullscreenButton: true,
        mute: false,
        playsInline: true,
        interfaceLanguage: 'de',
      ),
    );
    videoAutoplay.addListener(_onAutoplayChanged);
    _playerSubscription = _controller.stream.listen(_handlePlayerValue);
    WidgetsBinding.instance.addObserver(this);
  }

  void _onAutoplayChanged() {
    if (!videoAutoplay.value) unawaited(_controller.pauseVideo());
  }

  void _handlePlayerValue(YoutubePlayerValue value) {
    final bool isPlaying =
        value.playerState == PlayerState.playing ||
        value.playerState == PlayerState.buffering;
    unawaited(_screenAwake.setActive(_appIsActive && isPlaying));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appIsActive = state == AppLifecycleState.resumed;
    _handlePlayerValue(_controller.value);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    videoAutoplay.removeListener(_onAutoplayChanged);
    _playerSubscription.cancel();
    _screenAwake.dispose();
    _controller.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return YoutubePlayer(controller: _controller, aspectRatio: 16 / 9);
  }
}
