import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'course_data.dart';
import 'main.dart';

typedef DynamicMap = Map<String, dynamic>;

class DeblevateStudioPlayerScreen extends StatefulWidget {
  final CourseItem course;
  final User user;
  final DynamicMap profile;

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
  late final WebViewController _videoWebController;
  late final DatabaseReference _viewerRef;
  Timer? _hudHideTimer;
  Timer? _seekFeedbackTimer;
  Timer? _bufferTimeoutTimer;

  int _activePlayableIndex = 0;
  bool _bridgeReady = false;
  String _pendingVideoId = '';
  bool _isPlaying = false;
  bool _isBuffering = true;
  bool _showControls = true;
  bool _isDraggingSlider = false;
  String? _seekFeedbackText;
  String? _playerErrorText;

  double _playbackSpeed = 1.0;
  String _selectedQuality = 'Auto';
  bool _isFullScreen = false;
  double _currentSeconds = 0;
  double _totalSeconds = 0;
  int _lastSavedSecond = -1;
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

  String get _studentName =>
      (widget.profile['name'] ?? widget.user.displayName ?? 'Student')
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

    _viewerRef =
        _dbRef('live_viewers/${widget.course.key}/${widget.user.uid}');
    _viewerRef.set(true);
    _viewerRef.onDisconnect().remove();

    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..setUserAgent(
        'Mozilla/5.0 (Linux; Android 13; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36',
      )
      ..addJavaScriptChannel(
        'DeblevateBridge',
        onMessageReceived: _handlePlayerMessage,
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (NavigationRequest request) {
            final url = request.url.toLowerCase();
            if (url.startsWith('about:blank') ||
                url.startsWith('https://www.youtube-nocookie.com') ||
                url.startsWith('https://www.youtube.com/embed/') ||
                url.startsWith('https://www.youtube.com/iframe_api') ||
                url.startsWith('https://www.youtube.com/s/player/') ||
                url.startsWith('https://s.ytimg.com/') ||
                url.startsWith('https://i.ytimg.com/') ||
                url.startsWith('https://www.google.com/js/') ||
                url.startsWith('https://googleads.g.doubleclick.net/')) {
              return NavigationDecision.navigate;
            }
            return NavigationDecision.prevent;
          },
        ),
      );

    if (controller.platform is AndroidWebViewController) {
      final androidCtrl = controller.platform as AndroidWebViewController;
      androidCtrl.setMediaPlaybackRequiresUserGesture(false);
    }

    _videoWebController = controller;
    _videoWebController.loadHtmlString(
      _buildCleanEngineHtml(),
      baseUrl: 'https://www.youtube-nocookie.com',
    );

    _loadModule(0);
  }

  String _buildCleanEngineHtml() {
    return r'''
<!DOCTYPE html>
<html>
<head>
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
  <style>
    * { margin: 0; padding: 0; box-sizing: border-box; }
    html, body { width: 100%; height: 100%; background: #000; overflow: hidden; }
    #yt-embed-box { width: 100%; height: 100%; }
  </style>
</head>
<body>
  <div id="yt-embed-box"></div>
  <script src="https://www.youtube.com/iframe_api"></script>
  <script>
    var ytPlayer = null;
    var isReady = false;
    var queuedId = '';

    function sendMsg(obj) {
      if (window.DeblevateBridge) {
        DeblevateBridge.postMessage(JSON.stringify(obj));
      }
    }

    function onYouTubeIframeAPIReady() {
      ytPlayer = new YT.Player('yt-embed-box', {
        width: '100%',
        height: '100%',
        videoId: queuedId || '',
        host: 'https://www.youtube-nocookie.com',
        playerVars: {
          autoplay: 1,
          controls: 0,
          disablekb: 1,
          fs: 0,
          iv_load_policy: 3,
          modestbranding: 1,
          playsinline: 1,
          rel: 0,
          origin: 'https://www.youtube-nocookie.com'
        },
        events: {
          onReady: function(event) {
            isReady = true;
            sendMsg({ type: 'ready' });
            if (queuedId) {
              event.target.loadVideoById(queuedId);
              event.target.playVideo();
            }
          },
          onStateChange: function(event) {
            sendMsg({ type: 'state', state: event.data });
          },
          onError: function(event) {
            sendMsg({ type: 'error', code: event.data });
          }
        }
      });
    }

    function loadVideo(id) {
      queuedId = id || '';
      if (isReady && ytPlayer && typeof ytPlayer.loadVideoById === 'function') {
        if (queuedId) {
          ytPlayer.setPlaybackRate(1.0);
          ytPlayer.loadVideoById(queuedId);
          ytPlayer.playVideo();
        } else {
          ytPlayer.stopVideo();
        }
      }
    }

    function playVideo() {
      if (isReady && ytPlayer && typeof ytPlayer.playVideo === 'function') {
        ytPlayer.playVideo();
        setTimeout(function() {
          if (ytPlayer.getPlayerState && ytPlayer.getPlayerState() !== 1) {
            ytPlayer.playVideo();
          }
        }, 300);
      }
    }

    function pauseVideo() {
      if (isReady && ytPlayer && typeof ytPlayer.pauseVideo === 'function') {
        ytPlayer.pauseVideo();
      }
    }

    function stopVideo() {
      if (isReady && ytPlayer && typeof ytPlayer.stopVideo === 'function') {
        ytPlayer.stopVideo();
      }
    }

    function seekToSec(sec) {
      if (isReady && ytPlayer && typeof ytPlayer.seekTo === 'function') {
        ytPlayer.seekTo(sec, true);
      }
    }

    function setSpeed(rate) {
      if (isReady && ytPlayer && typeof ytPlayer.setPlaybackRate === 'function') {
        ytPlayer.setPlaybackRate(rate);
      }
    }

    function setQuality(q) {
      var map = { '1080p': 'hd1080', '720p': 'hd720', '480p': 'large', '360p': 'medium', 'Auto': 'default' };
      var target = map[q] || 'default';
      if (isReady && ytPlayer) {
        try {
          if (typeof ytPlayer.setPlaybackQualityRange === 'function') {
            ytPlayer.setPlaybackQualityRange(target, target);
          }
          if (typeof ytPlayer.setPlaybackQuality === 'function') {
            ytPlayer.setPlaybackQuality(target);
          }
        } catch (e) {}
      }
    }

    setInterval(function() {
      if (isReady && ytPlayer && typeof ytPlayer.getCurrentTime === 'function') {
        var cur = ytPlayer.getCurrentTime() || 0;
        var dur = ytPlayer.getDuration() || 0;
        sendMsg({ type: 'time', current: cur, duration: dur });
      }
    }, 350);
  </script>
</body>
</html>
''';
  }

  void _startBufferWatchdog() {
    _bufferTimeoutTimer?.cancel();
    _bufferTimeoutTimer = Timer(const Duration(seconds: 10), () {
      if (mounted && _isBuffering && !_isPlaying) {
        setState(() {
          _isBuffering = false;
          _showControls = true;
        });
      }
    });
  }

  void _handlePlayerMessage(JavaScriptMessage message) {
    if (!mounted) return;
    try {
      final data = jsonDecode(message.message) as DynamicMap;
      final type = data['type'];

      if (type == 'ready') {
        _bridgeReady = true;
        if (_pendingVideoId.isNotEmpty) {
          _videoWebController.runJavaScript(
            'loadVideo(${jsonEncode(_pendingVideoId)});',
          );
        }
      } else if (type == 'error') {
        _bufferTimeoutTimer?.cancel();
        final code = (data['code'] as num?)?.toInt() ?? 0;
        setState(() {
          _isPlaying = false;
          _isBuffering = false;
          _showControls = true;
          _playerErrorText =
              'ভিডিওটি লোড করা যায়নি (Error $code)। ইন্টারনেট চেক করে Retry দিন।';
        });
      } else if (type == 'state') {
        final state = (data['state'] as num?)?.toInt() ?? -1;
        setState(() {
          if (state == 1) {
            _bufferTimeoutTimer?.cancel();
            _playerErrorText = null;
            _isPlaying = true;
            _isBuffering = false;
            _scheduleHudHide();
          } else if (state == 2 || state == 0) {
            _bufferTimeoutTimer?.cancel();
            _isPlaying = false;
            _isBuffering = false;
            _showControls = true;
            _hudHideTimer?.cancel();
          } else if (state == 3) {
            _isBuffering = true;
            _startBufferWatchdog();
          } else if (state == 5 || state == -1) {
            _bufferTimeoutTimer?.cancel();
            _isBuffering = false;
            _showControls = true;
          }
        });
      } else if (type == 'time') {
        final cur = (data['current'] as num?)?.toDouble() ?? 0;
        final dur = (data['duration'] as num?)?.toDouble() ?? 0;
        final vid = _currentModule.videoId.trim();

        setState(() {
          if (!_isDraggingSlider) {
            _currentSeconds = cur;
          }
          if (dur > 0) {
            _totalSeconds = dur;
          }
        });

        final secInt = cur.floor();
        if (vid.isNotEmpty &&
            secInt > 5 &&
            secInt % 5 == 0 &&
            secInt != _lastSavedSecond) {
          _lastSavedSecond = secInt;
          _dbRef('users_metadata/${widget.user.uid}/progress/$vid').set(cur);
        }
      }
    } catch (_) {}
  }

  void _scheduleHudHide() {
    _hudHideTimer?.cancel();
    _hudHideTimer = Timer(const Duration(milliseconds: 3500), () {
      if (mounted && _isPlaying && !_isDraggingSlider) {
        setState(() => _showControls = false);
      }
    });
  }

  void _toggleHudVisibility() {
    setState(() => _showControls = !_showControls);
    if (_showControls && _isPlaying) {
      _scheduleHudHide();
    } else {
      _hudHideTimer?.cancel();
    }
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
      _pendingVideoId = vid;
      _playbackSpeed = 1.0;
      _isPlaying = false;
      _isBuffering = !isSlideOnly;
      _showControls = true;
      _playerErrorText = null;
      _currentSeconds = 0;
      _totalSeconds = 0;
      _lastSavedSecond = -1;
      _pendingResumeSeconds = 0;
      _showResumeBanner = false;
      _showSlideViewer = isSlideOnly && sheet.isNotEmpty;
    });

    if (!isSlideOnly) {
      _startBufferWatchdog();
    }

    if (sheet.isNotEmpty && !sheet.contains('/folders/')) {
      final previewUrl =
          sheet.contains('/view') ? sheet.replaceAll('/view', '/preview') : sheet;
      _slideWebController = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..loadRequest(Uri.parse(previewUrl));
    } else {
      _slideWebController = null;
    }

    if (_bridgeReady) {
      await _videoWebController.runJavaScript(
        'loadVideo(${jsonEncode(vid)});',
      );
    }

    if (isSlideOnly) return;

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
      setState(() => _currentSeconds = target);
      await _videoWebController.runJavaScript('seekToSec($target);');
    }
    await _videoWebController.runJavaScript('playVideo();');
    _scheduleHudHide();
  }

  Future<void> _togglePlayPause() async {
    if (_isPlaying) {
      setState(() {
        _isPlaying = false;
        _showControls = true;
      });
      _hudHideTimer?.cancel();
      await _videoWebController.runJavaScript('pauseVideo();');
    } else {
      setState(() {
        _playerErrorText = null;
        _isBuffering = true;
        _showControls = true;
      });
      _startBufferWatchdog();
      if (!_bridgeReady && _pendingVideoId.isNotEmpty) {
        await _videoWebController.loadHtmlString(
          _buildCleanEngineHtml(),
          baseUrl: 'https://www.youtube-nocookie.com',
        );
      } else {
        await _videoWebController.runJavaScript('playVideo();');
      }
    }
  }

  Future<void> _skipBy(int seconds, {bool showBadge = false}) async {
    double target = _currentSeconds + seconds;
    if (target < 0) target = 0;
    if (_totalSeconds > 0 && target > _totalSeconds) target = _totalSeconds;

    setState(() {
      _currentSeconds = target;
      if (showBadge) {
        _seekFeedbackText = seconds > 0 ? '+${seconds}s' : '${seconds}s';
      }
    });

    if (showBadge) {
      _seekFeedbackTimer?.cancel();
      _seekFeedbackTimer = Timer(const Duration(milliseconds: 650), () {
        if (mounted) setState(() => _seekFeedbackText = null);
      });
    } else if (_isPlaying) {
      _scheduleHudHide();
    }

    await _videoWebController.runJavaScript('seekToSec($target);');
  }

  void _openPlayerSettingsSheet() {
    _hudHideTimer?.cancel();
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF12091E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Playback Speed',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: Color(0xFF00C988),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0].map((s) {
                      final active = _playbackSpeed == s;
                      return ChoiceChip(
                        label: Text('${s}x'),
                        selected: active,
                        selectedColor: const Color(0xFF00C988),
                        backgroundColor: const Color(0xFF1E1035),
                        labelStyle: TextStyle(
                          color: active ? Colors.black : Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                        onSelected: (_) async {
                          setState(() => _playbackSpeed = s);
                          setSheetState(() {});
                          await _videoWebController
                              .runJavaScript('setSpeed($s);');
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Video Quality',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: Color(0xFFC084FC),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: ['Auto', '1080p', '720p', '480p', '360p'].map((q) {
                      final active = _selectedQuality == q;
                      return ChoiceChip(
                        label: Text(q),
                        selected: active,
                        selectedColor: const Color(0xFFC084FC),
                        backgroundColor: const Color(0xFF1E1035),
                        labelStyle: TextStyle(
                          color: active ? Colors.black : Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                        onSelected: (_) async {
                          setState(() => _selectedQuality = q);
                          setSheetState(() {});
                          await _videoWebController.runJavaScript(
                            'setQuality(${jsonEncode(q)});',
                          );
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ).whenComplete(() {
      if (_isPlaying) _scheduleHudHide();
    });
  }

  Future<void> _toggleFullScreen() async {
    final nextState = !_isFullScreen;
    setState(() {
      _isFullScreen = nextState;
      _showControls = true;
    });
    if (nextState) {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
    }
    if (_isPlaying) _scheduleHudHide();
  }

  Future<void> _handleBackNavigation() async {
    if (_isFullScreen) {
      await _toggleFullScreen();
      return;
    }
    try {
      await _videoWebController.runJavaScript('stopVideo();');
    } catch (_) {}
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    if (mounted) {
      Navigator.of(context).pop();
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
    _hudHideTimer?.cancel();
    _seekFeedbackTimer?.cancel();
    _bufferTimeoutTimer?.cancel();
    _viewerRef.remove();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    super.dispose();
  }

  Widget _buildNativePlayerBox() {
    final maxSlider = _totalSeconds > 0 ? _totalSeconds : 1.0;
    final sliderVal = _currentSeconds.clamp(0.0, maxSlider);

    return LayoutBuilder(
      builder: (context, constraints) {
        final boxWidth = constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _toggleHudVisibility,
          onDoubleTapDown: (details) {
            final isLeft = details.localPosition.dx < boxWidth / 2;
            _skipBy(isLeft ? -5 : 5, showBadge: true);
          },
          onDoubleTap: () {},
          child: Container(
            color: Colors.black,
            child: Stack(
              fit: StackFit.expand,
              children: [
                AbsorbPointer(
                  child: WebViewWidget(controller: _videoWebController),
                ),
                if (_isBuffering && _playerErrorText == null)
                  const Center(
                    child: CircularProgressIndicator(color: Color(0xFF00C988)),
                  ),
                if (_playerErrorText != null)
                  Container(
                    color: Colors.black87,
                    padding: const EdgeInsets.all(16),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _playerErrorText!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.amberAccent,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 10),
                          ElevatedButton.icon(
                            onPressed: () => _loadModule(_activePlayableIndex),
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('Retry'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF00C988),
                              foregroundColor: Colors.black,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_seekFeedbackText != null)
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.black87,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: const Color(0xFF00C988)),
                      ),
                      child: Text(
                        _seekFeedbackText!,
                        style: const TextStyle(
                          color: Color(0xFF00C988),
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                if (_playerErrorText == null)
                  IgnorePointer(
                    ignoring: !_showControls,
                    child: AnimatedOpacity(
                      opacity: _showControls ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 220),
                      child: Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black87,
                              Colors.black26,
                              Colors.black26,
                              Colors.black87,
                            ],
                            stops: [0.0, 0.25, 0.72, 1.0],
                          ),
                        ),
                        child: SafeArea(
                          top: _isFullScreen,
                          bottom: _isFullScreen,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 6),
                                child: Row(
                                  children: [
                                    if (_isFullScreen) ...[
                                      IconButton(
                                        icon: const Icon(
                                          Icons.arrow_back_rounded,
                                          color: Colors.white,
                                        ),
                                        onPressed: _handleBackNavigation,
                                      ),
                                      Expanded(
                                        child: Text(
                                          _currentModule.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                    ] else
                                      const Spacer(),
                                    InkWell(
                                      onTap: _openPlayerSettingsSheet,
                                      borderRadius: BorderRadius.circular(20),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 5),
                                        decoration: BoxDecoration(
                                          color: Colors.black54,
                                          borderRadius:
                                              BorderRadius.circular(20),
                                          border:
                                              Border.all(color: Colors.white24),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(Icons.tune_rounded,
                                                size: 14,
                                                color: Color(0xFF00C988)),
                                            const SizedBox(width: 5),
                                            Text(
                                              '${_playbackSpeed}x • $_selectedQuality',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _hudCircleButton(
                                    icon: Icons.replay_5_rounded,
                                    size: 44,
                                    onTap: () => _skipBy(-5),
                                  ),
                                  const SizedBox(width: 28),
                                  _hudCircleButton(
                                    icon: _isPlaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    size: 58,
                                    isPrimary: true,
                                    onTap: _togglePlayPause,
                                  ),
                                  const SizedBox(width: 28),
                                  _hudCircleButton(
                                    icon: Icons.forward_5_rounded,
                                    size: 44,
                                    onTap: () => _skipBy(5),
                                  ),
                                ],
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(12, 0, 6, 4),
                                child: Row(
                                  children: [
                                    Text(
                                      _formatDuration(_currentSeconds),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Expanded(
                                      child: SliderTheme(
                                        data: SliderTheme.of(context).copyWith(
                                          thumbShape:
                                              const RoundSliderThumbShape(
                                                  enabledThumbRadius: 6),
                                          overlayShape:
                                              const RoundSliderOverlayShape(
                                                  overlayRadius: 12),
                                          trackHeight: 3,
                                        ),
                                        child: Slider(
                                          value: sliderVal,
                                          min: 0,
                                          max: maxSlider,
                                          activeColor: const Color(0xFF00C988),
                                          inactiveColor: Colors.white30,
                                          onChangeStart: (_) {
                                            _hudHideTimer?.cancel();
                                            setState(() =>
                                                _isDraggingSlider = true);
                                          },
                                          onChanged: (val) {
                                            setState(
                                                () => _currentSeconds = val);
                                          },
                                          onChangeEnd: (val) async {
                                            setState(() =>
                                                _isDraggingSlider = false);
                                            await _videoWebController
                                                .runJavaScript(
                                                    'seekToSec($val);');
                                            if (_isPlaying) _scheduleHudHide();
                                          },
                                        ),
                                      ),
                                    ),
                                    Text(
                                      _formatDuration(_totalSeconds),
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 11,
                                      ),
                                    ),
                                    IconButton(
                                      icon: Icon(
                                        _isFullScreen
                                            ? Icons.fullscreen_exit_rounded
                                            : Icons.fullscreen_rounded,
                                        color: Colors.white,
                                        size: 22,
                                      ),
                                      onPressed: _toggleFullScreen,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _hudCircleButton({
    required IconData icon,
    required double size,
    required VoidCallback onTap,
    bool isPrimary = false,
  }) {
    return Material(
      color: isPrimary ? const Color(0xFF00C988) : Colors.black54,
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
              color: isPrimary ? const Color(0xFF00C988) : Colors.white30,
            ),
          ),
          child: Icon(
            icon,
            color: isPrimary ? Colors.black : Colors.white,
            size: size * 0.58,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mod = _currentModule;
    final hasVideo = mod.videoId.trim().isNotEmpty;
    final hasSheet = mod.sheetUrl.trim().isNotEmpty;
    final isFolder = mod.sheetUrl.contains('/folders/');

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) async {
        if (didPop) return;
        await _handleBackNavigation();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF05020A),
        appBar: _isFullScreen
            ? null
            : AppBar(
                backgroundColor: const Color(0xFF05020A),
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: _handleBackNavigation,
                ),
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                color: const Color(0x3300C988),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        '⚡ Resume from where you left off?',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.bold),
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
            if (hasVideo)
              _isFullScreen
                  ? Expanded(child: _buildNativePlayerBox())
                  : AspectRatio(
                      aspectRatio: 16 / 9,
                      child: _buildNativePlayerBox(),
                    ),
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
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            mod.title,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              StreamBuilder<DatabaseEvent>(
                                stream: _dbRef(
                                        'live_viewers/${widget.course.key}')
                                    .onValue,
                                builder: (context, snap) {
                                  final val = snap.data?.snapshot.value;
                                  final count = (val is Map) ? val.length : 1;
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0x26EF4444),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                          color: Colors.redAccent
                                              .withValues(alpha: 0.5)),
                                    ),
                                    child: Text(
                                      '🔴 $count Watching',
                                      style: const TextStyle(
                                        color: Colors.redAccent,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  );
                                },
                              ),
                              const Spacer(),
                              if (hasSheet) ...[
                                OutlinedButton.icon(
                                  onPressed: () {
                                    if (isFolder) {
                                      openExternalUrl(mod.sheetUrl);
                                    } else {
                                      setState(() =>
                                          _showSlideViewer = !_showSlideViewer);
                                    }
                                  },
                                  icon: Icon(
                                    isFolder
                                        ? Icons.folder_open_rounded
                                        : Icons.visibility_rounded,
                                    size: 16,
                                    color: const Color(0xFFFBBF24),
                                  ),
                                  label: Text(
                                    isFolder
                                        ? 'Open Folder'
                                        : (_showSlideViewer
                                            ? 'Hide Sheet'
                                            : 'View Sheet'),
                                    style: const TextStyle(
                                      color: Color(0xFFFBBF24),
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    side: const BorderSide(
                                        color: Color(0x80FBBF24)),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 6),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                ElevatedButton.icon(
                                  onPressed: () => downloadPdfDirectly(
                                      context, mod.title, mod.sheetUrl),
                                  icon: const Icon(Icons.download_rounded,
                                      size: 16),
                                  label: const Text('PDF',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 11.5)),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF00C988),
                                    foregroundColor: Colors.black,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 6),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 10),
                          StreamBuilder<DatabaseEvent>(
                            stream: _dbRef(
                                    'reactions/${widget.course.key}/$_reactionKey')
                                .onValue,
                            builder: (context, snap) {
                              int likes = 0;
                              int loves = 0;
                              int fires = 0;
                              String? myType;

                              final raw = snap.data?.snapshot.value;
                              if (raw is Map) {
                                raw.forEach((uid, val) {
                                  if (val is Map) {
                                    final t = (val['type'] ?? '').toString();
                                    if (t == 'like') likes++;
                                    if (t == 'love') loves++;
                                    if (t == 'fire') fires++;
                                    if (uid.toString() == widget.user.uid) {
                                      myType = t;
                                    }
                                  }
                                });
                              }

                              Widget reactBtn(
                                  String type, String emoji, int cnt) {
                                final active = myType == type;
                                return InkWell(
                                  onTap: () => _toggleReaction(type, myType),
                                  borderRadius: BorderRadius.circular(20),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: active
                                          ? const Color(0x3300C988)
                                          : Colors.white10,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: active
                                            ? const Color(0xFF00C988)
                                            : Colors.white12,
                                      ),
                                    ),
                                    child: Text(
                                      '$emoji $cnt',
                                      style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                );
                              }

                              return Wrap(
                                spacing: 8,
                                children: [
                                  reactBtn('like', '👍', likes),
                                  reactBtn('love', '❤️', loves),
                                  reactBtn('fire', '🔥', fires),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    if (_showSlideViewer && _slideWebController != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        height: 360,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0x66FBBF24)),
                        ),
                        child: WebViewWidget(controller: _slideWebController!),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      'Course Playlist (${widget.course.playableModules.length} Classes)',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Color(0xFFC084FC),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...List.generate(widget.course.playableModules.length,
                        (idx) {
                      final item = widget.course.playableModules[idx];
                      final isSelected = idx == _activePlayableIndex;
                      final isSlideItem = item.videoId.trim().isEmpty;

                      return Card(
                        color: isSelected
                            ? const Color(0x2600C988)
                            : const Color(0xFF12091E),
                        margin: const EdgeInsets.only(bottom: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: isSelected
                                ? const Color(0xFF00C988)
                                : Colors.white12,
                          ),
                        ),
                        child: ListTile(
                          dense: true,
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor: isSelected
                                ? const Color(0xFF00C988)
                                : const Color(0xFF1E1035),
                            child: Icon(
                              isSlideItem
                                  ? Icons.picture_as_pdf_rounded
                                  : (isSelected
                                      ? Icons.equalizer_rounded
                                      : Icons.play_arrow_rounded),
                              size: 18,
                              color: isSelected ? Colors.black : Colors.white,
                            ),
                          ),
                          title: Text(
                            item.title,
                            style: TextStyle(
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                              color: isSelected
                                  ? const Color(0xFF00C988)
                                  : Colors.white,
                              fontSize: 13,
                            ),
                          ),
                          onTap: () => _loadModule(idx),
                        ),
                      );
                    }),
                    const SizedBox(height: 60),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
// === END OF VIDEO_PLAYER_SCREEN.DART ===
