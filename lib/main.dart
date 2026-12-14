import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

void main() {
  runApp(const DeblevateApp());
}

class DeblevateApp extends StatelessWidget {
  const DeblevateApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Deblevate',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF05020A),
        primaryColor: const Color(0xFF38BDF8),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF38BDF8),
          secondary: Color(0xFFFACC15),
          surface: Color(0xFF110C1D),
        ),
      ),
      home: const MainNavigation(),
    );
  }
}

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _selectedIndex = 0;

  final List<Widget> _pages = const [
    HomeTab(),
    CoursesTab(),
    NotesTab(),
    ProfileTab(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF05020A),
        elevation: 0,
        title: const Text(
          'DEBLEVATE',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            letterSpacing: 2,
            color: Color(0xFF38BDF8),
          ),
        ),
        centerTitle: true,
      ),
      body: _pages[_selectedIndex],
      bottomNavigationBar: NavigationBar(
        backgroundColor: const Color(0xFF110C1D),
        indicatorColor: const Color(0xFF38BDF8).withOpacity(0.2),
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) => setState(() => _selectedIndex = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_rounded), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.play_circle_fill_rounded), label: 'Courses'),
          NavigationDestination(icon: Icon(Icons.picture_as_pdf_rounded), label: 'PDF Notes'),
          NavigationDestination(icon: Icon(Icons.person_rounded), label: 'Profile'),
        ],
      ),
    );
  }
}

class HomeTab extends StatelessWidget {
  const HomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0F172A), Color(0xFF1E3A8A)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFF38BDF8).withOpacity(0.4)),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Welcome to Deblevate 🚀',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 8),
              Text(
                'Elevate your learning, master concepts, and crack your exams.',
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const Text('Quick Access', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        _buildSubjectCard('Biology', 'Botany & Zoology Lectures', Icons.biotech_rounded, Colors.greenAccent),
        _buildSubjectCard('Mathematics', 'Higher Math 1st & 2nd Paper', Icons.calculate_rounded, Colors.lightBlueAccent),
        _buildSubjectCard('English 2nd Paper', 'Grammar & Writing Hacks', Icons.menu_book_rounded, Colors.amberAccent),
      ],
    );
  }

  Widget _buildSubjectCard(String title, String subtitle, IconData icon, Color color) {
    return Card(
      color: const Color(0xFF110C1D),
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withOpacity(0.15),
          child: Icon(icon, color: color),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle, style: const TextStyle(color: Colors.white60)),
        trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: Colors.white54),
      ),
    );
  }
}

class CoursesTab extends StatelessWidget {
  const CoursesTab({super.key});

  final List> demoClasses = const [
    {
      'title': 'Demo Class 01 - High Quality Test',
      'subject': 'Biology • Lecture 1',
      'videoId': 'fq4N0hgOWzU', // এখানে তোমার YouTube ভিডিওর ID বসাবে
    },
    {
      'title': 'Demo Class 02 - Math Concept',
      'subject': 'Mathematics • Lecture 1',
      'videoId': 'I9cekw52YZc', // এখানে তোমার YouTube ভিডিওর ID বসাবে
    },
  ];

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: demoClasses.length,
      itemBuilder: (context, index) {
        final item = demoClasses[index];
        return Card(
          color: const Color(0xFF110C1D),
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: Color(0xFF1E3A8A),
              child: Icon(Icons.play_arrow_rounded, color: Color(0xFF38BDF8)),
            ),
            title: Text(item['title']!, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(item['subject']!, style: const TextStyle(color: Colors.white60)),
            trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white54),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => DeblevateVideoPlayerScreen(
                    title: item['title']!,
                    videoId: item['videoId']!,
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class DeblevateVideoPlayerScreen extends StatefulWidget {
  final String title;
  final String videoId;

  const DeblevateVideoPlayerScreen({
    super.key,
    required this.title,
    required this.videoId,
  });

  @override
  State<DeblevateVideoPlayerScreen> createState() => _DeblevateVideoPlayerScreenState();
}

class _DeblevateVideoPlayerScreenState extends State<DeblevateVideoPlayerScreen> {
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
      _playbackSpeed = 1.0; // প্রতি নতুন ভিডিওতে অটো 1x স্পিড রিসেট
    });

    try {
      final manifest = await _yt.videos.streamsClient.getManifest(widget.videoId);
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
      await _initializeStream(_streams.first); // ডিফল্ট সবচেয়ে হাই-কোয়ালিটি (720p)
    } catch (e) {
      setState(() {
        _error = 'ভিডিও লোড করতে সমস্যা হয়েছে: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _initializeStream(MuxedStreamInfo stream, {Duration? startAt}) async {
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
                  ? const Center(child: CircularProgressIndicator(color: Color(0xFF38BDF8)))
                  : _error != null
                      ? Center(child: Text(_error!, style: const TextStyle(color: Colors.redAccent)))
                      : GestureDetector(
                          onTap: () => setState(() => _showControls = !_showControls),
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
                    style: const TextStyle(color: Color(0xFF38BDF8), fontWeight: FontWeight.bold),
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
          // Top bar: Quality & Speed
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
          // Center: Circular 5s Skip + Play/Pause
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _circleControl(Icons.replay_5_rounded, () => _skip(-5)),
              const SizedBox(width: 24),
              _circleControl(
                isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                () => setState(() => isPlaying ? _controller!.pause() : _controller!.play()),
                size: 56,
              ),
              const SizedBox(width: 24),
              _circleControl(Icons.forward_5_rounded, () => _skip(5)),
            ],
          ),
          // Bottom: Progress bar & Fullscreen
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
                  _isFullScreen ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded,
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

class NotesTab extends StatelessWidget {
  const NotesTab({super.key});
  @override
  Widget build(BuildContext context) {
    return const Center(child: Text('Direct Download PDF Notes (Coming Next)', style: TextStyle(color: Colors.white70)));
  }
}

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});
  @override
  Widget build(BuildContext context) {
    return const Center(child: Text('Google Sign-In & Profile (Coming Next)', style: TextStyle(color: Colors.white70)));
  }
}
