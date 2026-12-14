import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

class DeblevateVideoPlayerScreen extends StatefulWidget {
  final String title;
  final String videoId;

  const DeblevateVideoPlayerScreen({
    super.key,
    required this.title,
    required this.videoId,
  });

  @override
  State<DeblevateVideoPlayerScreen> createState() =>
      _DeblevateVideoPlayerScreenState();
}

class _DeblevateVideoPlayerScreenState
    extends State<DeblevateVideoPlayerScreen> {
  late final YoutubePlayerController _controller;
  Timer? _progressTimer;
  double _currentSeconds = 0;
  double _totalSeconds = 0;
  double _playbackRate = 1.0;
  bool _isPlaying = false;
  bool _showOverlay = true;
  bool _isFullScreen = false;

  static const List<double> _rates = [0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    _controller = YoutubePlayerController(
      params: const YoutubePlayerParams(
        origin: 'https://www.youtube-nocookie.com',
        showControls: false,
        showFullscreenButton: false,
        strictRelatedVideos: true,
        enableCaption: false,
        playsInline: true,
      ),
    );

    _controller.loadVideoById(videoId: widget.videoId);
    _controller.setPlaybackRate(1.0);

    _controller.stream.listen((state) {
      if (!mounted) return;
      final playing = state.playerState == PlayerState.playing;
      setState(() {
        _isPlaying = playing;
        if (!playing) {
          _showOverlay = true;
        }
      });
    });

    _progressTimer =
        Timer.periodic(const Duration(milliseconds: 500), (_) async {
      if (!mounted) return;
      final pos = await _controller.currentTime;
      final dur = await _controller.duration;
      if (!mounted) return;
      setState(() {
        _currentSeconds = pos;
        _totalSeconds = dur;
      });
    });
  }

  Future<void> _seekBy(double offsetSeconds) async {
    final target = (_currentSeconds + offsetSeconds)
        .clamp(0.0, _totalSeconds > 0 ? _totalSeconds : double.infinity);
    await _controller.seekTo(seconds: target, allowSeekAhead: true);
    if (mounted) {
      setState(() => _currentSeconds = target);
    }
  }

  Future<void> _togglePlayPause() async {
    if (_isPlaying) {
      await _controller.pauseVideo();
    } else {
      await _controller.playVideo();
      if (mounted) setState(() => _showOverlay = false);
    }
  }

  Future<void> _cycleSpeed() async {
    final idx = _rates.indexOf(_playbackRate);
    final nextRate = _rates[(idx + 1) % _rates.length];
    await _controller.setPlaybackRate(nextRate);
    if (mounted) {
      setState(() => _playbackRate = nextRate);
    }
  }

  Future<void> _toggleOrientation() async {
    if (_isFullScreen) {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    } else {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
    if (mounted) {
      setState(() => _isFullScreen = !_isFullScreen);
    }
  }

  String _formatDuration(double seconds) {
    final total = seconds.isNaN || seconds < 0 ? 0 : seconds.floor();
    final hrs = total ~/ 3600;
    final mins = (total % 3600) ~/ 60;
    final secs = total % 60;
    if (hrs > 0) {
      return '${hrs.toString().padLeft(2, '0')}:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _progressTimer?.cancel();
    _controller.close();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final maxDur = _totalSeconds > 0 ? _totalSeconds : 1.0;
    final sliderVal = _currentSeconds.clamp(0.0, maxDur);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: YoutubePlayer(
                controller: _controller,
                aspectRatio: 16 / 9,
              ),
            ),
          ),
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => setState(() => _showOverlay = !_showOverlay),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              color: !_isPlaying
                  ? Colors.black.withValues(alpha: 0.78)
                  : (_showOverlay
                      ? Colors.black.withValues(alpha: 0.45)
                      : Colors.transparent),
              child: !_showOverlay && _isPlaying
                  ? const SizedBox.expand()
                  : SafeArea(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            child: Row(
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.arrow_back_rounded,
                                      color: Colors.white),
                                  onPressed: () => Navigator.pop(context),
                                ),
                                Expanded(
                                  child: Text(
                                    widget.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: _cycleSpeed,
                                  icon: const Icon(Icons.speed_rounded,
                                      color: Color(0xFF38BDF8), size: 18),
                                  label: Text(
                                    '${_playbackRate}x',
                                    style: const TextStyle(
                                      color: Color(0xFF38BDF8),
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _CircleControlBtn(
                                icon: Icons.replay_5_rounded,
                                onTap: () => _seekBy(-5),
                              ),
                              const SizedBox(width: 28),
                              _CircleControlBtn(
                                icon: _isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                size: 64,
                                iconSize: 36,
                                filled: true,
                                onTap: _togglePlayPause,
                              ),
                              const SizedBox(width: 28),
                              _CircleControlBtn(
                                icon: Icons.forward_5_rounded,
                                onTap: () => _seekBy(5),
                              ),
                            ],
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                            child: Row(
                              children: [
                                Text(
                                  '${_formatDuration(_currentSeconds)} / ${_formatDuration(_totalSeconds)}',
                                  style: const TextStyle(
                                      color: Colors.white, fontSize: 12),
                                ),
                                Expanded(
                                  child: Slider(
                                    value: sliderVal,
                                    min: 0,
                                    max: maxDur,
                                    activeColor: const Color(0xFF38BDF8),
                                    inactiveColor: Colors.white24,
                                    onChanged: (v) async {
                                      await _controller.seekTo(
                                          seconds: v, allowSeekAhead: true);
                                      if (mounted) {
                                        setState(() => _currentSeconds = v);
                                      }
                                    },
                                  ),
                                ),
                                IconButton(
                                  icon: Icon(
                                    _isFullScreen
                                        ? Icons.fullscreen_exit_rounded
                                        : Icons.fullscreen_rounded,
                                    color: Colors.white,
                                  ),
                                  onPressed: _toggleOrientation,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleControlBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final double iconSize;
  final bool filled;

  const _CircleControlBtn({
    required this.icon,
    required this.onTap,
    this.size = 48,
    this.iconSize = 26,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(size),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: filled
              ? const Color(0xFF38BDF8)
              : Colors.black.withValues(alpha: 0.55),
          border: Border.all(
            color: filled ? const Color(0xFF38BDF8) : Colors.white54,
            width: 1.5,
          ),
        ),
        child: Icon(
          icon,
          size: iconSize,
          color: filled ? Colors.black : Colors.white,
        ),
      ),
    );
  }
}
