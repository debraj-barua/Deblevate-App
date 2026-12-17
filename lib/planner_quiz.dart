import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:http/http.dart' as http;
import 'course_data.dart';
import 'main.dart';

typedef DynamicMap = Map<String, dynamic>;

const String _geminiApiKey = String.fromEnvironment('GEMINI_API_KEY');
const String _aiProxyUrl = String.fromEnvironment('AI_QUIZ_PROXY_URL');

class McqQuestion {
  final String question;
  final List<String> options;
  final int correctIndex;
  final String explanation;

  const McqQuestion({
    required this.question,
    required this.options,
    required this.correctIndex,
    this.explanation = '',
  });

  factory McqQuestion.fromJson(Map<String, dynamic> json) {
    final rawOpts = json['options'];
    final opts = rawOpts is List
        ? rawOpts.map((e) => e.toString()).toList()
        : <String>['Option A', 'Option B', 'Option C', 'Option D'];
    final idx = int.tryParse((json['correctIndex'] ?? 0).toString()) ?? 0;
    return McqQuestion(
      question: (json['question'] ?? '').toString(),
      options: opts.length >= 2 ? opts : ['Option A', 'Option B'],
      correctIndex: idx.clamp(0, (opts.length - 1).clamp(0, 10)),
      explanation: (json['explanation'] ?? '').toString(),
    );
  }
}

class _ChapterItem {
  final String id;
  final String subject;
  final String title;
  final String slideTopic;

  const _ChapterItem({
    required this.id,
    required this.subject,
    required this.title,
    required this.slideTopic,
  });
}

List<_ChapterItem> _buildChapterItems() {
  final List<_ChapterItem> items = [];
  for (int cIdx = 0; cIdx < allCourses.length; cIdx++) {
    final course = allCourses[cIdx];
    final mods = course.playableModules;
    if (mods.isEmpty) {
      final safeId = '${course.subject}_${cIdx}_${course.title}'
          .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      items.add(_ChapterItem(
        id: safeId,
        subject: course.subject,
        title: course.title,
        slideTopic: course.title,
      ));
    } else {
      for (int mIdx = 0; mIdx < mods.length; mIdx++) {
        final mod = mods[mIdx];
        final safeId = '${course.subject}_${cIdx}_${mIdx}'
            .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
        items.add(_ChapterItem(
          id: safeId,
          subject: course.subject,
          title: mod.title,
          slideTopic: '${course.title} - ${mod.title}',
        ));
      }
    }
  }
  return items;
}

List<McqQuestion> _fallbackSampleMcqs(String topic) {
  return [
    McqQuestion(
      question: '$topic — মূল তাত্ত্বিক ধারণা কোনটির সাথে সর্বাধিক সম্পর্কিত?',
      options: [
        'মৌলিক সূত্র ও গাণিতিক প্রয়োগ',
        'শুধুমাত্র ঐতিহাসিক সাল-তারিখ',
        'অপ্রাসঙ্গিক সংজ্ঞা',
        'কোনোটিই নয়',
      ],
      correctIndex: 0,
      explanation: 'ক্লাস ও স্লাইডের মূল সূত্র ও প্রয়োগ বোঝাই এই অধ্যায়ের ভিত্তি।',
    ),
    McqQuestion(
      question: '$topic অধ্যায়ের স্লাইড অনুশীলনে কোন বিষয়টি সবচেয়ে বেশি জরুরি?',
      options: [
        'না বুঝে মুখস্থ করা',
        'ধাপে ধাপে সমস্যা সমাধান ও পর্যালোচনা',
        'অনুশীলন বাদ দেওয়া',
        'শুধু শেষ পৃষ্ঠা দেখা',
      ],
      correctIndex: 1,
      explanation: 'নিয়মিত অনুশীলন ও বিশ্লেষণ করলে MCQ-তে নির্ভুলতা বাড়ে।',
    ),
    McqQuestion(
      question: 'পরীক্ষায় $topic থেকে আসা বিশ্লেষণমূলক প্রশ্ন দ্রুত সমাধানের সেরা উপায় কী?',
      options: [
        'প্রশ্ন না পড়ে উত্তর দেওয়া',
        'একক ও শর্তগুলো যাচাই করে সমাধান করা',
        'সব অপশন এড়িয়ে যাওয়া',
        'অনুমানের ওপর ছেড়ে দেওয়া',
      ],
      correctIndex: 1,
      explanation: 'শর্ত ও একক যাচাই করলে ভুল অপশন সহজে বাদ দেওয়া যায়।',
    ),
  ];
}

class PlannerQuizHubScreen extends StatefulWidget {
  final User user;
  final DynamicMap profile;

  const PlannerQuizHubScreen({
    super.key,
    required this.user,
    required this.profile,
  });

  @override
  State<PlannerQuizHubScreen> createState() => _PlannerQuizHubScreenState();
}

class _PlannerQuizHubScreenState extends State<PlannerQuizHubScreen> {
  String _filterSubject = 'all';
  late final List<_ChapterItem> _allChapters;

  @override
  void initState() {
    super.initState();
    _allChapters = _buildChapterItems();
  }

  FirebaseDatabase get _db => FirebaseDatabase.instanceFor(
        app: Firebase.app(),
        databaseURL: rtdbUrl,
      );

  Future<void> _syncLeaderboard({
    required int completedCount,
    required int quizScoreSum,
  }) async {
    final name =
        (widget.profile['name'] ?? widget.user.displayName ?? 'Student')
            .toString();
    final batch = (widget.profile['batch'] ?? 'HSC 2026').toString();
    final totalScore = quizScoreSum + (completedCount * 15);

    await _db.ref('leaderboard/${widget.user.uid}').set({
      'uid': widget.user.uid,
      'name': name,
      'batch': batch,
      'completedChapters': completedCount,
      'quizPoints': quizScoreSum,
      'totalScore': totalScore,
      'updatedAt': ServerValue.timestamp,
    });
  }

  Future<void> _toggleChapterDone(
    _ChapterItem item,
    Map<String, dynamic> currentPlanner,
    int currentQuizPoints,
  ) async {
    final existing = currentPlanner[item.id] is Map
        ? Map<String, dynamic>.from(currentPlanner[item.id])
        : <String, dynamic>{};
    final nextDone = !(existing['completed'] == true);
    existing['title'] = item.title;
    existing['subject'] = item.subject;
    existing['completed'] = nextDone;
    existing['updatedAt'] = ServerValue.timestamp;

    await _db
        .ref('users_metadata/${widget.user.uid}/planner/${item.id}')
        .set(existing);

    int doneCount = 0;
    currentPlanner.forEach((k, v) {
      if (k == item.id) {
        if (nextDone) doneCount++;
      } else if (v is Map && v['completed'] == true) {
        doneCount++;
      }
    });

    await _syncLeaderboard(
      completedCount: doneCount,
      quizScoreSum: currentQuizPoints,
    );
  }

  Future<void> _pickTargetDate(
    BuildContext context,
    _ChapterItem item,
    Map<String, dynamic> currentPlanner,
  ) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 3)),
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked == null) return;

    final existing = currentPlanner[item.id] is Map
        ? Map<String, dynamic>.from(currentPlanner[item.id])
        : <String, dynamic>{};
    existing['title'] = item.title;
    existing['subject'] = item.subject;
    existing['targetDate'] =
        '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';

    await _db
        .ref('users_metadata/${widget.user.uid}/planner/${item.id}')
        .set(existing);
  }

  @override
  Widget build(BuildContext context) {
    final visibleChapters = _filterSubject == 'all'
        ? _allChapters
        : _allChapters.where((c) => c.subject == _filterSubject).toList();

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: const Color(0xFF05020A),
          title: const Text(
            'PLANNER • MOCK TEST • LEADERBOARD',
            style: TextStyle(
                color: Color(0xFF00C988),
                fontSize: 13.5,
                fontWeight: FontWeight.w800),
          ),
          bottom: const TabBar(
            indicatorColor: Color(0xFF00C988),
            labelColor: Color(0xFF00C988),
            unselectedLabelColor: Colors.white60,
            tabs: [
              Tab(icon: Icon(Icons.event_available_rounded), text: 'Planner'),
              Tab(icon: Icon(Icons.quiz_rounded), text: 'MCQ & AI'),
              Tab(icon: Icon(Icons.leaderboard_rounded), text: 'Leaderboard'),
            ],
          ),
        ),
        body: StreamBuilder<DatabaseEvent>(
          stream: _db.ref('users_metadata/${widget.user.uid}').onValue,
          builder: (context, userSnap) {
            final rawUser = userSnap.data?.snapshot.value;
            final mapUser =
                rawUser is Map ? Map<String, dynamic>.from(rawUser) : {};
            final plannerMap = mapUser['planner'] is Map
                ? Map<String, dynamic>.from(mapUser['planner'])
                : <String, dynamic>{};
            final resultsMap = mapUser['mcq_results'] is Map
                ? Map<String, dynamic>.from(mapUser['mcq_results'])
                : <String, dynamic>{};

            int completedCount = 0;
            plannerMap.forEach((_, v) {
              if (v is Map && v['completed'] == true) completedCount++;
            });

            int quizScoreSum = 0;
            resultsMap.forEach((_, v) {
              if (v is Map) {
                quizScoreSum +=
                    int.tryParse((v['points'] ?? v['score'] ?? 0).toString()) ??
                        0;
              }
            });

            final totalScore = quizScoreSum + (completedCount * 15);

            return TabBarView(
              children: [
                _buildPlannerTab(
                  context,
                  visibleChapters,
                  plannerMap,
                  completedCount,
                  totalScore,
                  quizScoreSum,
                ),
                _buildQuizAiTab(
                  context,
                  visibleChapters,
                  completedCount,
                  quizScoreSum,
                ),
                _buildLeaderboardTab(),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildPlannerTab(
    BuildContext context,
    List<_ChapterItem> chapters,
    Map<String, dynamic> plannerMap,
    int completedCount,
    int totalScore,
    int quizScoreSum,
  ) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF1E1035), Color(0xFF0A0514)],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0x6600C988)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _statBox('Total Score', '$totalScore', const Color(0xFF00C988)),
              _statBox('Done Chapters', '$completedCount',
                  const Color(0xFFC084FC)),
              _statBox(
                  'Quiz Points', '$quizScoreSum', const Color(0xFFFBBF24)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _buildSubjectFilterBar(),
        const SizedBox(height: 10),
        ...chapters.take(40).map((item) {
          final entry = plannerMap[item.id] is Map
              ? Map<String, dynamic>.from(plannerMap[item.id])
              : <String, dynamic>{};
          final isDone = entry['completed'] == true;
          final targetDate = (entry['targetDate'] ?? '').toString();

          return Card(
            color: const Color(0xFF12091E),
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: isDone
                    ? const Color(0x8800C988)
                    : Colors.white12,
              ),
            ),
            child: ListTile(
              leading: Checkbox(
                value: isDone,
                activeColor: const Color(0xFF00C988),
                checkColor: Colors.black,
                onChanged: (_) => _toggleChapterDone(
                  item,
                  plannerMap,
                  quizScoreSum,
                ),
              ),
              title: Text(
                item.title,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13.5,
                  decoration: isDone ? TextDecoration.lineThrough : null,
                ),
              ),
              subtitle: Text(
                targetDate.isEmpty
                    ? '${item.subject.toUpperCase()} • Target: Not set'
                    : '${item.subject.toUpperCase()} • Target: $targetDate',
                style: TextStyle(
                  fontSize: 11.5,
                  color: targetDate.isEmpty
                      ? Colors.white54
                      : const Color(0xFF06B6D4),
                ),
              ),
              trailing: IconButton(
                icon: const Icon(Icons.calendar_month_rounded,
                    color: Color(0xFFFBBF24)),
                tooltip: 'Set Target Date',
                onPressed: () => _pickTargetDate(context, item, plannerMap),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildQuizAiTab(
    BuildContext context,
    List<_ChapterItem> chapters,
    int completedCount,
    int quizScoreSum,
  ) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        _buildSubjectFilterBar(),
        const SizedBox(height: 12),
        const Text(
          'Slide / Class MCQ Mock Test & AI Question Generator',
          style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: Colors.white),
        ),
        const SizedBox(height: 4),
        const Text(
          'যেকোনো চ্যাপ্টার/স্লাইড সিলেক্ট করে Mock Test দাও বা AI দিয়ে নতুন প্রশ্ন জেনারেট করো।',
          style: TextStyle(color: Colors.white60, fontSize: 12),
        ),
        const SizedBox(height: 12),
        ...chapters.take(35).map((item) {
          return Card(
            color: const Color(0xFF12091E),
            margin: const EdgeInsets.only(bottom: 10),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 13.5),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Slide/Class Topic: ${item.slideTopic}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white54, fontSize: 11.5),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => MockTestScreen(
                                  user: widget.user,
                                  profile: widget.profile,
                                  chapterId: item.id,
                                  topicTitle: item.slideTopic,
                                  completedChapters: completedCount,
                                  currentQuizPoints: quizScoreSum,
                                  useAiQuestions: false,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.play_arrow_rounded, size: 18),
                          label: const Text('Start Mock',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 12)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF00C988),
                            foregroundColor: Colors.black,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => MockTestScreen(
                                  user: widget.user,
                                  profile: widget.profile,
                                  chapterId: item.id,
                                  topicTitle: item.slideTopic,
                                  completedChapters: completedCount,
                                  currentQuizPoints: quizScoreSum,
                                  useAiQuestions: true,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.auto_awesome_rounded,
                              size: 17, color: Color(0xFFC084FC)),
                          label: const Text('AI Quiz',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  color: Color(0xFFC084FC))),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Color(0x88C084FC)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildLeaderboardTab() {
    return StreamBuilder<DatabaseEvent>(
      stream: _db.ref('leaderboard').onValue,
      builder: (context, snap) {
        final raw = snap.data?.snapshot.value;
        final List<DynamicMap> board = [];
        if (raw is Map) {
          raw.forEach((_, v) {
            if (v is Map) {
              board.add(Map<String, dynamic>.from(v));
            }
          });
        }
        board.sort((a, b) {
          final sa = int.tryParse((a['totalScore'] ?? 0).toString()) ?? 0;
          final sb = int.tryParse((b['totalScore'] ?? 0).toString()) ?? 0;
          return sb.compareTo(sa);
        });

        if (board.isEmpty) {
          return const Center(
            child: Text(
              'No leaderboard scores yet. Complete chapters or take a mock test!',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white60),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(14),
          itemCount: board.length,
          itemBuilder: (context, idx) {
            final row = board[idx];
            final isMe = row['uid'] == widget.user.uid;
            final score = row['totalScore'] ?? 0;
            final done = row['completedChapters'] ?? 0;

            return Card(
              color: isMe
                  ? const Color(0xFF1E1035)
                  : const Color(0xFF12091E),
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: isMe
                      ? const Color(0xFF00C988)
                      : Colors.white12,
                ),
              ),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: idx == 0
                      ? const Color(0xFFFBBF24)
                      : idx == 1
                          ? const Color(0xFFCBD5E1)
                          : idx == 2
                              ? const Color(0xFFD97706)
                              : const Color(0x3300C988),
                  child: Text(
                    '#${idx + 1}',
                    style: const TextStyle(
                        color: Colors.black,
                        fontWeight: FontWeight.w900,
                        fontSize: 12),
                  ),
                ),
                title: Text(
                  '${row['name'] ?? 'Student'} ${isMe ? '(You)' : ''}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  '${row['batch'] ?? ''} • $done Chapters Done',
                  style: const TextStyle(color: Colors.white60, fontSize: 11.5),
                ),
                trailing: Text(
                  '$score pts',
                  style: const TextStyle(
                    color: Color(0xFF00C988),
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSubjectFilterBar() {
    return SizedBox(
      height: 42,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: const Text('All'),
              selected: _filterSubject == 'all',
              selectedColor: const Color(0xFF00C988),
              onSelected: (_) => setState(() => _filterSubject = 'all'),
            ),
          ),
          ...subjectCategories.map((cat) {
            final active = _filterSubject == cat.key;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(cat.label),
                selected: active,
                selectedColor: cat.color,
                onSelected: (_) => setState(() => _filterSubject = cat.key),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _statBox(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
              color: color, fontSize: 20, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 2),
        Text(label,
            style: const TextStyle(color: Colors.white70, fontSize: 11)),
      ],
    );
  }
}

class MockTestScreen extends StatefulWidget {
  final User user;
  final DynamicMap profile;
  final String chapterId;
  final String topicTitle;
  final int completedChapters;
  final int currentQuizPoints;
  final bool useAiQuestions;

  const MockTestScreen({
    super.key,
    required this.user,
    required this.profile,
    required this.chapterId,
    required this.topicTitle,
    required this.completedChapters,
    required this.currentQuizPoints,
    required this.useAiQuestions,
  });

  @override
  State<MockTestScreen> createState() => _MockTestScreenState();
}

class _MockTestScreenState extends State<MockTestScreen> {
  final TextEditingController _slideNotesCtrl = TextEditingController();
  List<McqQuestion> _questions = [];
  Map<int, int> _selectedAnswers = {};
  bool _loading = true;
  bool _submitted = false;
  int _earnedPoints = 0;

  @override
  void initState() {
    super.initState();
    _loadQuestions();
  }

  @override
  void dispose() {
    _slideNotesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadQuestions({String extraNotes = ''}) async {
    setState(() {
      _loading = true;
      _submitted = false;
      _selectedAnswers = {};
    });

    if (!widget.useAiQuestions && extraNotes.trim().isEmpty) {
      setState(() {
        _questions = _fallbackSampleMcqs(widget.topicTitle);
        _loading = false;
      });
      return;
    }

    try {
      List<McqQuestion>? aiList;
      if (_aiProxyUrl.isNotEmpty) {
        final res = await http.post(
          Uri.parse(_aiProxyUrl),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'topic': widget.topicTitle,
            'notes': extraNotes.trim(),
            'count': 4,
          }),
        );
        if (res.statusCode == 200) {
          aiList = _parseMcqResponse(res.body);
        }
      } else if (_geminiApiKey.isNotEmpty) {
        final prompt =
            'Generate 4 HSC level multiple choice questions in Bengali for topic "${widget.topicTitle}". '
            '${extraNotes.trim().isNotEmpty ? "Slide/Class notes: ${extraNotes.trim()}. " : ""}'
            'Return ONLY valid JSON array with objects: {"question": "...", "options": ["...", "...", "...", "..."], "correctIndex": 0, "explanation": "..."}';

        final res = await http.post(
          Uri.parse(
              'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=$_geminiApiKey'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'contents': [
              {
                'parts': [
                  {'text': prompt}
                ]
              }
            ]
          }),
        );
        if (res.statusCode == 200) {
          final decoded = jsonDecode(res.body);
          final text = decoded['candidates']?[0]?['content']?['parts']?[0]
                  ?['text']
              ?.toString();
          if (text != null) {
            aiList = _parseMcqResponse(text);
          }
        }
      }

      if (mounted) {
        setState(() {
          _questions = (aiList != null && aiList.isNotEmpty)
              ? aiList
              : _fallbackSampleMcqs(widget.topicTitle);
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _questions = _fallbackSampleMcqs(widget.topicTitle);
          _loading = false;
        });
      }
    }
  }

  List<McqQuestion> _parseMcqResponse(String rawText) {
    final cleaned = rawText
        .replaceAll('```json', '')
        .replaceAll('```', '')
        .trim();
    final start = cleaned.indexOf('[');
    final end = cleaned.lastIndexOf(']');
    if (start == -1 || end == -1 || end <= start) return [];
    final jsonPart = cleaned.substring(start, end + 1);
    final list = jsonDecode(jsonPart);
    if (list is! List) return [];
    return list
        .whereType()
        .map((e) => McqQuestion.fromJson(Map<String, dynamic>.from(e)))
        .where((q) => q.question.isNotEmpty)
        .toList();
  }

  Future<void> _submitTest() async {
    int correct = 0;
    for (int i = 0; i < _questions.length; i++) {
      if (_selectedAnswers[i] == _questions[i].correctIndex) {
        correct++;
      }
    }
    final points = correct * 10;

    final db = FirebaseDatabase.instanceFor(
      app: Firebase.app(),
      databaseURL: rtdbUrl,
    );

    await db
        .ref('users_metadata/${widget.user.uid}/mcq_results')
        .push()
        .set({
      'chapterId': widget.chapterId,
      'topic': widget.topicTitle,
      'correct': correct,
      'total': _questions.length,
      'points': points,
      'submittedAt': ServerValue.timestamp,
    });

    final newQuizPoints = widget.currentQuizPoints + points;
    final name =
        (widget.profile['name'] ?? widget.user.displayName ?? 'Student')
            .toString();
    final batch = (widget.profile['batch'] ?? 'HSC 2026').toString();

    await db.ref('leaderboard/${widget.user.uid}').set({
      'uid': widget.user.uid,
      'name': name,
      'batch': batch,
      'completedChapters': widget.completedChapters,
      'quizPoints': newQuizPoints,
      'totalScore': newQuizPoints + (widget.completedChapters * 15),
      'updatedAt': ServerValue.timestamp,
    });

    if (mounted) {
      setState(() {
        _earnedPoints = points;
        _submitted = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF05020A),
        title: Text(
          widget.topicTitle,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF00C988)))
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF12091E),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0x55C084FC)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Class / Slide Notes for AI Questions (Optional)',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12.5,
                            color: Color(0xFFC084FC)),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _slideNotesCtrl,
                        maxLines: 2,
                        style: const TextStyle(fontSize: 12.5),
                        decoration: const InputDecoration(
                          hintText:
                              'স্লাইড বা ক্লাসের কোনো পয়েন্ট/টপিক পেস্ট করলে AI সেখান থেকেও প্রশ্ন বানাবে...',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: ElevatedButton.icon(
                          onPressed: () =>
                              _loadQuestions(extraNotes: _slideNotesCtrl.text),
                          icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                          label: const Text('Generate AI Questions',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 12)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFC084FC),
                            foregroundColor: Colors.black,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (_submitted)
                  Container(
                    padding: const EdgeInsets.all(14),
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: const Color(0x2200C988),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFF00C988)),
                    ),
                    child: Text(
                      '🎉 Mock Test Submitted! Earned +$_earnedPoints points and updated your Leaderboard score.',
                      style: const TextStyle(
                          color: Color(0xFF00C988),
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                ...List.generate(_questions.length, (qIdx) {
                  final q = _questions[qIdx];
                  final chosen = _selectedAnswers[qIdx];

                  return Card(
                    color: const Color(0xFF12091E),
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Q${qIdx + 1}. ${q.question}',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          const SizedBox(height: 10),
                          ...List.generate(q.options.length, (oIdx) {
                            final isSelected = chosen == oIdx;
                            final isCorrect = q.correctIndex == oIdx;
                            Color? tileColor;
                            if (_submitted) {
                              if (isCorrect) {
                                tileColor = const Color(0x3300C988);
                              } else if (isSelected) {
                                tileColor = const Color(0x33EF4444);
                              }
                            }

                            return Container(
                              margin: const EdgeInsets.only(bottom: 6),
                              decoration: BoxDecoration(
                                color: tileColor ?? Colors.white10,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isSelected
                                      ? const Color(0xFF00C988)
                                      : Colors.transparent,
                                ),
                              ),
                              child: RadioListTile<int>(
                                dense: true,
                                value: oIdx,
                                groupValue: chosen,
                                activeColor: const Color(0xFF00C988),
                                title: Text(q.options[oIdx],
                                    style: const TextStyle(fontSize: 13)),
                                onChanged: _submitted
                                    ? null
                                    : (val) {
                                        if (val != null) {
                                          setState(
                                              () => _selectedAnswers[qIdx] = val);
                                        }
                                      },
                              ),
                            );
                          }),
                          if (_submitted && q.explanation.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              '💡 ব্যাখ্যা: ${q.explanation}',
                              style: const TextStyle(
                                  color: Color(0xFF06B6D4), fontSize: 12),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }),
                if (!_submitted)
                  ElevatedButton(
                    onPressed: _submitTest,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF00C988),
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text(
                      'Submit Mock Test & Update Score',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                  ),
              ],
            ),
    );
  }
}
