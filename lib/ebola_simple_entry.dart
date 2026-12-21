// EBOLAVERSE V08: restore visible companion and EBOLAPE entry; member authorization stays server-verified.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'ebola_member_workspace.dart';
import 'ebola_glass_voice_session.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'ebola_health_auth.dart';

const _red = Color(0xFFD00029);
const _dark = Color(0xFF2A1018);

bool ebolaMemberWebUrl(String value) {
  final u = Uri.tryParse(value);
  return u != null &&
      u.scheme == 'https' &&
      (u.host == 'ebolascan.online' || u.host == 'www.ebolascan.online') &&
      u.userInfo.isEmpty &&
      u.port == 443;
}

bool ebolaMemberDashboardUrl(String value) =>
    ebolaMemberWebUrl(value) && Uri.parse(value).path == '/dashboard.php';

/// Public login/signup and explicit access to existing companion services.
class EbolaSimpleEntry extends StatelessWidget {
  const EbolaSimpleEntry({
    super.key,
    required this.onLogin,
    required this.onSignup,
    this.onGlass,
    this.onEbolape,
  });

  final VoidCallback onLogin;
  final VoidCallback onSignup;
  final VoidCallback? onGlass;
  final VoidCallback? onEbolape;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 48).clamp(0.0, double.infinity).toDouble(),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          height: 124,
                          width: 124,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF6F7),
                            borderRadius: BorderRadius.circular(36),
                            border: Border.all(color: const Color(0xFFF8CFD6)),
                          ),
                          child: Image.asset(
                            'assets/images/EBOLA.png',
                            fit: BoxFit.contain,
                            semanticLabel: 'EBOLA logo',
                            errorBuilder: (_, __, ___) => const Icon(
                              Icons.auto_awesome, size: 60, color: _red),
                          ),
                        ),
                        const SizedBox(height: 24),
                        const Text('EBOLA AI',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: _red, fontSize: 42,
                                height: 1.04, fontWeight: FontWeight.w900,
                                letterSpacing: -1.8)),
                        const SizedBox(height: 8),
                        const Text('AI EMPOWERS EVERYONE',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: _dark, fontSize: 12,
                                letterSpacing: 2, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 28),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            key: const Key('simple-front-login'),
                            onPressed: onLogin,
                            icon: const Icon(Icons.login_outlined, size: 23),
                            label: const Text('Login'),
                            style: FilledButton.styleFrom(
                              backgroundColor: _red,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 19),
                              textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            key: const Key('simple-front-signup'),
                            onPressed: onSignup,
                            icon: const Icon(Icons.person_add_alt_1_outlined, size: 23),
                            label: const Text('Sign Up'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _red,
                              side: const BorderSide(color: _red, width: 1.5),
                              padding: const EdgeInsets.symmetric(vertical: 19),
                              textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                            ),
                          ),
                        ),
                        if (onGlass != null || onEbolape != null) ...[
                          const SizedBox(height: 14),
                          EbolaCompanionAccess(onGlass: onGlass, onEbolape: onEbolape),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Visible, reusable navigation controls (no connection claim or auth bypass).
class EbolaCompanionAccess extends StatelessWidget {
  const EbolaCompanionAccess({super.key, this.onGlass, this.onEbolape,
    this.busy = false});
  final VoidCallback? onGlass, onEbolape;
  final bool busy;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (onGlass != null)
        FilledButton.icon(
          key: const Key('companion-glass-connect'),
          onPressed: busy ? null : onGlass,
          icon: const Icon(Icons.bluetooth_connected),
          label: Text(busy ? 'Verifying member…' : 'AI Glass Connect'),
          style: FilledButton.styleFrom(backgroundColor: _red,
            foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
        ),
      if (onGlass != null && onEbolape != null) const SizedBox(height: 8),
      if (onEbolape != null)
        OutlinedButton.icon(
          key: const Key('companion-ebolape'),
          onPressed: busy ? null : onEbolape,
          icon: const Icon(Icons.flight_takeoff),
          label: const Text('EBOLAPE · Travel & Services'),
          style: OutlinedButton.styleFrom(foregroundColor: _red,
            padding: const EdgeInsets.symmetric(vertical: 14)),
        ),
    ],
  );
}

/// Same WebView handles login/signup and their authenticated web destination.
/// A dashboard URL is navigation, NOT proof of a member session.
/// Native entry requires the pre-existing trusted profile authorization screen.
class EbolaAccountWeb extends StatefulWidget {
  const EbolaAccountWeb({super.key, required this.entry, this.workspace, this.glassVoice,
    this.autoOpenNative = false, this.onEbolape});
  final bool autoOpenNative;
  final VoidCallback? onEbolape;
  final EbolaGlassVoiceSession? glassVoice;
  final EbolaAccountEntry entry;
  final EbolaWorkspaceStart? workspace;
  @override
  State<EbolaAccountWeb> createState() => _EbolaAccountWebState();
}

class _EbolaAccountWebState extends State<EbolaAccountWeb> {
  late final WebViewController _web;
  Timer? _timeout;
  bool _loading = true;
  bool _onDashboard = false;
  bool _openingNative = false;
  bool _autoNativeAttempted = false;
  String? _notice;
  int _generation = 0;
  String? _sessionHost;
  bool _pickerBusy = false, _pickerReady = false, _workspaceBusy = false;
  bool _initialWorkspacePending = true;
  bool _mountFinished = false;

  Uri get _start => widget.workspace != null
      ? Uri.https(_sessionHost ?? 'ebolascan.online', '/dashboard.php')
      : ebolaAccountEntryUri(widget.entry);

  bool _sameSessionHost(String url) => ebolaMemberWebUrl(url) &&
      (_sessionHost == null || Uri.parse(url).host == _sessionHost);

  bool get _visible => mounted && (ModalRoute.of(context)?.isCurrent ?? false);


  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setBackgroundColor(Colors.white)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (request) {
          if (_sameSessionHost(request.url)) return NavigationDecision.navigate;
          // Keep the private upload surface on the cookie's exact host. Do not
          // grant third-party frames direct access to the document selector.
          if (!request.isMainFrame && request.url == 'about:blank') {
            return NavigationDecision.navigate;
          }
          if (request.isMainFrame && mounted) {
            setState(() {
              _notice = 'External or different-host navigation blocked to protect your session. Use the EBOLA website login or Open in browser.';
            });
          }
          return NavigationDecision.prevent;
        },
        onPageStarted: (url) {
          if (!mounted) return;
          widget.glassVoice?.invalidate();
          _generation++;
          setState(() {
            _onDashboard = false;
            _loading = true;
            _notice = null;
          });
          _arm();
        },
        onPageFinished: (url) => unawaited(_finished(url)),
        onWebResourceError: (error) {
          if (error.isForMainFrame == true && mounted) {
            _timeout?.cancel();
            setState(() {
              _loading = false;
              _onDashboard = false;
              _notice = 'The page could not load. Check your internet and retry.';
            });
          }
        },
      ));
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    try {
      final android = _web.platform;
      if (android is AndroidWebViewController) {
        await android.setOnShowFileSelector(_selectFiles);
        _pickerReady = true;
      }
    } catch (_) {
      _pickerReady = false;
    }
    if (!mounted) return;
    _mountFinished = true;
    await _load(_start);
  }

  Future<List<String>> _selectFiles(FileSelectorParams params) async {
    if (!_visible || !_onDashboard || _loading || !_pickerReady ||
        _pickerBusy || params.mode == FileSelectorMode.save) return const [];
    _pickerBusy = true;
    final generation = _generation;
    try {
      final url = await _web.currentUrl();
      if (url == null || !_sameSessionHost(url) || !ebolaMemberDashboardUrl(url) ||
          !_visible || generation != _generation) return const [];
      // WebView's callback does not identify the requesting frame. Use an
      // explicit native confirmation before granting any user-selected URI.
      final approved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Attach to EBOLA AI'),
          content: const Text('Choose photos, video, PDF, 3D or other supported files. '
              'They are added to the existing chat draft. Upload starts when you send.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Choose files')),
          ],
        ),
      );
      if (approved != true || !_visible || generation != _generation ||
          await _web.currentUrl() != url) return const [];
      final values = await pickEbolaDocuments(
        multiple: params.mode == FileSelectorMode.openMultiple);
      if (!_visible || generation != _generation || await _web.currentUrl() != url) return const [];
      return values;
    } on PlatformException {
      if (mounted) setState(() => _notice =
        'Unable to select these files. Choose at most ten files using Android Files.');
      return const [];
    } catch (_) {
      if (mounted) setState(() => _notice = 'File selection unavailable on this device.');
      return const [];
    } finally {
      _pickerBusy = false;
    }
  }

  Future<void> _openWorkspace({required bool gallery}) async {
    if (_workspaceBusy || !_visible || !_onDashboard || _loading) return;
    _workspaceBusy = true;
    final generation = _generation;
    try {
      final url = await _web.currentUrl();
      if (url == null || !_sameSessionHost(url) || !ebolaMemberDashboardUrl(url) ||
          !_visible || generation != _generation) return;
      final opened = await _web.runJavaScriptReturningResult(ebolaOpenChatScript);
      if (opened.toString() != 'true') throw StateError('Chat bar unavailable');
      if (!gallery) return;
      for (var i = 0; i < 40; i++) {
        if (!_visible || _generation != generation || await _web.currentUrl() != url) return;
        final ready = await _web.runJavaScriptReturningResult(ebolaOpenGalleryScript);
        if (ready.toString() == 'true') return;
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
      if (mounted) setState(() => _notice =
        'Secure Gallery is still loading. Open Secure Gallery from the KRISHNA menu after it loads.');
    } catch (_) {
      if (mounted) setState(() => _notice =
        'The existing chat bar or Secure Gallery is unavailable. Check the server page and sign-in.');
    } finally {
      _workspaceBusy = false;
    }
  }

  void _arm() {
    _timeout?.cancel();
    final attempt = _generation;
    _timeout = Timer(const Duration(seconds: 45), () {
      if (!mounted || attempt != _generation) return;
      setState(() {
        _loading = false;
        _notice = 'The website is taking longer than expected. Retry if needed.';
      });
    });
  }

  Future<void> _load(Uri uri) async {
    if (!mounted || !_mountFinished || !_sameSessionHost(uri.toString())) return;
    _generation++;
    setState(() {
      _loading = true;
      _onDashboard = false;
      _notice = null;
    });
    _arm();
    try {
      await _web.loadRequest(uri);
    } catch (_) {
      if (!mounted) return;
      _timeout?.cancel();
      setState(() {
        _loading = false;
        _notice = 'Unable to open the EBOLA website. Please retry.';
      });
    }
  }

  Future<void> _finished(String url) async {
    final run = _generation;
    if (!mounted || !ebolaMemberWebUrl(url)) return;
    try {
      if (await _web.currentUrl() != url || !mounted || run != _generation) return;
      _timeout?.cancel();
      setState(() {
        _loading = false;
        _onDashboard = ebolaMemberDashboardUrl(url);
        if (_onDashboard) {
          _sessionHost = Uri.parse(url).host;
          if (!_pickerReady) _notice = 'File selection is unavailable here. Use the supported Android APK.';
        }
      });
      if (_onDashboard) widget.glassVoice?.bind(_web);
      if (_onDashboard && _initialWorkspacePending && widget.workspace != null) {
        _initialWorkspacePending = false;
        if (widget.workspace != EbolaWorkspaceStart.dashboard) {
          unawaited(_openWorkspace(gallery: widget.workspace == EbolaWorkspaceStart.gallery));
        }
      }
      // Just once at initial entry, verify the native member profile. Never
      // treat a dashboard URL alone as a verified member or interrupt voice/chat.
      if (_onDashboard && widget.autoOpenNative && widget.workspace == null &&
          widget.glassVoice == null && !_autoNativeAttempted && !_openingNative) {
        _autoNativeAttempted = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _visible && run == _generation) unawaited(_openNative());
        });
      }
    } catch (_) {
      if (!mounted || run != _generation) return;
      _timeout?.cancel();
      setState(() {
        _loading = false;
        _notice = 'Unable to confirm the current page. Retry if needed.';
      });
    }
  }

  Future<void> _openDashboard() async {
    String? current;
    try { current = await _web.currentUrl(); } catch (_) {}
    final host = _sessionHost ?? (current != null && ebolaMemberWebUrl(current)
        ? Uri.parse(current).host : 'ebolascan.online');
    await _load(Uri.https(host, '/dashboard.php'));
  }

  Future<void> _retry() async {
    // Never replay an unknown POST (signup or OTP). Open the initial GET entry.
    await _load(_sessionHost != null && widget.workspace == null
      ? Uri.https(_sessionHost!, '/login.php') : _start);
  }

  Future<void> _openBrowser() async {
    try {
      if (await launchUrl(_start, mode: LaunchMode.externalApplication)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Continue in the browser. Browser and app sessions may be separate.'),
          ));
        }
        return;
      }
    } catch (_) {}
    if (mounted) setState(() => _notice = 'Could not open the phone browser.');
  }

  Future<void> _openNative() async {
    if (!_visible || widget.workspace != null || _openingNative || !_onDashboard || _loading) return;
    _autoNativeAttempted = true;
    setState(() => _openingNative = true);
    try {
      final current = await _web.currentUrl();
      if (!_visible || current == null || !_sameSessionHost(current) || !ebolaMemberDashboardUrl(current) || _loading) return;
      final host = Uri.parse(current).host;
      final member = await Navigator.of(context).push<EbolaHealthSession>(
        MaterialPageRoute(builder: (_) => EbolaHealthAuth(profileOnly: true, profileHost: host)),
      );
      if (!_visible) return;
      if (member != null) {
        // The existing authorization route parses a server-verified identity.
        Navigator.of(context).pop(member);
      } else {
        setState(() => _notice = 'Website access remains open. AI Glass requires a verified member profile.');
      }
    } catch (_) {
      if (mounted) setState(() => _notice = 'Member verification unavailable. The website remains open.');
    } finally {
      if (mounted) setState(() => _openingNative = false);
    }
  }

  @override
  void dispose() {
    widget.glassVoice?.close();
    _timeout?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(_onDashboard ? 'EBOLA Dashboard'
        : widget.entry == EbolaAccountEntry.signup ? 'Sign Up' : 'Login'),
      actions: [
        if (_onDashboard) ...[
          IconButton(
            tooltip: 'Open Secure Gallery',
            onPressed: _loading ? null : () => unawaited(_openWorkspace(gallery: true)),
            icon: const Icon(Icons.folder_special_outlined),
          ),
          if (widget.workspace == null)
          IconButton(
            tooltip: 'Open AI Glass and companion services',
            onPressed: _openingNative || _loading ? null : () => unawaited(_openNative()),
            icon: const Icon(Icons.visibility_outlined),
          ),
        ],
        PopupMenuButton<String>(
          tooltip: 'Account page options',
          onSelected: (value) {
            if (value == 'dashboard') unawaited(_openDashboard());
            if (value == 'chat') unawaited(_openWorkspace(gallery: false));
            if (value == 'gallery') unawaited(_openWorkspace(gallery: true));
            if (value == 'browser') unawaited(_openBrowser());
            if (value == 'retry') unawaited(_retry());
          },
          itemBuilder: (_) => [
            if (_onDashboard) const PopupMenuItem(value: 'chat', child: Text('KRISHNA AI / Floating Chat')),
            if (_onDashboard) const PopupMenuItem(value: 'gallery', child: Text('Secure Gallery')),
            const PopupMenuItem(value: 'dashboard', child: Text('Open dashboard')),
            PopupMenuItem(value: 'retry', child: Text('Return to login / signup')),
            PopupMenuItem(value: 'browser', child: Text('Open in browser')),
          ],
        ),
      ],
    ),
    body: SafeArea(
      child: Column(children: [
        if (_loading) const LinearProgressIndicator(color: _red),
        if (_onDashboard && widget.workspace == null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            child: EbolaCompanionAccess(
              onGlass: () => unawaited(_openNative()),
              onEbolape: widget.onEbolape,
              busy: _openingNative || _loading,
            ),
          ),
        if (_notice != null)
          Material(
            color: const Color(0xFFFFF1F3),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_notice!, style: const TextStyle(color: _dark)),
                  Wrap(spacing: 8, children: [
                    TextButton(onPressed: () => unawaited(_retry()), child: const Text('Retry')),
                    TextButton(onPressed: () => unawaited(_openBrowser()), child: const Text('Open in browser')),
                    TextButton(onPressed: () => setState(() => _notice = null), child: const Text('Dismiss')),
                  ]),
                ],
              ),
            ),
          ),
        Expanded(child: WebViewWidget(controller: _web)),
      ]),
    ),
  );
}
