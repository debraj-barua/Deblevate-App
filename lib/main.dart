import 'dart:convert';
import 'package:flutter/gestures.dart';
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

typedef DynamicMap = Map<String, dynamic>;

const String _tgBotToken = String.fromEnvironment('TG_BOT_TOKEN');
const String _adminChatId = '6052093462';

const String rtdbUrl = 'https://deblevate-default-rtdb.firebaseio.com';
const List<String> adminEmails = [
  'debrajbarua8@gmail.com',
  'debrajbarua08@gmail.com',
];

const MethodChannel nativeChannel =
    MethodChannel('com.deblevate.deblevate_app/native');

final ValueNotifier<bool> tvCursorEnabledNotifier = ValueNotifier<bool>(true);

bool isSystemAdminEmail(String? email) {
  if (email == null) return false;
  return adminEmails.contains(email.trim().toLowerCase());
}

String extractYoutubeVideoId(String rawUrl) {
  final url = rawUrl.trim();
  if (url.isEmpty) return '';
  if (RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(url)) return url;

  final patterns = [
    RegExp(r'youtu\.be/([a-zA-Z0-9_-]{11})'),
    RegExp(r'youtube\.com/watch\?v=([a-zA-Z0-9_-]{11})'),
    RegExp(r'youtube\.com/embed/([a-zA-Z0-9_-]{11})'),
    RegExp(r'youtube\.com/shorts/([a-zA-Z0-9_-]{11})'),
    RegExp(r'youtube\.com/live/([a-zA-Z0-9_-]{11})'),
  ];
  for (final p in patterns) {
    final m = p.firstMatch(url);
    if (m != null && m.group(1) != null) {
      return m.group(1)!;
    }
  }
  final uri = Uri.tryParse(url);
  final vParam = uri?.queryParameters['v'];
  if (vParam != null && RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(vParam)) {
    return vParam;
  }
  return '';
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

Future<bool> openExternalUrl(String url) async {
  try {
    await nativeChannel.invokeMethod('openExternalUrl', {'url': url});
    return true;
  } catch (_) {
    return false;
  }
}

class TvCursorOverlay extends StatefulWidget {
  final Widget child;
  const TvCursorOverlay({super.key, required this.child});

  @override
  State<TvCursorOverlay> createState() => _TvCursorOverlayState();
}

class _TvCursorOverlayState extends State<TvCursorOverlay> {
  final FocusNode _cursorFocusNode = FocusNode(debugLabel: 'tv_cursor_focus');
  Offset? _pos;
  bool _initialized = false;
  static const double _step = 30.0;

  @override
  void dispose() {
    _cursorFocusNode.dispose();
    super.dispose();
  }

  void _ensurePos(Size size) {
    if (!_initialized) {
      _pos = Offset(size.width * 0.5, size.height * 0.5);
      _initialized = true;
    } else if (_pos != null) {
      _pos = Offset(
        _pos!.dx.clamp(0.0, size.width),
        _pos!.dy.clamp(0.0, size.height),
      );
    }
  }

  void _dispatchTapAt(Offset point) {
    final binding = GestureBinding.instance;
    binding.handlePointerEvent(
      PointerDownEvent(
        position: point,
        kind: PointerDeviceKind.mouse,
        buttons: kPrimaryMouseButton,
      ),
    );
    Future.delayed(const Duration(milliseconds: 60), () {
      binding.handlePointerEvent(
        PointerUpEvent(
          position: point,
          kind: PointerDeviceKind.mouse,
        ),
      );
    });
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event, Size size) {
    if (!tvCursorEnabledNotifier.value) {
      return KeyEventResult.ignored;
    }
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    _ensurePos(size);
    final current = _pos ?? Offset(size.width * 0.5, size.height * 0.5);
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.arrowUp) {
      setState(() {
        _pos = Offset(current.dx, (current.dy - _step).clamp(0.0, size.height));
      });
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      setState(() {
        _pos = Offset(current.dx, (current.dy + _step).clamp(0.0, size.height));
      });
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      setState(() {
        _pos = Offset((current.dx - _step).clamp(0.0, size.width), current.dy);
      });
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      setState(() {
        _pos = Offset((current.dx + _step).clamp(0.0, size.width), current.dy);
      });
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.gameButtonA) {
      _dispatchTapAt(current);
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: tvCursorEnabledNotifier,
      builder: (context, enabled, child) {
        final size = MediaQuery.sizeOf(context);
        _ensurePos(size);
        final pointerPos = _pos ?? Offset(size.width * 0.5, size.height * 0.5);

        return Focus(
          focusNode: _cursorFocusNode,
          canRequestFocus: enabled,
          onKeyEvent: (node, event) => _handleKeyEvent(node, event, size),
          child: Stack(
            fit: StackFit.expand,
            children: [
              child!,
              if (enabled)
                Positioned(
                  left: pointerPos.dx - 12,
                  top: pointerPos.dy - 12,
                  child: const IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x9900C988),
                            blurRadius: 10,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.navigation_rounded,
                        size: 26,
                        color: Color(0xFF00C988),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
      child: widget.child,
    );
  }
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
      shortcuts: <ShortcutActivator, Intent>{
        ...WidgetsApp.defaultShortcuts,
        const SingleActivator(LogicalKeyboardKey.select):
            const ActivateIntent(),
        const SingleActivator(LogicalKeyboardKey.gameButtonA):
            const ActivateIntent(),
      },
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF05020A),
        primaryColor: const Color(0xFF00C988),
        focusColor: const Color(0x4400C988),
        hoverColor: const Color(0x2200C988),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF00C988),
          secondary: Color(0xFFC084FC),
          surface: Color(0xFF12091E),
        ),
      ),
      builder: (context, child) {
        return TvCursorOverlay(
          child: child ?? const SizedBox.shrink(),
        );
      },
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
        DynamicMap? profile;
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
        setState(() => _error = 'সাইন-ইন করতে সমস্যা হয়েছে: $e');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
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
                  'Authenticate your credentials to unlock premium HSC materials and live interactive sessions.',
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
  static const String _policyNotice =
      'আপনি যদি অ্যাডমিনের মনঃপুত হন তবেই অ্যাক্সেপ্টেড হবেন, নতুবা টেলিগ্রাম বটের মাধ্যমে যোগাযোগ করুন।';

  bool _sending = false;
  String? _statusMsg;
  bool _isError = false;

  String _escapeHtml(String text) {
    return text
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;');
  }

  Future<void> _requestGrantAccess() async {
    setState(() {
      _sending = true;
      _statusMsg = null;
      _isError = false;
    });

    final email = widget.user.email ?? '';
    final name = widget.user.displayName ?? 'Student';
    final uid = widget.user.uid;

    try {
      final db = FirebaseDatabase.instanceFor(
        app: Firebase.app(),
        databaseURL: rtdbUrl,
      );

      await db.ref('access_requests/${widget.emailKey}').set({
        'email': email,
        'name': name,
        'uid': uid,
        'requestedAt': ServerValue.timestamp,
        'source': 'android_app',
      });

      if (_tgBotToken.isEmpty) {
        throw Exception('GitHub Secret-এ TG_BOT_TOKEN সেট করা হয়নি।');
      }

      final safeName = _escapeHtml(name);
      final safeEmail = _escapeHtml(email);
      final safeUid = _escapeHtml(uid);
      final message = '🔔 <b>App Access Request</b>\n'
          '👤 <b>Name:</b> $safeName\n'
          '📧 <b>Email:</b> <code>$safeEmail</code>\n'
          '🆔 <b>UID:</b> <code>$safeUid</code>\n\n'
          'Reply in bot:\n'
          '<code>/reply $safeUid </code>\n'
          'Grant access:\n'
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
        throw Exception(
            'Telegram Error: ${errData['description'] ?? tgRes.body}');
      }

      if (mounted) {
        setState(() {
          _sending = false;
          _isError = false;
          _statusMsg = _policyNotice;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _sending = false;
          _isError = true;
          _statusMsg = 'সমস্যা হয়েছে: $e';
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
    final repliesRef = FirebaseDatabase.instanceFor(
      app: Firebase.app(),
      databaseURL: rtdbUrl,
    ).ref('admin_replies/${widget.user.uid}');

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF05020A),
        title: const Text('DEBLEVATE',
            style: TextStyle(color: Color(0xFF00C988), letterSpacing: 2)),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: Colors.white70),
            tooltip: 'Switch Account',
            onPressed: _signOut,
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFF12091E),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0x669333EA)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_person_rounded,
                    size: 62, color: Color(0xFFFBBF24)),
                const SizedBox(height: 14),
                const Text(
                  'Access Activation Required',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0x1A00C988),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0x5500C988)),
                  ),
                  child: Text(
                    widget.user.email ?? '',
                    style: const TextStyle(
                        color: Color(0xFF00C988),
                        fontWeight: FontWeight.w600,
                        fontSize: 12),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  _policyNotice,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Color(0xFFFBBF24),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      height: 1.45),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: _sending
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 10),
                            child: CircularProgressIndicator(
                                color: Color(0xFF00C988)),
                          ),
                        )
                      : ElevatedButton.icon(
                          onPressed: _requestGrantAccess,
                          icon: const Icon(Icons.verified_user_rounded),
                          label: const Text(
                            'Request Access',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF00C988),
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 14),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                ),
                if (_statusMsg != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _statusMsg!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _isError
                          ? Colors.redAccent
                          : const Color(0xFF00C988),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                StreamBuilder<DatabaseEvent>(
                  stream: repliesRef.onValue,
                  builder: (context, snap) {
                    final val = snap.data?.snapshot.value;
                    if (val is! Map) return const SizedBox.shrink();

                    final List<DynamicMap> items = [];
                    val.forEach((_, v) {
                      if (v is Map && v['text'] != null) {
                        items.add(Map<String, dynamic>.from(v));
                      } else if (v != null) {
                        items.add({'text': v.toString(), 'sentAt': 0});
                      }
                    });
                    items.sort((a, b) => ((a['sentAt'] ?? 0) as num)
                        .compareTo((b['sentAt'] ?? 0) as num));

                    if (items.isEmpty) return const SizedBox.shrink();

                    return Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(top: 18),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0A0514),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFF06B6D4)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '📩 Reply from Bot:',
                            style: TextStyle(
                              color: Color(0xFF06B6D4),
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ...items.map(
                            (m) => Padding(
                              padding: const EdgeInsets.only(bottom: 5),
                              child: Text(
                                '• ${m['text']}',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.5,
                                    height: 1.35),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ProfileEditorScreen extends StatefulWidget {
  final User user;
  final DynamicMap? existingProfile;
  final bool isMandatory;

  const ProfileEditorScreen({
    super.key,
    required this.user,
    this.existingProfile,
    this.isMandatory = false,
  });

  @override
  State<ProfileEditorScreen> createState() => _ProfileEditorScreenState();
}

class _ProfileEditorScreenState extends State<ProfileEditorScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phone1Ctrl;
  late final TextEditingController _phone2Ctrl;
  late final TextEditingController _instCtrl;
  final FocusNode _nameFocus = FocusNode();
  final FocusNode _phone1Focus = FocusNode();
  final FocusNode _phone2Focus = FocusNode();
  final FocusNode _instFocus = FocusNode();
  final FocusNode _saveFocus = FocusNode();
  late String _batch;
  late String _classLevel;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final p = widget.existingProfile;
    _nameCtrl = TextEditingController(
        text: (p?['name'] ?? widget.user.displayName ?? '').toString());
    _phone1Ctrl =
        TextEditingController(text: (p?['phonePersonal'] ?? '').toString());
    _phone2Ctrl =
        TextEditingController(text: (p?['phoneSecondary'] ?? '').toString());
    _instCtrl =
        TextEditingController(text: (p?['institution'] ?? '').toString());
    _batch = (p?['batch'] ?? 'HSC 2026').toString();
    _classLevel = (p?['classLevel'] ?? 'HSC 2nd Year').toString();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phone1Ctrl.dispose();
    _phone2Ctrl.dispose();
    _instCtrl.dispose();
    _nameFocus.dispose();
    _phone1Focus.dispose();
    _phone2Focus.dispose();
    _instFocus.dispose();
    _saveFocus.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    final name = _nameCtrl.text.trim();
    final phone1 = _phone1Ctrl.text.trim();
    final inst = _instCtrl.text.trim();

    if (name.isEmpty || phone1.isEmpty || inst.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text('Name, Personal Mobile, and Institution are required!')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final db = FirebaseDatabase.instanceFor(
        app: Firebase.app(),
        databaseURL: rtdbUrl,
      );
      await db.ref('users_metadata/${widget.user.uid}/profile').set({
        'name': name,
        'photoUrl':
            widget.existingProfile?['photoUrl'] ?? widget.user.photoURL ?? '',
        'batch': _batch,
        'classLevel': _classLevel,
        'phonePersonal': phone1,
        'phoneSecondary': _phone2Ctrl.text.trim(),
        'institution': inst,
        'email': widget.user.email ?? '',
      });
      if (!widget.isMandatory && mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error saving profile: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final batches = [for (int y = 2024; y <= 2032; y++) 'HSC $y'];
    if (!batches.contains(_batch)) batches.insert(0, _batch);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF05020A),
        title: const Text('YOUR PROFILE',
            style: TextStyle(color: Color(0xFF00C988), letterSpacing: 1.5)),
        automaticallyImplyLeading: !widget.isMandatory,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextField(
            controller: _nameCtrl,
            focusNode: _nameFocus,
            textInputAction: TextInputAction.next,
            onSubmitted: (_) =>
                FocusScope.of(context).requestFocus(_phone1Focus),
            decoration: const InputDecoration(
                labelText: 'Full Name *', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            value: _batch,
            decoration: const InputDecoration(
                labelText: 'HSC Batch *', border: OutlineInputBorder()),
            items: batches
                .map((b) => DropdownMenuItem(value: b, child: Text(b)))
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _batch = v);
            },
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            value: _classLevel,
            decoration: const InputDecoration(
                labelText: 'Class *', border: OutlineInputBorder()),
            items: const [
              DropdownMenuItem(
                  value: 'HSC 1st Year', child: Text('HSC 1st Year')),
              DropdownMenuItem(
                  value: 'HSC 2nd Year', child: Text('HSC 2nd Year')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _classLevel = v);
            },
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _phone1Ctrl,
            focusNode: _phone1Focus,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            onSubmitted: (_) =>
                FocusScope.of(context).requestFocus(_phone2Focus),
            decoration: const InputDecoration(
                labelText: 'Personal Mobile *',
                hintText: '01XXXXXXXXX',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _phone2Ctrl,
            focusNode: _phone2Focus,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            onSubmitted: (_) => FocusScope.of(context).requestFocus(_instFocus),
            decoration: const InputDecoration(
                labelText: 'Secondary Mobile (Optional)',
                hintText: '01XXXXXXXXX',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _instCtrl,
            focusNode: _instFocus,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => FocusScope.of(context).requestFocus(_saveFocus),
            decoration: const InputDecoration(
                labelText: 'Institution (College Name) *',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 24),
          if (_saving)
            const Center(
                child: CircularProgressIndicator(color: Color(0xFF00C988)))
          else
            ElevatedButton(
              focusNode: _saveFocus,
              onPressed: _saveProfile,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00C988),
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Save Details',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ),
        ],
      ),
    );
  }
}

class MainNavigation extends StatefulWidget {
  final User user;
  final DynamicMap profile;
  final int totalMembers;

  const MainNavigation({
    super.key,
    required this.user,
    required this.profile,
    required this.totalMembers,
  });

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _selectedIndex = 0;
  String _selectedSubject = 'physics';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppUpdater.checkForUpdate(context, silent: true);
    });
  }

  void _openSubjectCourses(String subjectKey) {
    setState(() {
      _selectedSubject = subjectKey;
      _selectedIndex = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeTab(
        user: widget.user,
        profile: widget.profile,
        onSelectSubject: _openSubjectCourses,
        onOpenNotes: () => setState(() => _selectedIndex = 2),
      ),
      CoursesTab(
        user: widget.user,
        profile: widget.profile,
        selectedSubject: _selectedSubject,
        totalMembers: widget.totalMembers,
        onSubjectChanged: (sub) => setState(() => _selectedSubject = sub),
      ),
      const NotesTab(),
      ProfileTab(user: widget.user, profile: widget.profile),
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF05020A),
        elevation: 0,
        title: const Column(
          children: [
            Text('DEBLEVATE',
                style: TextStyle(
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2.5,
                    fontSize: 18,
                    color: Colors.white)),
            Text('DREAM EDTECH',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2,
                    fontSize: 9,
                    color: Color(0xFF06B6D4))),
          ],
        ),
        centerTitle: true,
        actions: [
          ValueListenableBuilder<bool>(
            valueListenable: tvCursorEnabledNotifier,
            builder: (context, cursorOn, _) {
              return IconButton(
                icon: Icon(
                  Icons.mouse_rounded,
                  color: cursorOn ? const Color(0xFF00C988) : Colors.white54,
                ),
                tooltip: cursorOn ? 'TV Cursor: ON' : 'TV Cursor: OFF',
                onPressed: () {
                  tvCursorEnabledNotifier.value = !cursorOn;
                },
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: Colors.redAccent),
            tooltip: 'Logout',
            onPressed: () async {
              try {
                await GoogleSignIn().signOut();
              } catch (_) {}
              await FirebaseAuth.instance.signOut();
            },
          ),
        ],
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: pages,
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: const Color(0xFF12091E),
        indicatorColor: const Color(0x3300C988),
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_rounded), label: 'Home'),
          NavigationDestination(
              icon: Icon(Icons.play_circle_fill_rounded), label: 'Courses'),
          NavigationDestination(
              icon: Icon(Icons.picture_as_pdf_rounded), label: 'PDF Notes'),
          NavigationDestination(
              icon: Icon(Icons.person_rounded), label: 'Profile'),
        ],
      ),
    );
  }
}
