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
  StreamSubscription<YoutubePlayerValue>? _playerSub;
  Timer? _progressTimer;
  Timer? _autoHideTimer;

  bool _isPlaying = false;
  bool _isPaused = false;
  bool _isReady = false;
  double _playbackSpeed = 1.0;
  bool _showControls = true;
  bool _isFullScreen = false;
  double _currentSeconds = 0;
  double _totalSeconds = 0;

  @override
  void initState() {
    super.initState();
    _playbackSpeed = 1.0;

    _controller = YoutubePlayerController(
      params: const YoutubePlayerParams(
        origin: 'https://www.youtube-nocookie.com',
        showControls: false,
        showFullscreenButton: false,
        strictRelatedVideos: true,
        playsInline: true,
        enableCaption: true,
      ),
    );

    _controller.loadVideoById(videoId: widget.videoId);

    _playerSub = _controller.stream.listen((value) {
      if (!mounted) return;
      final playing = value.playerState == PlayerState.playing;
      final paused = value.playerState == PlayerState.paused ||
          value.playerState == PlayerState.ended;
      final ready = value.playerState != PlayerState.unStarted &&
          value.playerState != PlayerState.unknown;
      setState(() {
        _isPlaying = playing;
        _isPaused = paused;
        if (ready) _isReady = true;
        if (playing) {
          _showControls = false;
          _autoHideTimer?.cancel();
        } else if (paused) {
          _showControls = true;
          _autoHideTimer?.cancel();
        }
      });
    });

    _progressTimer =
        Timer.periodic(const Duration(milliseconds: 500), (_) async {
      if (!mounted || !_isReady) return;
      final pos = await _controller.currentTime;
      final dur = await _controller.duration;
      if (mounted) {
        setState(() {
          _currentSeconds = pos;
          _totalSeconds = dur;
        });
      }
    });
  }

  void _startAutoHideTimer() {
    _autoHideTimer?.cancel();
    _autoHideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && _isPlaying) {
        setState(() => _showControls = false);
      }
    });
  }

  void _onTapPlayer() {
    setState(() {
      _showControls = !_showControls;
    });
    if (_showControls && _isPlaying) {
      _startAutoHideTimer();
    } else {
      _autoHideTimer?.cancel();
    }
  }

  Future<void> _skip(int seconds) async {
    final current = await _controller.currentTime;
    double target = current + seconds;
    if (target < 0) target = 0;
    if (_totalSeconds > 0 && target > _totalSeconds) target = _totalSeconds;

    await _controller.seekTo(seconds: target, allowSeekAhead: true);
    if (mounted) {
      setState(() => _currentSeconds = target);
      if (_isPlaying) _startAutoHideTimer();
    }
  }

  Future<void> _changeSpeed(double speed) async {
    setState(() => _playbackSpeed = speed);
    await _controller.setPlaybackRate(speed);
    if (_isPlaying) _startAutoHideTimer();
  }

  Future<void> _togglePlayPause() async {
    if (_isPlaying) {
      await _controller.pauseVideo();
    } else {
      await _controller.playVideo();
      if (mounted) {
        setState(() => _showControls = false);
      }
    }
  }

  void _toggleFullScreen() {
    setState(() => _isFullScreen = !_isFullScreen);
    if (_isFullScreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    }
    if (_isPlaying) _startAutoHideTimer();
  }

  String _formatDuration(double seconds) {
    final d = Duration(seconds: seconds.round());
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (d.inHours > 0) {
      return '${d.inHours}:$mins:$secs';
    }
    return '$mins:$secs';
  }

  @override
  void dispose() {
    _autoHideTimer?.cancel();
    _progressTimer?.cancel();
    _playerSub?.cancel();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _controller.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showPauseCover = _isReady && _isPaused;

    return Scaffold(
      appBar: _isFullScreen
          ? null
          : AppBar(
              backgroundColor: const Color(0xFF05020A),
              title: Text(widget.title, style: const TextStyle(fontSize: 16)),
            ),
      body: Column(
        children: [
          AspectRatio(
            aspectRatio: _isFullScreen
                ? MediaQuery.of(context).size.aspectRatio
                : 16 / 9,
            child: Container(
              color: Colors.black,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  IgnorePointer(
                    child: YoutubePlayer(
                      controller: _controller,
                      aspectRatio: 16 / 9,
                    ),
                  ),
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _onTapPlayer,
                      child: (_showControls || showPauseCover)
                          ? _buildControlsOverlay(showPauseCover)
                          : const SizedBox.expand(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (!_isFullScreen)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Quality: Auto HD (up to 1080p)',
                    style: TextStyle(
                        color: Color(0xFF38BDF8), fontWeight: FontWeight.bold),
                  ),
                  Text(
                    'Speed: ${_playbackSpeed}x',
                    style: const TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildControlsOverlay(bool isPausedCover) {
    final maxSlider = _totalSeconds > 0 ? _totalSeconds : 1.0;
    final currentSlider = _currentSeconds.clamp(0.0, maxSlider);

    return Container(
      color: isPausedCover ? Colors.black87 : Colors.transparent,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            decoration: isPausedCover
                ? null
                : const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.black54, Colors.transparent],
                    ),
                  ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                PopupMenuButton<double>(
                  icon: const Icon(Icons.speed_rounded, color: Colors.white),
                  tooltip: 'Playback Speed',
                  onSelected: _changeSpeed,
                  itemBuilder: (_) => [0.75, 1.0, 1.25, 1.5, 2.0]
                      .map((s) => PopupMenuItem(value: s, child: Text('${s}x')))
                      .toList(),
                ),
              ],
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _circleControl(Icons.replay_5_rounded, () => _skip(-5)),
              const SizedBox(width: 24),
              _circleControl(
                _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                _togglePlayPause,
                size: 56,
              ),
              const SizedBox(width: 24),
              _circleControl(Icons.forward_5_rounded, () => _skip(5)),
            ],
          ),
          Container(
            padding: const EdgeInsets.only(left: 12, right: 4, bottom: 4),
            decoration: isPausedCover
                ? null
                : const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [Colors.black54, Colors.transparent],
                    ),
                  ),
            child: Row(
              children: [
                Text(
                  '${_formatDuration(_currentSeconds)} / ${_formatDuration(_totalSeconds)}',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      thumbShape:
                          const RoundSliderThumbShape(enabledThumbRadius: 6),
                      trackHeight: 3,
                    ),
                    child: Slider(
                      value: currentSlider,
                      min: 0,
                      max: maxSlider,
                      activeColor: const Color(0xFF38BDF8),
                      inactiveColor: Colors.white24,
                      onChanged: (val) {
                        _autoHideTimer?.cancel();
                        setState(() => _currentSeconds = val);
                      },
                      onChangeEnd: (val) {
                        _controller.seekTo(seconds: val, allowSeekAhead: true);
                        if (_isPlaying) _startAutoHideTimer();
                      },
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(
                    _isFullScreen
                        ? Icons.fullscreen_exit_rounded
                        : Icons.fullscreen_rounded,
                    color: Colors.white,
                  ),
                  onPressed: _toggleFullScreen,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _circleControl(IconData icon, VoidCallback onTap, {double size = 44}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(50),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.black54,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white30),
        ),
        child: Icon(icon, color: Colors.white, size: size * 0.55),
      ),
    );
  }
}
