import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';
import 'course_data.dart';
import 'main.dart';

typedef DynamicMap = Map<String, dynamic>;

class DeblevateStudioPlayerScreen extends StatefulWidget {
  final CourseItem course;
  final User user;
  final Map<String, dynamic> profile;

  const DeblevateStudioPlayerScreen({
    super.key,
    required this.course,
    required this.user,
    required this.profile,
  });

  @override
  State<DeblevateStudioPlayerScreen> createState() =>
      _DeblevateStudioPlayerScreenState();
}

class _DeblevateStudioPlayerScreenState
    extends State<DeblevateStudioPlayerScreen> {
  late final YoutubePlayerController _controller;
  late final DatabaseReference _viewerRef;
  Timer? _progressTimer;

  int _activePlayableIndex = 0;
  bool _isPlaying = false;
  bool _userPaused = false;
  bool _isReady = false;
  double _playbackSpeed = 1.0;
  bool _isFullScreen = false;
  double _currentSeconds = 0;
  double _totalSeconds = 0;
  double _lastPolledSeconds = -1;
  double _pendingResumeSeconds = 0;
  bool _showResumeBanner = false;
  bool _showSlideViewer = false;
  WebViewController? _slideWebController;

  static const List<String> _bannedWords = [
    "madarchod",
    "banchod",
    "chudir",
    "bal",
    "chuda",
    "guda",
    "putki",
    "magi",
    "fuck",
    "shit",
    "bitch",
    "asshole",
    "bastard",
  ];

  DatabaseReference _dbRef(String path) {
    return FirebaseDatabase.instanceFor(
      app: Firebase.app(),
      databaseURL: rtdbUrl,
    ).ref(path);
  }

  String get _studentName => (widget.profile['name'] ??
          widget.user.displayName ??
          'Student')
      .toString();

  LectureModule get _currentModule {
    final list = widget.course.playableModules;
    if (list.isEmpty) {
      return const LectureModule(title: 'No Module');
    }
    if (_activePlayableIndex >= list.length) {
      return list.first;
    }
    return list[_activePlayableIndex];
  }

  @override
  void initState() {
    super.initState();
    _controller = YoutubePlayerController(
      params: const YoutubePlayerParams(
        origin: 'https://www.youtube-nocookie.com',
        showControls: false,
        showFullscreenButton: false,
        strictRelatedVideos: true,
        playsInline: true,
        enableCaption: true,
      ),
    );

    _viewerRef =
        _dbRef('live_viewers/${widget.course.key}/${widget.user.uid}');
    _viewerRef.set(true);
    _viewerRef.onDisconnect().remove();

    _loadModule(0);

    _progressTimer =
        Timer.periodic(const Duration(milliseconds: 500), (_) async {
      if (!mounted) return;
      final vid = _currentModule.videoId.trim();
      if (vid.isEmpty) return;

      try {
        final pos = await _controller.currentTime;
        final dur = await _controller.duration;
        if (!mounted) return;

        final advancing = pos > _lastPolledSeconds + 0.05;
        _lastPolledSeconds = pos;

        setState(() {
          if (dur > 0) _isReady = true;
          _currentSeconds = pos;
          _totalSeconds = dur;
          if (!_userPaused && advancing) {
            _isPlaying = true;
          }
        });

        if (pos > 5 && pos.floor() % 5 == 0) {
          _dbRef('users_metadata/${widget.user.uid}/progress/$vid').set(pos);
        }
      } catch (_) {}
    });
  }

  Future<void> _loadModule(int playableIdx) async {
    final list = widget.course.playableModules;
    if (list.isEmpty || playableIdx < 0 || playableIdx >= list.length) return;

    final mod = list[playableIdx];
    final vid = mod.videoId.trim();
    final sheet = mod.sheetUrl.trim();
    final isSlideOnly = vid.isEmpty;

    setState(() {
      _activePlayableIndex = playableIdx;
      _isPlaying = false;
      _userPaused = false;
      _isReady = false;
      _currentSeconds = 0;
      _totalSeconds = 0;
      _lastPolledSeconds = -1;
      _pendingResumeSeconds = 0;
      _showResumeBanner = false;
      _showSlideViewer = isSlideOnly && sheet.isNotEmpty;
    });

    if (sheet.isNotEmpty && !sheet.contains('/folders/')) {
      final previewUrl =
          sheet.contains('/view') ? sheet.replaceAll('/view', '/preview') : sheet;
      _slideWebController = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..loadRequest(Uri.parse(previewUrl));
    } else {
      _slideWebController = null;
    }

    if (isSlideOnly) {
      await _controller.pauseVideo();
      return;
    }

    _controller.loadVideoById(videoId: vid);
    await _controller.setPlaybackRate(_playbackSpeed);

    try {
      final snap =
          await _dbRef('users_metadata/${widget.user.uid}/progress/$vid').get();
      final saved = double.tryParse((snap.value ?? '0').toString()) ?? 0;
      if (saved > 5 && mounted) {
        setState(() {
          _pendingResumeSeconds = saved;
          _showResumeBanner = true;
        });
      }
    } catch (_) {}
  }

  Future<void> _applyResume(bool resume) async {
    final target = _pendingResumeSeconds;
    setState(() {
      _showResumeBanner = false;
      _pendingResumeSeconds = 0;
    });

    if (resume && target > 0) {
      _lastPolledSeconds = target;
      setState(() => _currentSeconds = target);
      await _controller.seekTo(seconds: target, allowSeekAhead: true);
    }
    setState(() {
      _userPaused = false;
      _isPlaying = true;
    });
    await _controller.playVideo();
  }

  Future<void> _skip(int seconds) async {
    double target = _currentSeconds + seconds;
    if (target < 0) target = 0;
    if (_totalSeconds > 0 && target > _totalSeconds) target = _totalSeconds;

    _lastPolledSeconds = target;
    setState(() => _currentSeconds = target);
    await _controller.seekTo(seconds: target, allowSeekAhead: true);
    if (_userPaused) {
      await _controller.pauseVideo();
    }
  }

  Future<void> _changeSpeed(double speed) async {
    setState(() => _playbackSpeed = speed);
    await _controller.setPlaybackRate(speed);
  }

  Future<void> _togglePlayPause() async {
    if (_isPlaying) {
      setState(() {
        _userPaused = true;
        _isPlaying = false;
      });
      await _controller.pauseVideo();
    } else {
      setState(() {
        _userPaused = false;
        _isPlaying = true;
      });
      await _controller.playVideo();
    }
  }

  void _toggleFullScreen() {
    setState(() => _isFullScreen = !_isFullScreen);
    if (_isFullScreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    }
  }

  String _formatDuration(double seconds) {
    final d = Duration(seconds: seconds.round());
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (d.inHours > 0) {
      return '${d.inHours}:$mins:$secs';
    }
    return '$mins:$secs';
  }

  String get _reactionKey {
    final vid = _currentModule.videoId.trim();
    return vid.isNotEmpty ? vid : 'slide_$_activePlayableIndex';
  }

  Future<void> _toggleReaction(String type, String? currentType) async {
    final ref = _dbRef(
        'reactions/${widget.course.key}/$_reactionKey/${widget.user.uid}');
    if (currentType == type) {
      await ref.remove();
    } else {
      await ref.set({'type': type, 'name': _studentName});
    }
  }

  void _openLiveChatSheet() {
    final chatRef =
        _dbRef('comments/${widget.course.key}/$_reactionKey');
    final msgCtrl = TextEditingController();
    Map<String, String>? replyTo;
    String? editingKey;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0F0819),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.72,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    decoration: const BoxDecoration(
                      border:
                          Border(bottom: BorderSide(color: Colors.white12)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          '💬 লাইভ চ্যাট & ডাউট সলভ',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF00C988)),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: StreamBuilder<DatabaseEvent>(
                      stream: chatRef.orderByKey().onValue,
                      builder: (context, snap) {
                        final raw = snap.data?.snapshot.value;
                        final List<DynamicMap> msgs = [];
                        if (raw is Map) {
                          raw.forEach((k, v) {
                            if (v is Map) {
                              final m = Map<String, dynamic>.from(v);
                              m['_key'] = k.toString();
                              msgs.add(m);
                            }
                          });
                        }
                        msgs.sort((a, b) => ((a['timestamp'] ?? 0) as num)
                            .compareTo((b['timestamp'] ?? 0) as num));

                        if (msgs.isEmpty) {
                          return const Center(
                            child: Text(
                              'এখনো কোনো মেসেজ নেই। প্রথম প্রশ্নটি লিখুন!',
                              style: TextStyle(
                                  color: Colors.white54, fontSize: 13),
                            ),
                          );
                        }

                        return ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: msgs.length,
                          itemBuilder: (context, idx) {
                            final m = msgs[idx];
                            final key = m['_key'].toString();
                            final isSelf = m['uid'] == widget.user.uid;
                            final isAdmin =
                                isSystemAdminEmail(widget.user.email);
                            final text = (m['text'] ?? '').toString();
                            final author =
                                (m['author'] ?? 'Student').toString();
                            final replyAuthor =
                                (m['replyToAuthor'] ?? '').toString();
                            final replyText =
                                (m['replyToText'] ?? '').toString();

                            return Align(
                              alignment: isSelf
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(10),
                                constraints: BoxConstraints(
                                  maxWidth:
                                      MediaQuery.of(ctx).size.width * 0.78,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelf
                                      ? const Color(0x2600C988)
                                      : const Color(0x1F9333EA),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isSelf
                                        ? const Color(0x5500C988)
                                        : const Color(0x449333EA),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          author,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: isSelf
                                                ? const Color(0xFF00C988)
                                                : const Color(0xFFC084FC),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        InkWell(
                                          onTap: () => setSheetState(() {
                                            editingKey = null;
                                            replyTo = {
                                              'id': key,
                                              'author': author,
                                              'text': text,
                                            };
                                          }),
                                          child: const Icon(Icons.reply_rounded,
                                              size: 14, color: Colors.white60),
                                        ),
                                        if (isSelf) ...[
                                          const SizedBox(width: 6),
                                          InkWell(
                                            onTap: () => setSheetState(() {
                                              replyTo = null;
                                              editingKey = key;
                                              msgCtrl.text = text;
                                            }),
                                            child: const Icon(
                                                Icons.edit_rounded,
                                                size: 14,
                                                color: Color(0xFF06B6D4)),
                                          ),
                                        ],
                                        if (isSelf || isAdmin) ...[
                                          const SizedBox(width: 6),
                                          InkWell(
                                            onTap: () =>
                                                chatRef.child(key).remove(),
                                            child: const Icon(
                                                Icons.delete_outline_rounded,
                                                size: 14,
                                                color: Colors.redAccent),
                                          ),
                                        ],
                                      ],
                                    ),
                                    if (replyAuthor.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Container(
                                        padding: const EdgeInsets.all(6),
                                        decoration: const BoxDecoration(
                                          color: Colors.black38,
                                          border: Border(
                                            left: BorderSide(
                                                color: Color(0xFF00C988),
                                                width: 2),
                                          ),
                                        ),
                                        child: Text(
                                          '↳ $replyAuthor: $replyText',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              fontSize: 11,
                                              color: Colors.white70),
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 4),
                                    Text(
                                      m['edited'] == true
                                          ? '$text (edited)'
                                          : text,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                  if (replyTo != null || editingKey != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      color: const Color(0x339333EA),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              editingKey != null
                                  ? 'Editing message...'
                                  : 'Replying to ${replyTo!['author']}',
                              style: const TextStyle(
                                  fontSize: 12, color: Color(0xFFC084FC)),
                            ),
                          ),
                          InkWell(
                            onTap: () => setSheetState(() {
                              replyTo = null;
                              editingKey = null;
                              msgCtrl.clear();
                            }),
                            child: const Icon(Icons.close_rounded, size: 16),
                          ),
                        ],
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: msgCtrl,
                            decoration: InputDecoration(
                              hintText: 'Type a message...',
                              isDense: true,
                              filled: true,
                              fillColor: const Color(0xFF1A102B),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(20),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        CircleAvatar(
                          backgroundColor: const Color(0xFF00C988),
                          child: IconButton(
                            icon: const Icon(Icons.send_rounded,
                                color: Colors.black, size: 18),
                            onPressed: () async {
                              final txt = msgCtrl.text.trim();
                              if (txt.isEmpty) return;

                              final lower = txt.toLowerCase();
                              if (_bannedWords.any((w) => lower.contains(w)) ||
                                  RegExp(r'\d{11}').hasMatch(txt)) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                        '⚠️ অশালীন শব্দ বা ফোন নম্বর পাঠানো নিষিদ্ধ!'),
                                  ),
                                );
                                return;
                              }

                              if (editingKey != null) {
                                await chatRef
                                    .child(editingKey!)
                                    .update({'text': txt, 'edited': true});
                              } else {
                                final payload = <String, dynamic>{
                                  'uid': widget.user.uid,
                                  'author': _studentName,
                                  'text': txt,
                                  'timestamp': ServerValue.timestamp,
                                  'seen': false,
                                };
                                if (replyTo != null) {
                                  payload['replyToId'] = replyTo!['id'];
                                  payload['replyToAuthor'] =
                                      replyTo!['author'];
                                  payload['replyToText'] = replyTo!['text'];
                                }
                                await chatRef.push().set(payload);
                              }

                              msgCtrl.clear();
                              setSheetState(() {
                                replyTo = null;
                                editingKey = null;
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _progressTimer?.cancel();
    _viewerRef.remove();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _controller.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mod = _currentModule;
    final hasVideo = mod.videoId.trim().isNotEmpty;
    final hasSheet = mod.sheetUrl.trim().isNotEmpty;
    final isFolder = mod.sheetUrl.contains('/folders/');
    final showPauseCover = hasVideo && _isReady && _userPaused;

    return Scaffold(
      backgroundColor: const Color(0xFF05020A),
      appBar: _isFullScreen
          ? null
          : AppBar(
              backgroundColor: const Color(0xFF05020A),
              title: Text(widget.course.title,
                  style: const TextStyle(fontSize: 15)),
            ),
      floatingActionButton: _isFullScreen
          ? null
          : FloatingActionButton(
              backgroundColor: const Color(0xFF00C988),
              foregroundColor: Colors.black,
              onPressed: _openLiveChatSheet,
              child: const Icon(Icons.chat_rounded),
            ),
      body: Column(
        children: [
          if (_showResumeBanner && !_isFullScreen)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              color: const Color(0x3300C988),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      '⚡ Resume from where you left off?',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _applyResume(true),
                    child: const Text('Resume',
                        style: TextStyle(
                            color: Color(0xFF00C988),
                            fontWeight: FontWeight.bold)),
                  ),
                  TextButton(
                    onPressed: () => _applyResume(false),
                    child: const Text('Start Over',
                        style: TextStyle(color: Colors.white70)),
                  ),
                ],
              ),
            ),
          if (hasVideo) ...[
            Flexible(
              fit: _isFullScreen ? FlexFit.tight : FlexFit.loose,
              child: Container(
                width: double.infinity,
                color: Colors.black,
                alignment: Alignment.center,
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: GestureDetector(
                    onTap: _togglePlayPause,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        AbsorbPointer(
                          child: YoutubePlayer(
                            controller: _controller,
                            aspectRatio: 16 / 9,
                          ),
                        ),
                        if (showPauseCover)
                          Positioned.fill(
                            child: Container(
                              color: Colors.black87,
                              child: const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.play_circle_fill_rounded,
                                      color: Color(0xFF00C988), size: 54),
                                  SizedBox(height: 8),
                                  Text(
                                    'Lecture Paused (Tap to Resume)',
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            _buildControlDeck(compact: _isFullScreen),
          ],
          if (!_isFullScreen)
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF12091E),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0x449333EA)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                mod.title,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF00C988),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            StreamBuilder<DatabaseEvent>(
                              stream: _dbRef(
                                      'live_viewers/${widget.course.key}')
                                  .onValue,
                              builder: (context, snap) {
                                final raw = snap.data?.snapshot.value;
                                final count =
                                    raw is Map ? raw.length : 1;
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: const Color(0x2200C988),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                        color: const Color(0xFF00C988)),
                                  ),
                                  child: Text(
                                    '● $count Watching',
                                    style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF00C988)),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _buildReactionsRow(),
                      ],
                    ),
                  ),
                  if (hasSheet) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF12091E),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0x4400C988)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '📑 CLASS MATERIALS',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              if (!isFolder && _slideWebController != null)
                                OutlinedButton.icon(
                                  onPressed: () => setState(() =>
                                      _showSlideViewer = !_showSlideViewer),
                                  icon: const Icon(Icons.menu_book_rounded,
                                      size: 18),
                                  label: Text(_showSlideViewer
                                      ? 'Hide Slide'
                                      : '📖 Lecture Slide'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFFC084FC),
                                    side: const BorderSide(
                                        color: Color(0xFF9333EA)),
                                  ),
                                ),
                              ElevatedButton.icon(
                                onPressed: () => downloadPdfDirectly(
                                    context, mod.title, mod.sheetUrl),
                                icon: Icon(
                                    isFolder
                                        ? Icons.folder_open_rounded
                                        : Icons.download_rounded,
                                    size: 18),
                                label: Text(isFolder
                                    ? 'Open PDF Drive Folder'
                                    : '⬇ Download PDF'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF00C988),
                                  foregroundColor: Colors.black,
                                ),
                              ),
                            ],
                          ),
                          if (_showSlideViewer &&
                              _slideWebController != null) ...[
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 360,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: WebViewWidget(
                                    controller: _slideWebController!),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        '✨ CLASS PLAYLIST',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      Text(
                        '${widget.course.playableModules.length} Modules',
                        style: const TextStyle(
                            color: Color(0xFF06B6D4),
                            fontSize: 12,
                            fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ..._buildPlaylistWidgets(),
                  const SizedBox(height: 60),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildReactionsRow() {
    return StreamBuilder<DatabaseEvent>(
      stream: _dbRef('reactions/${widget.course.key}/$_reactionKey').onValue,
      builder: (context, snap) {
        final raw = snap.data?.snapshot.value;
        final counts = {'like': 0, 'love': 0, 'wow': 0, 'sad': 0};
        String? myType;
        final List<String> names = [];

        if (raw is Map) {
          raw.forEach((uid, val) {
            if (val is Map) {
              final t = (val['type'] ?? '').toString();
              final n = (val['name'] ?? '').toString();
              if (counts.containsKey(t)) {
                counts[t] = counts[t]! + 1;
                if (n.isNotEmpty && !names.contains(n)) names.add(n);
              }
              if (uid.toString() == widget.user.uid) {
                myType = t;
              }
            }
          });
        }

        Widget chip(String type, String emoji) {
          final active = myType == type;
          return InkWell(
            onTap: () => _toggleReaction(type, myType),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: active
                    ? const Color(0x3300C988)
                    : const Color(0x1A9333EA),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: active
                      ? const Color(0xFF00C988)
                      : const Color(0x449333EA),
                ),
              ),
              child: Text(
                '$emoji ${counts[type]}',
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              children: [
                chip('like', '👍'),
                chip('love', '❤️'),
                chip('wow', '😲'),
                chip('sad', '😢'),
              ],
            ),
            if (names.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Reacted by: ${names.take(2).join(', ')}${names.length > 2 ? ' and others' : ''}',
                style: const TextStyle(
                    color: Color(0xFF00C988),
                    fontSize: 11,
                    fontWeight: FontWeight.w600),
              ),
            ],
          ],
        );
      },
    );
  }

  List<Widget> _buildPlaylistWidgets() {
    final List<Widget> widgets = [];
    int playableIdx = 0;

    for (final mod in widget.course.modules) {
      if (mod.isSection) {
        final isBotany = mod.sectionHeader!.contains('উদ্ভিদবিজ্ঞান') ||
            mod.sectionHeader!.toLowerCase().contains('botany');
        widgets.add(
          Container(
            margin: const EdgeInsets.only(top: 8, bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: isBotany
                  ? const Color(0x2200C988)
                  : const Color(0x2206B6D4),
              borderRadius: BorderRadius.circular(6),
              border: Border(
                left: BorderSide(
                  color: isBotany
                      ? const Color(0xFF00C988)
                      : const Color(0xFF06B6D4),
                  width: 3,
                ),
              ),
            ),
            child: Text(
              mod.sectionHeader!,
              style: TextStyle(
                color: isBotany
                    ? const Color(0xFF00C988)
                    : const Color(0xFF06B6D4),
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
        );
        continue;
      }

      final currentIndex = playableIdx;
      final isSelected = currentIndex == _activePlayableIndex;
      final hasVid = mod.videoId.trim().isNotEmpty;

      widgets.add(
        Card(
          color:
              isSelected ? const Color(0x2400C988) : const Color(0xFF12091E),
          margin: const EdgeInsets.only(bottom: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: isSelected
                  ? const Color(0xFF00C988)
                  : const Color(0x339333EA),
            ),
          ),
          child: ListTile(
            dense: true,
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                width: 72,
                height: 42,
                child: hasVid
                    ? Image.network(
                        'https://img.youtube.com/vi/${mod.videoId}/mqdefault.jpg',
                        fit: BoxFit.cover,
                      )
                    : Container(
                        color: const Color(0xFF1E1035),
                        child: const Icon(Icons.picture_as_pdf_rounded,
                            color: Color(0xFFC084FC)),
                      ),
              ),
            ),
            title: Text(
              mod.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style:
                  const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
            ),
            subtitle: Text(
              hasVid ? '▶ Click to Watch' : '📖 Slide Only',
              style: const TextStyle(
                  color: Color(0xFF00C988),
                  fontSize: 11,
                  fontWeight: FontWeight.w600),
            ),
            onTap: () => _loadModule(currentIndex),
          ),
        ),
      );
      playableIdx++;
    }

    return widgets;
  }

  Widget _buildControlDeck({required bool compact}) {
    final maxSlider = _totalSeconds > 0 ? _totalSeconds : 1.0;
    final currentSlider = _currentSeconds.clamp(0.0, maxSlider);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: 12,
        vertical: compact ? 4 : 8,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFF12091E),
        border: Border(
          bottom: BorderSide(color: Color(0x3300C988)),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text(
                _formatDuration(_currentSeconds),
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    thumbShape:
                        const RoundSliderThumbShape(enabledThumbRadius: 6),
                    trackHeight: 3,
                  ),
                  child: Slider(
                    value: currentSlider,
                    min: 0,
                    max: maxSlider,
                    activeColor: const Color(0xFF00C988),
                    inactiveColor: Colors.white24,
                    onChanged: (val) => setState(() => _currentSeconds = val),
                    onChangeEnd: (val) async {
                      _lastPolledSeconds = val;
                      await _controller.seekTo(
                          seconds: val, allowSeekAhead: true);
                      if (_userPaused) {
                        await _controller.pauseVideo();
                      }
                    },
                  ),
                ),
              ),
              Text(
                _formatDuration(_totalSeconds),
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              PopupMenuButton<double>(
                onSelected: _changeSpeed,
                itemBuilder: (_) => [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0]
                    .map((s) => PopupMenuItem(value: s, child: Text('${s}x')))
                    .toList(),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1035),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Text(
                    '${_playbackSpeed}x',
                    style: const TextStyle(
                        color: Color(0xFF00C988),
                        fontWeight: FontWeight.bold,
                        fontSize: 12),
                  ),
                ),
              ),
              Row(
                children: [
                  _circleControl(Icons.replay_5_rounded, () => _skip(-5),
                      size: compact ? 36 : 42),
                  const SizedBox(width: 18),
                  _circleControl(
                    _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    _togglePlayPause,
                    size: compact ? 42 : 50,
                    filled: true,
                  ),
                  const SizedBox(width: 18),
                  _circleControl(Icons.forward_5_rounded, () => _skip(5),
                      size: compact ? 36 : 42),
                ],
              ),
              IconButton(
                icon: Icon(
                  _isFullScreen
                      ? Icons.fullscreen_exit_rounded
                      : Icons.fullscreen_rounded,
                  color: Colors.white,
                ),
                onPressed: _toggleFullScreen,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _circleControl(
    IconData icon,
    VoidCallback onTap, {
    double size = 42,
    bool filled = false,
  }) {
    return Material(
      color: filled ? const Color(0xFF00C988) : const Color(0xFF1E1035),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: filled ? const Color(0xFF00C988) : Colors.white24,
            ),
          ),
          child: Icon(
            icon,
            color: filled ? Colors.black : Colors.white,
            size: size * 0.56,
          ),
        ),
      ),
    );
  }
}
