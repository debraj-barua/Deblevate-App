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

    final email = widget.user
