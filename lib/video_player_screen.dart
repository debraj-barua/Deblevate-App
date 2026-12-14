import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:webview_flutter/webview_flutter.dart';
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
  late final WebViewController _videoWebController;
  late final DatabaseReference _viewerRef;

  int _activePlayableIndex = 0;
  bool _bridgeReady = false;
  String _pendingVideoId = '';
  bool _isFullScreen = false;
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

    _viewerRef =
        _dbRef('live_viewers/${widget.course.key}/${widget.user.uid}');
    _viewerRef.set(true);
    _viewerRef.onDisconnect().remove();

    _videoWebController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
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
                url.startsWith('https://cdn.plyr.io/')) {
              return NavigationDecision.navigate;
            }
            return NavigationDecision.prevent;
          },
        ),
      )
      ..loadHtmlString(
        _buildPlyrHtml(),
        baseUrl: 'https://www.youtube-nocookie.com',
      );

    _loadModule(0);
  }

  String _buildPlyrHtml() {
    return r'''
<!DOCTYPE html>
<html>
<head>
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
  <link rel="stylesheet" href="https://cdn.plyr.io/3.7.8/plyr.css" />
  <style>
    :root {
      --plyr-color-main: #00c988;
      --plyr-video-control-color: #ffffff;
      --plyr-video-control-background-hover: rgba(0, 201, 136, 0.35);
      --plyr-menu-background: rgba(15, 8, 25, 0.98);
      --plyr-menu-color: #ffffff;
      --plyr-range-thumb-background: #00c988;
      --plyr-range-fill-background: #00c988;
    }
    * { margin: 0; padding: 0; box-sizing: border-box; -webkit-tap-highlight-color: transparent; }
    html, body, #player-container, .plyr { width: 100%; height: 100%; background: #000; overflow: hidden; }
    .plyr__video-wrapper iframe { pointer-events: none !important; }
    .plyr__video-wrapper::after { content: ''; position: absolute; inset: 0; z-index: 1; background: transparent; pointer-events: none; }
    .plyr__controls, .plyr__control--overlaid { z-index: 3 !important; }
    .plyr__control--overlaid {
      background: #00c988 !important;
      color: #000 !important;
      width: 56px !important;
      height: 56px !important;
    }
    .plyr__control--overlaid svg { fill: #000 !important; }
    .plyr-seek-symbol-btn {
      background: transparent;
      border: none;
      color: #fff;
      cursor: pointer;
      width: 30px;
      height: 30px;
      display: inline-flex;
      align-items: center;
      justify-content: center;
      border-radius: 50%;
      font-size: 1.15rem;
      flex-shrink: 0;
    }
    .plyr-seek-symbol-btn:active { color: #00c988; transform: scale(1.1); }
  </style>
</head>
<body>
  <div id="player-container"></div>
  <script src="https://cdn.plyr.io/3.7.8/plyr.polyfilled.js"></script>
  <script>
    var plyrInstance = null;

    function sendMsg(obj) {
      if (window.DeblevateBridge) {
        DeblevateBridge.postMessage(JSON.stringify(obj));
      }
    }

    function changeYouTubeQuality(q) {
      var qMap = { 1080: 'hd1080', 720: 'hd720', 480: 'large', 360: 'medium' };
      var target = qMap[q] || 'default';
      try {
        if (plyrInstance && plyrInstance.embed) {
          var yt = plyrInstance.embed;
          if (typeof yt.setPlaybackQualityRange === 'function') yt.setPlaybackQualityRange(target, target);
          if (typeof yt.setPlaybackQuality === 'function') yt.setPlaybackQuality(target);
        }
      } catch (e) {}
    }

    function injectSkipButtons() {
      if (!plyrInstance || !plyrInstance.elements || !plyrInstance.elements.container) return;
      var playBtn = plyrInstance.elements.container.querySelector('[data-plyr="play"]');
      if (playBtn && !document.getElementById('customSeekBack')) {
        var backBtn = document.createElement('button');
        backBtn.id = 'customSeekBack';
        backBtn.className = 'plyr-seek-symbol-btn';
        backBtn.innerHTML = '⟲';
        backBtn.onclick = function(e) {
          e.stopPropagation();
          plyrInstance.currentTime = Math.max(0, plyrInstance.currentTime - 5);
        };

        var fwdBtn = document.createElement('button');
        fwdBtn.id = 'customSeekFwd';
        fwdBtn.className = 'plyr-seek-symbol-btn';
        fwdBtn.innerHTML = '⟳';
        fwdBtn.onclick = function(e) {
          e.stopPropagation();
          plyrInstance.currentTime = Math.min(plyrInstance.duration || 0, plyrInstance.currentTime + 5);
        };

        playBtn.parentNode.insertBefore(backBtn, playBtn);
        playBtn.parentNode.insertBefore(fwdBtn, playBtn.nextSibling);
      }
    }

    function initOrSwitchVideo(id) {
      var container = document.getElementById('player-container');
      if (!id) {
        if (plyrInstance) {
          try { plyrInstance.stop(); } catch (e) {}
        }
        return;
      }

      if (!plyrInstance) {
        container.innerHTML = '<div id="player" data-plyr-provider="youtube" data-plyr-embed-id="' + id + '"></div>';
        plyrInstance = new Plyr('#player', {
          youtube: {
            noCookie: true,
            rel: 0,
            showinfo: 0,
            iv_load_policy: 3,
            modestbranding: 1,
            playsinline: 1,
            enablejsapi: 1
          },
          controls: [
            'play-large',
            'play',
            'progress',
            'current-time',
            'duration',
            'mute',
            'volume',
            'settings',
            'fullscreen'
          ],
          settings: ['quality', 'speed'],
          quality: {
            default: 1080,
            options: [1080, 720, 480, 360],
            forced: true,
            onChange: function(q) { changeYouTubeQuality(q); }
          },
          speed: {
            selected: 1,
            options: [0.5, 0.75, 1, 1.25, 1.5, 1.75, 2]
          },
          fullscreen: { enabled: true, fallback: true, iosNative: false }
        });

        plyrInstance.on('ready', function() {
          plyrInstance.volume = 1.0;
          plyrInstance.muted = false;
          injectSkipButtons();
          changeYouTubeQuality(1080);
          setTimeout(function() { plyrInstance.play(); }, 250);
        });

        plyrInstance.on('play', function() {
          if (plyrInstance.volume < 0.95) plyrInstance.volume = 1.0;
        });

        plyrInstance.on('enterfullscreen', function() {
          sendMsg({ type: 'fullscreen', value: true });
        });

        plyrInstance.on('exitfullscreen', function() {
          sendMsg({ type: 'fullscreen', value: false });
        });
      } else {
        plyrInstance.source = {
          type: 'video',
          sources: [{ src: id, provider: 'youtube' }]
        };
        setTimeout(function() {
          plyrInstance.volume = 1.0;
          plyrInstance.muted = false;
          changeYouTubeQuality(1080);
          plyrInstance.play();
        }, 350);
      }
    }

    function resumeAt(sec) {
      if (plyrInstance) {
        plyrInstance.muted = false;
        plyrInstance.volume = 1.0;
        plyrInstance.currentTime = sec;
        plyrInstance.play();
      }
    }

    function exitFsIfActive() {
      if (plyrInstance && plyrInstance.fullscreen && plyrInstance.fullscreen.active) {
        plyrInstance.fullscreen.exit();
      }
    }

    function stopAll() {
      if (plyrInstance) {
        try { plyrInstance.stop(); } catch (e) {}
      }
    }

    setInterval(function() {
      if (plyrInstance && plyrInstance.playing) {
        sendMsg({ type: 'time', current: plyrInstance.currentTime || 0 });
      }
    }, 1000);

    window.addEventListener('load', function() {
      sendMsg({ type: 'bridge_ready' });
    });
  </script>
</body>
</html>
''';
  }

  void _handlePlayerMessage(JavaScriptMessage message) {
    if (!mounted) return;
    try {
      final data = jsonDecode(message.message) as Map<String, dynamic>;
      final type = data['type'];

      if (type == 'bridge_ready') {
        _bridgeReady = true;
        if (_pendingVideoId.isNotEmpty) {
          _videoWebController.runJavaScript(
            'initOrSwitchVideo(${jsonEncode(_pendingVideoId)});',
          );
        }
      } else if (type == 'fullscreen') {
        final shouldFs = data['value'] == true;
        _setFullScreenState(shouldFs);
      } else if (type == 'time') {
        final cur = (data['current'] as num?)?.toDouble() ?? 0;
        final vid = _currentModule.videoId.trim();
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

  Future<void> _setFullScreenState(bool enable) async {
    if (_isFullScreen == enable) return;
    setState(() => _isFullScreen = enable);
    if (enable) {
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
      _lastSavedSecond = -1;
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

    if (_bridgeReady) {
      await _videoWebController.runJavaScript(
        'initOrSwitchVideo(${jsonEncode(vid)});',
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
      await _videoWebController.runJavaScript('resumeAt($target);');
    } else {
      await _videoWebController.runJavaScript('resumeAt(0);');
    }
  }

  Future<void> _handleBackNavigation() async {
    if (_isFullScreen) {
      try {
        await _videoWebController.runJavaScript('exitFsIfActive();');
      } catch (_) {}
      await _setFullScreenState(false);
      return;
    }
    try {
      await _videoWebController.runJavaScript('stopAll();');
    } catch (_) {}
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    if (mounted) {
      Navigator.of(context).pop();
    }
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
    _viewerRef.remove();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    super.dispose();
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
                  ? Expanded(
                      child: Stack(
                        children: [
                          WebViewWidget(controller: _videoWebController),
                          Positioned(
                            top: 10,
                            left: 12,
                            child: SafeArea(
                              child: CircleAvatar(
                                backgroundColor: Colors.black54,
                                child: IconButton(
                                  icon: const Icon(Icons.arrow_back_rounded,
                                      color: Colors.white),
                                  onPressed: _handleBackNavigation,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : AspectRatio(
                      aspectRatio: 16 / 9,
                      child: WebViewWidget(controller: _videoWebController),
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
                                  final count = raw is Map ? raw.length : 1;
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
}
