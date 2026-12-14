import 'package:flutter/material.dart';
import 'tabs.dart';
import 'video_player_screen.dart';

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

class CoursesTab extends StatefulWidget {
  const CoursesTab({super.key});

  @override
  State<CoursesTab> createState() => _CoursesTabState();
}

class _CoursesTabState extends State<CoursesTab> {
  final TextEditingController _urlController = TextEditingController();

  static const List<LessonItem> demoClasses = [
    LessonItem(
      title: 'Demo Class 01 - Flutter Official',
      subject: 'Biology • Lecture 1',
      videoId: 'fq4N0hgOWzU',
    ),
    LessonItem(
      title: 'Demo Class 02 - HD Stream Test',
      subject: 'Mathematics • Lecture 1',
      videoId: 'dQw4w9WgXcQ',
    ),
  ];

  String _extractVideoId(String input) {
    final trimmed = input.trim();
    if (trimmed.length == 11 && !trimmed.contains('/') && !trimmed.contains('.')) {
      return trimmed;
    }
    final uri = Uri.tryParse(trimmed);
    if (uri != null) {
      if (uri.host.contains('youtu.be') && uri.pathSegments.isNotEmpty) {
        return uri.pathSegments.first;
      }
      if (uri.queryParameters.containsKey('v')) {
        return uri.queryParameters['v']!;
      }
      if (uri.pathSegments.length >= 2 &&
          (uri.pathSegments.first == 'shorts' ||
              uri.pathSegments.first == 'live' ||
              uri.pathSegments.first == 'embed')) {
        return uri.pathSegments[1];
      }
    }
    return trimmed;
  }

  void _playCustomUrl() {
    final raw = _urlController.text.trim();
    if (raw.isEmpty) return;
    final id = _extractVideoId(raw);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DeblevateVideoPlayerScreen(
          title: 'Custom Lecture ($id)',
          videoId: id,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF110C1D),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0x4D38BDF8)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Test Any YouTube Video',
                style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF38BDF8)),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _urlController,
                      style: const TextStyle(fontSize: 13),
                      decoration: InputDecoration(
                        hintText: 'Paste YouTube URL or Video ID...',
                        hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
                        isDense: true,
                        filled: true,
                        fillColor: const Color(0xFF05020A),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _playCustomUrl,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF38BDF8),
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Play', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const Text('Course Lectures', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        ...demoClasses.map((item) => Card(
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
            )),
      ],
    );
  }
}
