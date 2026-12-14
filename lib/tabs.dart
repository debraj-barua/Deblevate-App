import 'package:flutter/material.dart';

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

class NotesTab extends StatelessWidget {
  const NotesTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Text('Direct Download PDF Notes (Coming Next)', style: TextStyle(color: Colors.white70)),
    );
  }
}

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Text('Google Sign-In & Profile (Coming Next)', style: TextStyle(color: Colors.white70)),
    );
  }
}
