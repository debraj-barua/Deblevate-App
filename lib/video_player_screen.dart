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

  bool _isPlaying = false;
  bool _isPaused = false;
  bool _isReady = false;
  double _playbackSpeed = 1.0;
  bool _isFullScreen = false;
  double _currentSeconds = 0;
  double _totalSeconds = 0;

  @override
  void initState() {
    super.initState();
    _playbackSpeed = 1.0;

    _controller = YoutubePlayerController.fromVideoId(
      videoId: widget.videoId,
      autoPlay: true,
      params: const YoutubePlayerParams(
        origin: 'https://www.youtube-nocookie.com',
        showControls: false,
        showFullscreenButton: false,
        strictRelatedVideos: true,
        playsInline: true,
        enableCaption: true,
      ),
    );

    _playerSub = _controller.stream.listen((value) {
      if (!mounted) return;
      _syncPlayerState(value.playerState);
    });

    _progressTimer =
        Timer.periodic(const Duration(milliseconds: 500), (_) async {
      if (!mounted) return;
      _syncPlayerState(_controller.value.playerState);
      if (!_isReady) return;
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

  void _syncPlayerState(PlayerState state) {
    final playing = state == PlayerState.playing;
    final paused =
        state == PlayerState.paused || state == PlayerState.ended;
    final ready =
        state != PlayerState.unStarted && state != PlayerState.unknown;

    if (playing != _isPlaying || paused != _isPaused || ready != _isReady) {
      setState(() {
        _isPlaying = playing;
        _isPaused = paused;
        if (ready) _isReady = true;
      });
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
    }
  }

  Future<void> _changeSpeed(double speed) async {
    setState(() => _playbackSpeed = speed);
    await _controller.setPlaybackRate(speed);
  }

  Future<void> _togglePlayPause() async {
    if (_isPlaying) {
      setState(() {
        _isPlaying = false;
        _isPaused = true;
      });
      await _controller.pauseVideo();
    } else {
      setState(() {
        _isPlaying = true;
        _isPaused = false;
      });
      await _controller.playVideo();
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
      backgroundColor: const Color(0xFF05020A),
      appBar: _isFullScreen
          ? null
          : AppBar(
              backgroundColor: const Color(0xFF05020A),
              title: Text(widget.title, style: const TextStyle(fontSize: 16)),
            ),
      body: _isFullScreen
          ? Column(
              children: [
                Expanded(
                  child: Container(
                    color: Colors.black,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        AbsorbPointer(
                          child: YoutubePlayer(
                            controller: _controller,
                            aspectRatio: 16 / 9,
                          ),
                        ),
                        if (showPauseCover) _buildPausedCover(),
                      ],
                    ),
                  ),
                ),
                _buildControlDeck(compact: true),
              ],
            )
          : Column(
              children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Container(
                    color: Colors.black,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        AbsorbPointer(
                          child: YoutubePlayer(
                            controller: _controller,
                            aspectRatio: 16 / 9,
                          ),
                        ),
                        if (showPauseCover) _buildPausedCover(),
                      ],
                    ),
                  ),
                ),
                _buildControlDeck(compact: false),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Quality: Auto HD (up to 1080p)',
                        style: TextStyle(
                            color: Color(0xFF38BDF8),
                            fontWeight: FontWeight.bold),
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

  Widget _buildPausedCover() {
    return Positioned.fill(
      child: Container(
        color: Colors.black87,
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.pause_circle_outline_rounded,
                color: Color(0xFF38BDF8), size: 48),
            SizedBox(height: 8),
            Text(
              'Lecture Paused',
              style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 15),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildControlDeck({required bool compact}) {
    final maxSlider = _totalSeconds > 0 ? _totalSeconds : 1.0;
    final currentSlider = _currentSeconds.clamp(0.0, maxSlider);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: 12,
        vertical: compact ? 4 : 10,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFF110C1D),
        border: Border(
          bottom: BorderSide(color: Color(0x3338BDF8)),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text(
                _formatDuration(_currentSeconds),
                style: const TextStyle(color: Colors.white70, fontSize: 12),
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
                    onChanged: (val) => setState(() => _currentSeconds = val),
                    onChangeEnd: (val) =>
                        _controller.seekTo(seconds: val, allowSeekAhead: true),
                  ),
                ),
              ),
              Text(
                _formatDuration(_totalSeconds),
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              PopupMenuButton<double>(
                onSelected: _changeSpeed,
                itemBuilder: (_) => [0.75, 1.0, 1.25, 1.5, 2.0]
                    .map((s) => PopupMenuItem(value: s, child: Text('${s}x')))
                    .toList(),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1B2E),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Text(
                    '${_playbackSpeed}x',
                    style: const TextStyle(
                        color: Color(0xFF38BDF8),
                        fontWeight: FontWeight.bold,
                        fontSize: 13),
                  ),
                ),
              ),
              Row(
                children: [
                  _circleControl(Icons.replay_5_rounded, () => _skip(-5),
                      size: compact ? 38 : 44),
                  const SizedBox(width: 20),
                  _circleControl(
                    _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    _togglePlayPause,
                    size: compact ? 44 : 54,
                    filled: true,
                  ),
                  const SizedBox(width: 20),
                  _circleControl(Icons.forward_5_rounded, () => _skip(5),
                      size: compact ? 38 : 44),
                ],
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
        ],
      ),
    );
  }

  Widget _circleControl(
    IconData icon,
    VoidCallback onTap, {
    double size = 44,
    bool filled = false,
  }) {
    return Material(
      color: filled ? const Color(0xFF38BDF8) : const Color(0xFF1E1B2E),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: filled ? const Color(0xFF38BDF8) : Colors.white24,
            ),
          ),
          child: Icon(
            icon,
            color: filled ? Colors.black : Colors.white,
            size: size * 0.56,
          ),
        ),
      ),
    );
  }
}
