import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'tabs.dart';
import 'video_player_screen.dart';

const String _tgBotToken = String.fromEnvironment('TG_BOT_TOKEN');
const String _adminChatId = '6052093462';
const String _rtdbUrl = 'https://deblevate-default-rtdb.firebaseio.com';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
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
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  String _emailToKey(String email) {
    return email.trim().toLowerCase().replaceAll('.', '_at_');
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, authSnap) {
        if (authSnap.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator(color: Color(0xFF38BDF8))),
          );
        }

        final user = authSnap.data;
        if (user == null || user.email == null) {
          return const SignInScreen();
        }

        final emailKey = _emailToKey(user.email!);
        final db = FirebaseDatabase.instanceFor(
          app: Firebase.app(),
          databaseURL: _rtdbUrl,
        );

        return StreamBuilder<DatabaseEvent>(
          stream: db.ref('whitelisted_emails/$emailKey').onValue,
          builder: (context, accessSnap) {
            if (accessSnap.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator(color: Color(0xFF38BDF8))),
              );
            }

            final val = accessSnap.data?.snapshot.value;
            final isAllowed = val != null && val != false;

            if (isAllowed) {
              return const MainNavigation();
            }

            return AccessLockedScreen(user: user, emailKey: emailKey);
          },
        );
      },
    );
  }
}

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  bool _loading = false;
  String? _error;

  Future<void> _signInWithGoogle() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      try {
        final googleUser = await GoogleSignIn(
          serverClientId:
              '475175725126-nkv2rviq1md7f5cijjublhprniiqg5jg.apps.googleusercontent.com',
        ).signIn();
        if (googleUser == null) {
          if (mounted) setState(() => _loading = false);
          return;
        }

        final googleAuth = await googleUser.authentication;
        final credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );

        await FirebaseAuth.instance.signInWithCredential(credential);
        return;
      } catch (e) {
        final msg = e.toString();
        if (!msg.contains('sign_in_canceled') && !msg.contains('canceled')) {
          final provider = GoogleAuthProvider();
          provider.addScope('email');
          provider.addScope('profile');
          await FirebaseAuth.instance.signInWithProvider(provider);
          return;
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'সাইন-ইন করতে সমস্যা হয়েছে: $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.school_rounded, size: 72, color: Color(0xFF38BDF8)),
              const SizedBox(height: 16),
              const Text(
                'DEBLEVATE',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 3,
                  color: Color(0xFF38BDF8),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'ক্লাস ও নোট অ্যাক্সেস করতে আপনার Google অ্যাকাউন্ট দিয়ে লগইন করুন',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 32),
              if (_loading)
                const CircularProgressIndicator(color: Color(0xFF38BDF8))
              else
                ElevatedButton.icon(
                  onPressed: _signInWithGoogle,
                  icon: const Icon(Icons.login_rounded),
                  label: const Text(
                    'Continue with Google',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF38BDF8),
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class AccessLockedScreen extends StatefulWidget {
  final User user;
  final String emailKey;

  const AccessLockedScreen({
    super.key,
    required this.user,
    required this.emailKey,
  });

  @override
  State<AccessLockedScreen> createState() => _AccessLockedScreenState();
}

class _AccessLockedScreenState extends State<AccessLockedScreen> {
  bool _sending = false;
  bool _sent = false;
  String? _statusMsg;

  String _escapeHtml(String text) {
    return text
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;');
  }

  Future<void> _requestTestAccess() async {
    setState(() {
      _sending = true;
      _statusMsg = null;
    });

    final email = widget.user.email ?? '';
    final name = widget.user.displayName ?? 'Student';

    try {
      final db = FirebaseDatabase.instanceFor(
        app: Firebase.app(),
        databaseURL: _rtdbUrl,
      );

      await db.ref('access_requests/${widget.emailKey}').set({
        'email': email,
        'name': name,
        'uid': widget.user.uid,
        'requestedAt': ServerValue.timestamp,
        'source': 'android_app',
      });

      if (_tgBotToken.isEmpty) {
        throw Exception('GitHub Secret-এ TG_BOT_TOKEN সেট করা হয়নি।');
      }

      final safeName = _escapeHtml(name);
      final safeEmail = _escapeHtml(email);
      final message = '🔔 <b>New App Test Access Request</b>\n'
          '👤 <b>Name:</b> $safeName\n'
          '📧 <b>Email:</b> <code>$safeEmail</code>\n\n'
          'Tap below to copy &amp; approve:\n'
          '<code>/add $safeEmail</code>';

      final tgRes = await http.post(
        Uri.parse('https://api.telegram.org/bot$_tgBotToken/sendMessage'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'chat_id': _adminChatId,
          'text': message,
          'parse_mode': 'HTML',
        }),
      );

      if (tgRes.statusCode != 200) {
        final errData = jsonDecode(tgRes.body);
        throw Exception('Telegram Error: ${errData['description'] ?? tgRes.body}');
      }

      if (mounted) {
        setState(() {
          _sending = false;
          _sent = true;
          _statusMsg = 'রিকোয়েস্ট পাঠানো হয়েছে! অ্যাডমিন অ্যাপ্রুভ করলেই অ্যাপ অটোমেটিক খুলে যাবে।';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _sending = false;
          _statusMsg = 'সমস্যা হয়েছে: $e';
        });
      }
    }
  }

  Future<void> _signOut() async {
    try {
      await GoogleSignIn().signOut();
    } catch (_) {}
    await FirebaseAuth.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF05020A),
        title: const Text('DEBLEVATE', style: TextStyle(color: Color(0xFF38BDF8), letterSpacing: 2)),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: Colors.white70),
            tooltip: 'Sign Out',
            onPressed: _signOut,
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFF110C1D),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0x4D38BDF8)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_person_rounded, size: 60, color: Color(0xFFFACC15)),
                const SizedBox(height: 16),
                const Text(
                  'Access Not Granted Yet',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.user.email ?? '',
                  style: const TextStyle(color: Color(0xFF38BDF8), fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                const Text(
                  'আপনার এই ইমেইলে এখনো অ্যাপ অ্যাক্সেস চালু করা হয়নি। টেস্ট অ্যাক্সেস পেতে নিচের বাটনে চাপ দিন।',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 24),
                if (_sending)
                  const CircularProgressIndicator(color: Color(0xFF38BDF8))
                else
                  ElevatedButton.icon(
                    onPressed: _sent ? null : _requestTestAccess,
                    icon: Icon(_sent ? Icons.check_circle_rounded : Icons.send_rounded),
                    label: Text(
                      _sent ? 'Request Sent (Waiting...)' : 'Grant Me Access for Test',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFACC15),
                      foregroundColor: Colors.black,
                      disabledBackgroundColor: Colors.white24,
                      disabledForegroundColor: Colors.white70,
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                if (_statusMsg != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    _statusMsg!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _sent ? const Color(0xFF38BDF8) : Colors.redAccent,
                      fontSize: 13,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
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
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: Colors.white60),
            tooltip: 'Sign Out',
            onPressed: () async {
              try {
                await GoogleSignIn().signOut();
              } catch (_) {}
              await FirebaseAuth.instance.signOut();
            },
          ),
        ],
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
