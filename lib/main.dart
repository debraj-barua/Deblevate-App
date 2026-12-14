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
        indicatorColor: const Color(0x3338BDF8),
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
            border: Border.all(color: const Color(0x6638BDF8)),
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
        _buildSubjectCard('Biology', 'Botany & Zoology Lectures', Icons.biotech_rounded, Colors.greenAccent, const Color(0x2669F0AE)),
        _buildSubjectCard('Mathematics', 'Higher Math 1st & 2nd Paper', Icons.calculate_rounded, Colors.lightBlueAccent, const Color(0x2640C4FF)),
        _buildSubjectCard('English 2nd Paper', 'Grammar & Writing Hacks', Icons.menu_book_rounded, Colors.amberAccent, const Color(0x26FFD740)),
      ],
    );
  }

  Widget _buildSubjectCard(String title, String subtitle, IconData icon, Color color, Color bgColor) {
    return Card(
      color: const Color(0xFF110C1D),
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: bgColor,
          child: Icon(icon, color: color),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle, style: const TextStyle(color: Colors.white60)),
        trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: Colors.white54),
      ),
    );
  }
}

class LessonItem {
  final String title;
  final String subject;
  final String videoId;

  const LessonItem({
    required this.title,
    required this.subject,
    required this.videoId,
  });
}

class CoursesTab extends StatelessWidget {
  const CoursesTab({super.key});

  static const List<LessonItem> demoClasses = [
    LessonItem(
      title: 'Demo Class 01 - High Quality Test',
      subject: 'Biology • Lecture 1',
      videoId: 'fq4N0hgOWzU',
    ),
    LessonItem(
      title: 'Demo Class 02 - Math Concept',
      subject: 'Mathematics • Lecture 1',
      videoId: 'I9cekw52YZc',
    ),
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
            title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(item.subject, style: const TextStyle(color: Colors.white60)),
            trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white54),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => DeblevateVideoPlayerScreen(
                    title: item.title,
                    videoId: item.videoId,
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
      _playbackSpeed = 1.0;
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
      await _initializeStream(_streams.first);
    } catch (e) {
