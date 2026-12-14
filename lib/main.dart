import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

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
  final YoutubeExplode _yt = YoutubeExplode();
  VideoPlayerController? _controller;
  List<MuxedStreamInfo> _streams = [];
  MuxedStreamInfo? _selectedStream;
  bool _isLoading = true;
  String? _error;
  bool _showControls = true;
  double _playbackSpeed = 1.0;
  bool _isFullScreen = false;

  @override
  void initState() {
    super.initState();
    _loadVideo();
  }

  Future<void> _loadVideo() async {
    setState(() {
      _isLoading = true;
      _error = null;
      _playbackSpeed = 1.0;
    });

    try {
      final manifest =
          await _yt.videos.streamsClient.getManifest(widget.videoId);
      final muxed = manifest.muxed.toList()
        ..sort((a, b) => b.bitrate.compareTo(a.bitrate));

      if (muxed.isEmpty) {
        setState(() {
          _error = 'কোনো ভিডিও স্ট্রিম পাওয়া যায়নি।';
          _isLoading = false;
        });
        return;
      }

      _streams = muxed;
      await _initializeStream(_streams.first);
    } catch (e) {
      setState(() {
        _error = 'ভিডিও লোড করতে সমস্যা হয়েছে: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _initializeStream(MuxedStreamInfo stream,
      {Duration? startAt}) async {
    final oldController = _controller;
    final newController = VideoPlayerController.networkUrl(stream.url);
    await newController.initialize();
    await newController.setPlaybackSpeed(_playbackSpeed);
    if (startAt != null) {
      await newController.seekTo(startAt);
    }
    await newController.play();

    if (mounted) {
      setState(() {
        _selectedStream = stream;
        _controller = newController;
        _isLoading = false;
      });
    }
    await oldController?.dispose();
  }

  void _skip(int seconds) {
    if (_controller == null) return;
    final current = _controller!.value.position;
    final target = current + Duration(seconds: seconds);
    _controller!.seekTo(target < Duration.zero ? Duration.zero : target);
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

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _controller?.dispose();
    _yt.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
              child: _isLoading
                  ? const Center(
                      child:
                          CircularProgressIndicator(color: Color(0xFF38BDF8)))
                  : _error != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(_error!,
                                style:
                                    const TextStyle(color: Colors.redAccent)),
                          ),
                        )
                      : GestureDetector(
                          onTap: () =>
                              setState(() => _showControls = !_showControls),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              VideoPlayer(_controller!),
                              if (_showControls) _buildControlsOverlay(),
                            ],
                          ),
                        ),
            ),
          ),
          if (!_isFullScreen)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Quality: ${_selectedStream?.qualityLabel ?? "Auto"}',
                    style: const TextStyle(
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

  Widget _buildControlsOverlay() {
    final isPlaying = _controller!.value.isPlaying;
    return Container(
      color: Colors.black45,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              PopupMenuButton<MuxedStreamInfo>(
                icon: const Icon(Icons.hd_rounded, color: Colors.white),
                tooltip: 'Quality',
                onSelected: (stream) async {
                  final pos = _controller!.value.position;
                  setState(() => _isLoading = true);
                  await _initializeStream(stream, startAt: pos);
                },
                itemBuilder: (_) => _streams
                    .map((s) => PopupMenuItem(
                          value: s,
                          child: Text(s.qualityLabel),
                        ))
                    .toList(),
              ),
              PopupMenuButton<double>(
                icon: const Icon(Icons.speed_rounded, color: Colors.white),
                tooltip: 'Speed',
                onSelected: (speed) {
                  setState(() => _playbackSpeed = speed);
                  _controller?.setPlaybackSpeed(speed);
                },
                itemBuilder: (_) => [0.75, 1.0, 1.25, 1.5, 2.0]
                    .map((s) => PopupMenuItem(value: s, child: Text('${s}x')))
                    .toList(),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _circleControl(Icons.replay_5_rounded, () => _skip(-5)),
              const SizedBox(width: 24),
              _circleControl(
                isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                () => setState(() =>
                    isPlaying ? _controller!.pause() : _controller!.play()),
                size: 56,
              ),
              const SizedBox(width: 24),
              _circleControl(Icons.forward_5_rounded, () => _skip(5)),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: VideoProgressIndicator(
                    _controller!,
                    allowScrubbing: true,
                    colors: const VideoProgressColors(
                      playedColor: Color(0xFF38BDF8),
                      bufferedColor: Colors.white38,
                      backgroundColor: Colors.white12,
                    ),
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
// END OF VIDEO PLAYER
