import 'package:flutter/material.dart';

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
  @override
  Widget build(BuildContext context) {
    return const Center(child: Text('Courses & YouTube Playlists (Coming Next)', style: TextStyle(color: Colors.white70)));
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
