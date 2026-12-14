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

  bool _isPlaying = false;
  bool _userPaused = false;
  bool _isReady = false;
  double _playbackSpeed = 1.0;
  bool _isFullScreen = false;
  double _currentSeconds = 0;
  double _totalSeconds = 0;
  double _lastPolledSeconds = -1;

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

    _controller.loadVideoById(videoId: widget.videoId.trim());

    _progressTimer =
        Timer.periodic(const Duration(milliseconds: 500), (_) async {
      if (!mounted) return;
      try {
        final pos = await _controller.currentTime;
        final dur = await _controller.duration;
        if (!mounted) return;

        final advancing = pos > _lastPolledSeconds + 0.05;
        _lastPolledSeconds = pos;

        setState(() {
          if (dur > 0) _isReady = true;
          _currentSeconds = pos;
          _totalSeconds = dur;
          if (!_userPaused && advancing) {
            _isPlaying = true;
          }
        });
      } catch (_) {}
    });
  }

  Future<void> _skip(int seconds) async {
    double target = _currentSeconds + seconds;
    if (target < 0) target = 0;
    if (_totalSeconds > 0 && target > _totalSeconds) target = _totalSeconds;

    _lastPolledSeconds = target;
    setState(() => _currentSeconds = target);
    await _controller.seekTo(seconds: target, allowSeekAhead: true);
    if (_userPaused) {
      await _controller.pauseVideo();
    }
  }

  Future<void> _changeSpeed(double speed) async {
    setState(() => _playbackSpeed = speed);
    await _controller.setPlaybackRate(speed);
  }

  Future<void> _togglePlayPause() async {
    if (_isPlaying) {
      setState(() {
        _userPaused = true;
        _isPlaying = false;
      });
      await _controller.pauseVideo();
    } else {
      setState(() {
        _userPaused = false;
        _isPlaying = true;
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
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _controller.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showPauseCover = _isReady && _userPaused;

    return Scaffold(
      backgroundColor: const Color(0xFF05020A),
      appBar: _isFullScreen
          ? null
          : AppBar(
              backgroundColor: const Color(0xFF05020A),
              title: Text(widget.title, style: const TextStyle(fontSize: 16)),
            ),
      body: Column(
        children: [
          Flexible(
            fit: _isFullScreen ? FlexFit.tight : FlexFit.loose,
            child: Container(
              width: double.infinity,
              color: Colors.black,
              alignment: Alignment.center,
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: _buildVideoBox(showPauseCover),
              ),
            ),
          ),
          _buildControlDeck(compact: _isFullScreen),
          if (!_isFullScreen)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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

  Widget _buildVideoBox(bool showPauseCover) {
    return GestureDetector(
      onTap: _togglePlayPause,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AbsorbPointer(
            child: YoutubePlayer(
              controller: _controller,
              aspectRatio: 16 / 9,
            ),
          ),
          if (showPauseCover)
            Positioned.fill(
              child: Container(
                color: Colors.black87,
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.play_circle_fill_rounded,
                        color: Color(0xFF38BDF8), size: 54),
                    SizedBox(height: 8),
                    Text(
                      'Lecture Paused (Tap to Resume)',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14),
                    ),
                  ],
                ),
              ),
            ),
        ],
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
                    onChangeEnd: (val) async {
                      _lastPolledSeconds = val;
                      await _controller.seekTo(
                          seconds: val, allowSeekAhead: true);
                      if (_userPaused) {
                        await _controller.pauseVideo();
                      }
                    },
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
                itemBuilder: (_) => [0.75, 1.0, 1.25, 1.5, 1.75, 2.0]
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
