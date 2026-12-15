import 'dart:math' as math;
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

class SubjectArtBadge extends StatelessWidget {
  final String subjectKey;
  final IconData icon;
  final Color color;
  final double size;

  const SubjectArtBadge({
    super.key,
    required this.subjectKey,
    required this.icon,
    required this.color,
    this.size = 58,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _SubjectArtPainter(subjectKey: subjectKey, color: color),
        child: Center(
          child: Container(
            padding: EdgeInsets.all(size * 0.14),
            decoration: BoxDecoration(
              color: const Color(0xCC090414),
              shape: BoxShape.circle,
              border: Border.all(color: color.withValues(alpha: 0.7), width: 1.3),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.35),
                  blurRadius: 10,
                ),
              ],
            ),
            child: Icon(icon, color: color, size: size * 0.42),
          ),
        ),
      ),
    );
  }
}

class _SubjectArtPainter extends CustomPainter {
  final String subjectKey;
  final Color color;

  _SubjectArtPainter({required this.subjectKey, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.46;

    final bgPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: 0.28),
          color.withValues(alpha: 0.05),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, bgPaint);

    final strokePaint = Paint()
      ..color = color.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final dotPaint = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..style = PaintingStyle.fill;

    final key = subjectKey.toLowerCase();

    if (key.contains('phys')) {
      for (int i = 0; i < 3; i++) {
        canvas.save();
        canvas.translate(center.dx, center.dy);
        canvas.rotate(i * math.pi / 3);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset.zero,
            width: size.width * 0.92,
            height: size.height * 0.36,
          ),
          strokePaint,
        );
        canvas.restore();
      }
      canvas.drawCircle(
        Offset(center.dx + radius * 0.82, center.dy - radius * 0.25),
        2.5,
        dotPaint,
      );
    } else if (key.contains('chem')) {
      final path = Path();
      for (int i = 0; i < 6; i++) {
        final angle = (math.pi / 3) * i;
        final x = center.dx + radius * 0.84 * math.cos(angle);
        final y = center.dy + radius * 0.84 * math.sin(angle);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
        canvas.drawCircle(Offset(x, y), 2.2, dotPaint);
      }
      path.close();
      canvas.drawPath(path, strokePaint);
    } else if (key.contains('math')) {
      canvas.drawRect(
        Rect.fromCenter(
          center: center,
          width: size.width * 0.72,
          height: size.height * 0.72,
        ),
        strokePaint,
      );
      canvas.drawCircle(center, radius * 0.78, strokePaint);
      canvas.drawLine(
        Offset(center.dx - radius * 0.75, center.dy + radius * 0.75),
        Offset(center.dx + radius * 0.75, center.dy - radius * 0.75),
        dotPaint..strokeWidth = 1.1,
      );
    } else if (key.contains('bio')) {
      final helix1 = Path();
      final helix2 = Path();
      for (double t = -1.0; t <= 1.0; t += 0.1) {
        final x = center.dx + t * radius * 0.82;
        final y1 = center.dy + math.sin(t * math.pi * 1.4) * radius * 0.55;
        final y2 = center.dy - math.sin(t * math.pi * 1.4) * radius * 0.55;
        if (t == -1.0) {
          helix1.moveTo(x, y1);
          helix2.moveTo(x, y2);
        } else {
          helix1.lineTo(x, y1);
          helix2.lineTo(x, y2);
        }
      }
      canvas.drawPath(helix1, strokePaint);
      canvas.drawPath(helix2, strokePaint);
    } else if (key.contains('ict')) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: center,
            width: size.width * 0.76,
            height: size.height * 0.76,
          ),
          const Radius.circular(8),
        ),
        strokePaint,
      );
      for (final offset in [-radius * 0.35, 0.0, radius * 0.35]) {
        canvas.drawLine(
          Offset(center.dx + offset, center.dy - radius * 0.76),
          Offset(center.dx + offset, center.dy - radius * 0.96),
          strokePaint,
        );
        canvas.drawLine(
          Offset(center.dx + offset, center.dy + radius * 0.76),
          Offset(center.dx + offset, center.dy + radius * 0.96),
          strokePaint,
        );
      }
    } else {
      canvas.drawCircle(center, radius * 0.85, strokePaint);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius * 0.62),
        -math.pi * 0.75,
        math.pi * 1.5,
        false,
        strokePaint,
      );
      canvas.drawCircle(
        Offset(center.dx + radius * 0.65, center.dy - radius * 0.65),
        2.5,
        dotPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SubjectArtPainter oldDelegate) {
    return oldDelegate.subjectKey != subjectKey || oldDelegate.color != color;
  }
}

class HomeTab extends StatelessWidget {
  final User user;
  final DynamicMap profile;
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
                    fontSize: 15),
              ),
              const SizedBox(height: 10),
              const Text(
                '"তোমার স্বপ্নগুলো আকাশ ছোঁয়ার অপেক্ষায়, শুধু সঠিক দিকনির্দেশনা আর কঠোর পরিশ্রমের প্রয়োজন।"',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    height: 1.5),
              ),
              const SizedBox(height: 10),
              const Text(
                'BEST OF LUCK FOR HSC!',
                style: TextStyle(
                    color: Color(0xFFC084FC),
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.5,
                    fontSize: 13),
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
        const SizedBox(height: 22),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Explore Subjects',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0x2200C988),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0x5500C988)),
              ),
              child: Text(
                '${allCourses.length} Premium Courses',
                style: const TextStyle(
                    color: Color(0xFF00C988),
                    fontSize: 11,
                    fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        GridView.builder(
          itemCount: subjectCategories.length,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 14,
            crossAxisSpacing: 14,
            childAspectRatio: 1.15,
          ),
          itemBuilder: (context, index) {
            final cat = subjectCategories[index];
            final subCourses =
                allCourses.where((c) => c.subject == cat.key).toList();
            final count = subCourses.length;
            int totalClasses = 0;
            for (final c in subCourses) {
              totalClasses += c.playableModules.length;
            }

            return InkWell(
              onTap: () => onSelectSubject(cat.key),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      cat.color.withValues(alpha: 0.22),
                      const Color(0xFF12091E),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: cat.color.withValues(alpha: 0.55)),
                  boxShadow: [
                    BoxShadow(
                      color: cat.color.withValues(alpha: 0.16),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SubjectArtBadge(
                          subjectKey: cat.key,
                          icon: cat.icon,
                          color: cat.color,
                          size: 56,
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.black45,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: cat.color.withValues(alpha: 0.3)),
                          ),
                          child: Text(
                            '$count ${count == 1 ? 'Course' : 'Courses'}',
                            style: TextStyle(
                              color: cat.color,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cat.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15.5,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '$totalClasses Classes',
                              style: const TextStyle(
                                  color: Colors.white60, fontSize: 11.5),
                            ),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 16,
                              color: cat.color,
                            ),
                          ],
                        ),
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
              const SizedBox(height: 10),
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading:
                    const Icon(Icons.send_rounded, color: Color(0xFF0EA5E9)),
                title: const Text('Telegram: @deblevate_admin_bot'),
                onTap: () => openExternalUrl('https://t.me/deblevate_admin_bot'),
              ),
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.play_circle_filled_rounded,
                    color: Colors.redAccent),
                title: const Text('YouTube: Deblevate'),
                onTap: () => openExternalUrl(
                    'https://www.youtube.com/@debraj_barua-2006'),
              ),
              const ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.phone_rounded, color: Color(0xFF00C988)),
                title: Text('Support Line: 01985334948'),
              ),
              const SizedBox(height: 6),
              const Text(
                'Copyright © 2026 Deblevate Dream Edtech • Engineered by Deblevate Lab™',
                style: TextStyle(color: Colors.white54, fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class CoursesTab extends StatelessWidget {
  final User user;
  final DynamicMap profile;
  final String selectedSubject;
  final int totalMembers;
  final ValueChanged<String> onSubjectChanged;

  const CoursesTab({
    super.key,
    required this.user,
    required this.profile,
    required this.selectedSubject,
    required this.totalMembers,
    required this.onSubjectChanged,
  });

  @override
  Widget build(BuildContext context) {
    final activeCat = subjectCategories.firstWhere(
      (c) => c.key == selectedSubject,
      orElse: () => subjectCategories.first,
    );
    final filtered =
        allCourses.where((c) => c.subject == selectedSubject).toList();

    return Column(
      children: [
        SizedBox(
          height: 62,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            itemCount: subjectCategories.length,
            itemBuilder: (context, index) {
              final cat = subjectCategories[index];
              final isSelected = cat.key == selectedSubject;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: InkWell(
                  onTap: () => onSubjectChanged(cat.key),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? cat.color.withValues(alpha: 0.25)
                          : const Color(0xFF12091E),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSelected ? cat.color : Colors.white12,
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SubjectArtBadge(
                          subjectKey: cat.key,
                          icon: cat.icon,
                          color: cat.color,
                          size: 28,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          cat.label,
                          style: TextStyle(
                            color: isSelected ? Colors.white : Colors.white70,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(14),
            itemCount: filtered.length,
            itemBuilder: (context, index) {
              final course = filtered[index];
              final moduleCount = course.playableModules.length;

              return Card(
                color: const Color(0xFF12091E),
                margin: const EdgeInsets.only(bottom: 14),
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: Color(0x339333EA)),
                ),
                child: InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => DeblevateStudioPlayerScreen(
                          course: course,
                          user: user,
                          profile: profile,
                        ),
                      ),
                    );
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Stack(
                        children: [
                          AspectRatio(
                            aspectRatio: 16 / 9,
                            child: Image.network(
                              'https://img.youtube.com/vi/${course.thumbnailId}/hqdefault.jpg',
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                color: Colors.black,
                                child: const Center(
                                  child: Icon(Icons.play_circle_fill_rounded,
                                      size: 48, color: Color(0xFF00C988)),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 10,
                            right: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.black87,
                                borderRadius: BorderRadius.circular(8),
                                border:
                                    Border.all(color: const Color(0xFF06B6D4)),
                              ),
                              child: Text(
                                '👥 $totalMembers Members',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 10,
                            left: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: activeCat.color,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                activeCat.label.toUpperCase(),
                                style: TextStyle(
                                  color: (activeCat.key == 'chemistry' ||
                                          activeCat.key == 'biology')
                                      ? Colors.black
                                      : Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(course.title,
                                      style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold)),
                                  const SizedBox(height: 4),
                                  Text('$moduleCount Classes & Materials',
                                      style: const TextStyle(
                                          color: Color(0xFF00C988),
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                            const Icon(Icons.play_circle_fill_rounded,
                                color: Color(0xFF00C988), size: 34),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class NotesTab extends StatefulWidget {
  const NotesTab({super.key});

  @override
  State<NotesTab> createState() => _NotesTabState();
}

class _NotesTabState extends State<NotesTab> {
  String _selectedSubject = 'all';
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    final List<StringMap> pdfList = [];
    for (final course in allCourses) {
      if (_selectedSubject != 'all' && course.subject != _selectedSubject) {
        continue;
      }
      for (final mod in course.playableModules) {
        if (mod.sheetUrl.trim().isEmpty) continue;
        if (_searchQuery.isNotEmpty &&
            !mod.title.toLowerCase().contains(_searchQuery) &&
            !course.title.toLowerCase().contains(_searchQuery)) {
          continue;
        }
        pdfList.add({
          'title': mod.title,
          'course': course.title,
          'url': mod.sheetUrl,
        });
      }
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
          child: TextField(
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Search chapter or lecture sheet...',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              isDense: true,
              filled: true,
              fillColor: const Color(0xFF12091E),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none),
            ),
            onChanged: (val) =>
                setState(() => _searchQuery = val.trim().toLowerCase()),
          ),
        ),
        SizedBox(
          height: 46,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: const Text('All'),
                  selected: _selectedSubject == 'all',
                  selectedColor: const Color(0xFF00C988),
                  labelStyle: TextStyle(
                    color: _selectedSubject == 'all'
                        ? Colors.black
                        : Colors.white70,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                  onSelected: (_) => setState(() => _selectedSubject = 'all'),
                ),
              ),
              ...subjectCategories.map((cat) {
                final selected = _selectedSubject == cat.key;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(cat.label),
                    selected: selected,
                    selectedColor: cat.color,
                    labelStyle: TextStyle(
                      color: selected ? Colors.black : Colors.white70,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                    onSelected: (_) =>
                        setState(() => _selectedSubject = cat.key),
                  ),
                );
              }),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(14),
            itemCount: pdfList.length,
            itemBuilder: (context, index) {
              final item = pdfList[index];
              final url = item['url']!;
              final isFolder = url.contains('/folders/');

              return Card(
                color: const Color(0xFF12091E),
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isFolder
                        ? const Color(0x33FBBF24)
                        : const Color(0x33EF4444),
                    child: Icon(
                      isFolder
                          ? Icons.folder_rounded
                          : Icons.picture_as_pdf_rounded,
                      color: isFolder
                          ? const Color(0xFFFBBF24)
                          : Colors.redAccent,
                    ),
                  ),
                  title: Text(item['title']!,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 13)),
                  subtitle: Text(item['course']!,
                      style:
                          const TextStyle(color: Colors.white54, fontSize: 11)),
                  trailing: ElevatedButton.icon(
                    onPressed: () =>
                        downloadPdfDirectly(context, item['title']!, url),
                    icon: Icon(
                        isFolder
                            ? Icons.open_in_new_rounded
                            : Icons.download_rounded,
                        size: 16),
                    label: Text(isFolder ? 'Folder' : 'PDF',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 12)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF00C988),
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class ProfileTab extends StatelessWidget {
  final User user;
  final DynamicMap profile;

  const ProfileTab({super.key, required this.user, required this.profile});

  @override
  Widget build(BuildContext context) {
    final name = (profile['name'] ?? user.displayName ?? 'Student').toString();
    final batch = (profile['batch'] ?? 'HSC 2026').toString();
    final classLevel = (profile['classLevel'] ?? '').toString();
    final phone = (profile['phonePersonal'] ?? '').toString();
    final inst = (profile['institution'] ?? '').toString();
    final isAdmin = isSystemAdminEmail(user.email);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF12091E),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0x559333EA)),
          ),
          child: Column(
            children: [
              CircleAvatar(
                radius: 36,
                backgroundColor: const Color(0xFF1E1035),
                backgroundImage:
                    user.photoURL != null ? NetworkImage(user.photoURL!) : null,
                child: user.photoURL == null
                    ? const Icon(Icons.person_rounded,
                        size: 36, color: Color(0xFF00C988))
                    : null,
              ),
              const SizedBox(height: 12),
              Text(name,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(user.email ?? '',
                  style: const TextStyle(color: Colors.white60, fontSize: 12)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  Chip(
                    label: Text(batch,
                        style: const TextStyle(
                            fontSize: 11, fontWeight: FontWeight.bold)),
                    backgroundColor: const Color(0x3300C988),
                  ),
                  if (classLevel.isNotEmpty)
                    Chip(
                      label: Text(classLevel,
                          style: const TextStyle(
                              fontSize: 11, fontWeight: FontWeight.bold)),
                      backgroundColor: const Color(0x33C084FC),
                    ),
                ],
              ),
              if (inst.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(inst,
                    textAlign: TextAlign.center,
                    style:
                        const TextStyle(color: Colors.white70, fontSize: 13)),
              ],
              if (phone.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text('📞 $phone',
                    style: const TextStyle(
                        color: Color(0xFF00C988), fontSize: 13)),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ProfileEditorScreen(
                                user: user, existingProfile: profile),
                          ),
                        );
                      },
                      icon: const Icon(Icons.edit_rounded, size: 18),
                      label: const Text('Edit Profile',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFC084FC),
                        foregroundColor: Colors.black,
                      ),
                    ),
                  ),
                  if (isAdmin) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const AdminProfilesLogScreen()),
                          );
                        },
                        icon: const Icon(Icons.admin_panel_settings_rounded,
                            size: 18),
                        label: const Text('Admin Log',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFBBF24),
                          foregroundColor: Colors.black,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ListTile(
          tileColor: const Color(0xFF12091E),
          shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(14))),
          leading:
              const Icon(Icons.system_update_rounded, color: Color(0xFF00C988)),
          title: const Text('Check for App Update',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          subtitle: const Text(
              'Download and install the latest Deblevate version.',
              style: TextStyle(color: Colors.white60, fontSize: 12)),
          onTap: () => AppUpdater.checkForUpdate(context, silent: false),
        ),
        if (isAdmin) ...[
          const SizedBox(height: 12),
          ListTile(
            tileColor: const Color(0xFF12091E),
            shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(14))),
            leading:
                const Icon(Icons.publish_rounded, color: Color(0xFFFBBF24)),
            title: const Text('Publish Update Link (Admin)',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: Color(0xFFFBBF24))),
            subtitle: const Text(
                'Push an update notification & APK link to all students.',
                style: TextStyle(color: Colors.white60, fontSize: 12)),
            onTap: () => AppUpdater.showAdminPublishDialog(context),
          ),
        ],
      ],
    );
  }
}

class AdminProfilesLogScreen extends StatelessWidget {
  const AdminProfilesLogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final db = FirebaseDatabase.instanceFor(
      app: Firebase.app(),
      databaseURL: rtdbUrl,
    );

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF05020A),
        title: const Text('SYSTEM PROFILES LOG',
            style: TextStyle(color: Color(0xFFFBBF24), fontSize: 16)),
      ),
      body: StreamBuilder<DatabaseEvent>(
        stream: db.ref('users_metadata').onValue,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(
                child: CircularProgressIndicator(color: Color(0xFF00C988)));
          }
          final raw = snap.data?.snapshot.value;
          final List<DynamicMap> profiles = [];
          if (raw is Map) {
            raw.forEach((_, val) {
              if (val is Map && val['profile'] is Map) {
                profiles.add(Map<String, dynamic>.from(val['profile']));
              }
            });
          }

          if (profiles.isEmpty) {
            return const Center(child: Text('No student profiles found.'));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(14),
            itemCount: profiles.length,
            itemBuilder: (context, index) {
              final p = profiles[index];
              return Card(
                color: const Color(0xFF12091E),
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  title: Text(
                    '${p['name'] ?? 'N/A'} (${p['batch'] ?? ''})',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFC084FC)),
                  ),
                  subtitle: Text(
                    '${p['classLevel'] ?? ''} • ${p['institution'] ?? ''}\n📞 ${p['phonePersonal'] ?? ''} • ${p['email'] ?? ''}',
                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
// === END OF TABS.DART ===
