import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'course_data.dart';
import 'tabs.dart';
import 'updater.dart';

const String _tgBotToken = String.fromEnvironment('TG_BOT_TOKEN');
const String _adminChatId = '6052093462';
const String rtdbUrl = 'https://deblevate-default-rtdb.firebaseio.com';
const List<String> adminEmails = [
  'debrajbarua8@gmail.com',
  'debrajbarua08@gmail.com',
];

const MethodChannel nativeChannel =
    MethodChannel('com.deblevate.deblevate_app/native');

bool isSystemAdminEmail(String? email) {
  if (email == null) return false;
  return adminEmails.contains(email.trim().toLowerCase());
}

Future<void> downloadPdfDirectly(
    BuildContext context, String title, String rawUrl) async {
  final url = rawUrl.trim();
  if (url.isEmpty) return;

  if (url.contains('/folders/')) {
    await openExternalUrl(url);
    return;
  }

  String directUrl = url;
  final fileMatch =
      RegExp(r'drive\.google\.com/file/d/([a-zA-Z0-9_-]+)').firstMatch(url);
  if (fileMatch != null) {
    directUrl =
        'https://drive.google.com/uc?export=download&id=${fileMatch.group(1)}';
  }

  final cleanTitle =
      title.replaceAll(RegExp(r'[^\w\s\u0980-\u09FF-]'), '').trim();
  final safeName = cleanTitle.isEmpty
      ? 'Deblevate_Lecture_Sheet.pdf'
      : '${cleanTitle.replaceAll(RegExp(r'\s+'), '_')}.pdf';

  try {
    await nativeChannel.invokeMethod('downloadPdf', {
      'url': directUrl,
      'fileName': safeName,
    });
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF0F172A),
          content: Text(
            '⬇ Downloading "$safeName" to Downloads folder...',
            style: const TextStyle(color: Color(0xFF00C988)),
          ),
        ),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red.shade900,
          content: Text('Download error: $e'),
        ),
      );
    }
  }
}

Future<void> openExternalUrl(String url) async {
  try {
    await nativeChannel.invokeMethod('openExternalUrl', {'url': url});
  } catch (_) {}
}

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
      title: "Deblevate's Dream Edtech",
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF05020A),
        primaryColor: const Color(0xFF00C988),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF00C988),
          secondary: Color(0xFFC084FC),
          surface: Color(0xFF12091E),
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
            body: Center(
              child: CircularProgressIndicator(color: Color(0xFF00C988)),
            ),
          );
        }

        final user = authSnap.data;
        if (user == null || user.email == null) {
          return const SignInScreen();
        }

        final emailLower = user.email!.trim().toLowerCase();
        if (isSystemAdminEmail(emailLower)) {
          return ProfileGate(user: user, totalMembers: 1);
        }

        final db = FirebaseDatabase.instanceFor(
          app: Firebase.app(),
          databaseURL: rtdbUrl,
        );

        return StreamBuilder<DatabaseEvent>(
          stream: db.ref('whitelisted_emails').onValue,
          builder: (context, listSnap) {
            if (listSnap.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(
                  child: CircularProgressIndicator(color: Color(0xFF00C988)),
                ),
              );
            }

            final raw = listSnap.data?.snapshot.value;
            bool isAllowed = false;
            int memberCount = 1;

            if (raw is Map) {
              memberCount = raw.length;
              final keyAt = _emailToKey(emailLower);
              if (raw[keyAt] != null && raw[keyAt] != false) {
                isAllowed = true;
              }
              raw.forEach((k, v) {
                if (v != null &&
                    v != false &&
                    k.toString().replaceAll('_at_', '.').toLowerCase() ==
                        emailLower) {
                  isAllowed = true;
                }
              });
            }

            if (isAllowed) {
              return ProfileGate(user: user, totalMembers: memberCount);
            }

            return AccessLockedScreen(
              user: user,
              emailKey: _emailToKey(emailLower),
            );
          },
        );
      },
    );
  }
}

class ProfileGate extends StatelessWidget {
  final User user;
  final int totalMembers;

  const ProfileGate({
    super.key,
    required this.user,
    required this.totalMembers,
  });

  @override
  Widget build(BuildContext context) {
    final db = FirebaseDatabase.instanceFor(
      app: Firebase.app(),
      databaseURL: rtdbUrl,
    );

    return StreamBuilder<DatabaseEvent>(
      stream: db.ref('users_metadata/${user.uid}/profile').onValue,
      builder: (context, profSnap) {
        if (profSnap.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(color: Color(0xFF00C988)),
            ),
          );
        }

        final raw = profSnap.data?.snapshot.value;
        Map<String, dynamic>? profile;
        if (raw is Map) {
          profile = Map<String, dynamic>.from(raw);
        }

        if (profile == null ||
            (profile['name'] ?? '').toString().trim().isEmpty) {
          return ProfileEditorScreen(
            user: user,
            existingProfile: profile,
            isMandatory: true,
          );
        }

        return MainNavigation(
          user: user,
          profile: profile,
          totalMembers: totalMembers,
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
      final googleUser = await GoogleSignIn().signIn();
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
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
            decoration: BoxDecoration(
              color: const Color(0xFF12091E),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0x559333EA)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.school_rounded,
                    size: 72, color: Color(0xFF00C988)),
                const SizedBox(height: 14),
                const Text(
                  'DEBLEVATE',
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 3,
                    color: Colors.white,
                  ),
                ),
                const Text(
                  'DREAM EDTECH',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 3,
                    color: Color(0xFF06B6D4),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Initialize your connection to the grid. Authenticate your credentials to unlock premium HSC materials and live interactive sessions.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 28),
                if (_loading)
                  const CircularProgressIndicator(color: Color(0xFF00C988))
                else
                  ElevatedButton.icon(
                    onPressed: _signInWithGoogle,
                    icon: const Icon(Icons.login_rounded),
                    label: const Text(
                      'AUTHENTICATE WITH GOOGLE',
                      style:
                          TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF00C988),
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style:
                        const TextStyle(color: Colors.redAccent, fontSize: 13),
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
        databaseURL: rtdbUrl,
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
      final message = '🔔 <b>New App Access Request</b>\n'
          '👤 <b>Name:</b> $safeName\n'
          '📧 <b>Email:</b> <code>$safeEmail</code>\n\n'
          'Tap below to copy &amp; approve:\n'
          '<code>/add $safeEmail</code>';

      final tgRes = await
