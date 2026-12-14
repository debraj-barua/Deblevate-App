import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'course_data.dart';
import 'main.dart';
import 'video_player_screen.dart';
import 'updater.dart';

typedef StringMap = Map<String, String>;
typedef DynamicMap = Map<String, dynamic>;

class HomeTab extends StatelessWidget {
  final User user;
  final Map<String, dynamic> profile;
  final ValueChanged<String> onSelectSubject;
  final VoidCallback onOpenNotes;

  const HomeTab({
    super.key,
    required this.user,
    required this.profile,
    required this.onSelectSubject,
    required this.onOpenNotes,
  });

  @override
  Widget build(BuildContext context) {
    final studentName =
        (profile['name'] ?? user.displayName ?? 'Student').toString();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF1E1035), Color(0xFF0A0514)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0x66C084FC)),
          ),
          child: Column(
            children: [
              Text(
                'স্বাগতম, $studentName',
                style: const TextStyle(
                  color: Color(0xFF00C988),
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                '"তোমার স্বপ্নগুলো আকাশ ছোঁয়ার অপেক্ষায়, শুধু সঠিক দিকনির্দেশনা আর কঠোর পরিশ্রমের প্রয়োজন।"',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'BEST OF LUCK FOR HSC!',
                style: TextStyle(
                  color: Color(0xFFC084FC),
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => onSelectSubject('physics'),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('All Courses',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF00C988),
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onOpenNotes,
                      icon: const Icon(Icons.picture_as_pdf_rounded,
                          color: Color(0xFFFBBF24)),
                      label: const Text('All PDF Sheets',
                          style: TextStyle(
                              color: Color(0xFFFBBF24),
                              fontWeight: FontWeight.bold)),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0x80FBBF24)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Subjects (33 Premium Courses)',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        GridView.builder(
          itemCount: subjectCategories.length,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.55,
          ),
          itemBuilder: (context, index) {
            final cat = subjectCategories[index];
            final count =
                allCourses.where((c) => c.subject == cat.key).length;
            return InkWell(
              onTap: () => onSelectSubject(cat.key),
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF12091E),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: cat.color.withValues(alpha: 0.45)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Icon(cat.icon, color: cat.color, size: 28),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(cat.label,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 15)),
                        Text('$count Courses',
                            style: const TextStyle(
                                color: Colors.white60, fontSize: 12)),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF12091E),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Support & Official Channels',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: Color(0xFF00C988))),
              const SizedBox(height: 10
