import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';

const _host = 'https://chat.teamons.com';

/// Same calls as other chat SDKs: configure once, identify the user, open the chat, register the push token.
class TeamOnsChat {
  static String _key = '';
  static String? _userId, _userHash, _name, _email, _phone;
  static String _visitor = '';
  static final ValueNotifier<int> unreadCount = ValueNotifier(0);

  static Future<String> _ensureVisitor() async {
    if (_visitor.isNotEmpty) return _visitor;
    final p = await SharedPreferences.getInstance();
    var v = p.getString('teamons_visitor_id');
    if (v == null) {
      const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
      final r = Random.secure();
      v = List.generate(28, (_) => chars[r.nextInt(chars.length)]).join();
      await p.setString('teamons_visitor_id', v);
    }
    return _visitor = v;
  }

  static Future<void> configure({required String projectKey}) async {
    _key = projectKey;
    await _ensureVisitor();
  }

  /// userHash must come from YOUR server: HMAC-SHA256(project secret, userId), hex.
  static void setUser({String? userId, String? userHash, String? name, String? email, String? phone}) {
    _userId = userId; _userHash = userHash; _name = name; _email = email; _phone = phone;
  }

  static Future<bool> registerPushToken(String token) => _push(token, 'register');
  static Future<bool> unregisterPushToken(String token) => _push(token, 'unregister');

  /// Call on logout.
  static Future<void> reset() async {
    _userId = _userHash = _name = _email = _phone = null;
    final p = await SharedPreferences.getInstance();
    await p.remove('teamons_visitor_id');
    _visitor = '';
    await _ensureVisitor();
    unreadCount.value = 0;
  }

  static Future<bool> _push(String token, String action) async {
    if (_key.isEmpty) throw StateError('Call TeamOnsChat.configure first');
    final r = await http.post(Uri.parse('$_host/api/widget/device'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'projectKey': _key, 'visitorId': await _ensureVisitor(), 'userId': _userId, 'userHash': _userHash,
          'pushToken': token, 'platform': Platform.isIOS ? 'ios' : 'android', 'action': action,
        }));
    return r.statusCode == 200; // 404 no_chat_yet: register again after the chat was opened once
  }

  /// Opens the chat as a full screen page.
  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => Scaffold(body: SafeArea(bottom: false, child: const TeamOnsChatView()))));
}

/// The chat as a widget, if you want it inside your own page or tab.
class TeamOnsChatView extends StatefulWidget {
  const TeamOnsChatView({super.key});
  @override
  State<TeamOnsChatView> createState() => _State();
}

class _State extends State<TeamOnsChatView> {
  WebViewController? _c;

  static void _onMsg(JavaScriptMessage m) {
    try { final j = jsonDecode(m.message); if (j['type'] == 'unread') TeamOnsChat.unreadCount.value = (j['count'] as num).toInt(); } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    TeamOnsChat._ensureVisitor().then((vid) {
      final q = <String, String>{
        'project': TeamOnsChat._key, 'platform': Platform.isIOS ? 'ios' : 'android', 'visitor_id': vid,
        if (TeamOnsChat._userId != null) 'user_id': TeamOnsChat._userId!,
        if (TeamOnsChat._userHash != null) 'user_hash': TeamOnsChat._userHash!,
        if (TeamOnsChat._name != null) 'name': TeamOnsChat._name!,
        if (TeamOnsChat._email != null) 'email': TeamOnsChat._email!,
        if (TeamOnsChat._phone != null) 'phone': TeamOnsChat._phone!,
      };
      final c = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.transparent)
        ..addJavaScriptChannel('TeamOnsAndroid', onMessageReceived: _onMsg) // Android
        ..addJavaScriptChannel('teamons', onMessageReceived: _onMsg) // iOS (webkit.messageHandlers.teamons)
        ..loadRequest(Uri.parse('$_host/embed.html').replace(queryParameters: q));
      if (mounted) setState(() => _c = c);
    });
  }

  @override
  Widget build(BuildContext context) =>
      _c == null ? const Center(child: CircularProgressIndicator()) : WebViewWidget(controller: _c!);
}
