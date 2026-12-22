import 'ebola_contextual_workspace.dart';
import 'ebola_my_ai_account_screen.dart'; // EBOLA_MY_AI_ACCOUNT_V1
import 'ebola_aion_home_v2.dart'; // EBOLA_HOME_V2_WIRED
// EBOLA AION / EBOLAPE — Red & White Companion Shell
// UI integration module. It does not claim OEM device connection or encryption.
// Device operations remain in the existing EbolaAionCameraProbe widget.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'ebola_aion_camera_probe.dart';
import 'ebola_chehra360_scan.dart';
import 'ebola_health_auth.dart';
import 'ebola_referral_card.dart';
import 'ebola_voice_screen.dart';
import 'ebola_spatial_intelligence.dart';
import 'ebola_simple_entry.dart';
import 'ebola_member_workspace.dart';

const Color _red = Color(0xFFD00029);
const Color _darkRed = Color(0xFF94001E);
const Color _paper = Color(0xFFFFFFFF);
const Color _ink = Color(0xFF24272B);

void main() => runApp(const EbolaAionRedWhiteApp());

class EbolaAionRedWhiteApp extends StatelessWidget {
  const EbolaAionRedWhiteApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'EBOLAVERSE',
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: _paper,
      colorScheme: ColorScheme.fromSeed(seedColor: _red, primary: _red,
        surface: Colors.white),
      navigationBarTheme: NavigationBarThemeData(iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(color: states.contains(WidgetState.selected) ? _red : _ink))),
      appBarTheme: const AppBarTheme(backgroundColor: Color(0xFFD00029),
        foregroundColor: Colors.white, elevation: 0),
    ),
    home: const _MemberLanding(),
  );
}

// The protected native companion is reached only after member verification.
class _MemberLanding extends StatefulWidget {
  const _MemberLanding();
  @override State<_MemberLanding> createState() => _MemberLandingState();
}

class _MemberLandingState extends State<_MemberLanding> {
  bool _opening = false;
  void _openEbolape() {
    if (!mounted) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const _WebPage(title: 'EBOLAPE', url: 'https://www.ebolape.com')));
  }

  Future<void> _enter(EbolaAccountEntry entry, {bool openGlass = false}) async {
    if (_opening) return;
    _opening = true;
    try {
      final member = await Navigator.of(context).push<EbolaHealthSession>(
        MaterialPageRoute(builder: (_) => EbolaAccountWeb(entry: entry,
          autoOpenNative: true, onEbolape: _openEbolape)));
      if (!mounted || member == null) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(builder: (_) => _Shell(initialMember: member, initialGlass: openGlass)));
    } finally { _opening = false; }
  }

  @override Widget build(BuildContext context) => EbolaSimpleEntry(
    onLogin: () => unawaited(_enter(EbolaAccountEntry.login)),
    onSignup: () => unawaited(_enter(EbolaAccountEntry.signup)),
    onGlass: () => unawaited(_enter(EbolaAccountEntry.login, openGlass: true)),
    onEbolape: _openEbolape,
  );
}

class _Shell extends StatefulWidget {
  const _Shell({required this.initialMember, this.initialGlass = false});
  final bool initialGlass;
  final EbolaHealthSession initialMember;
  @override State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> with WidgetsBindingObserver {
  int _tab = 0;
  EbolaHealthSession? _member;
  String _memberStatus = 'Login, create an account or continue your existing session.';
  bool _memberLoading = false;
  Future<void> _syncMember([EbolaAccountEntry entry = EbolaAccountEntry.session]) async {
    if (_memberLoading) return;
    setState(() { _memberLoading = true; _member = null; });
    try {
      final result = await Navigator.of(context).push<EbolaHealthSession>(
        MaterialPageRoute(builder: (_) => EbolaHealthAuth(profileOnly:true, entry:entry)));
      if (!mounted) return;
      setState(() { _member = result; _memberStatus = result == null
        ? 'Account not verified. Sign in and sync again.' : 'Verified from users table at last sync.'; });
    } finally { if (mounted) setState(() => _memberLoading = false); }
  }
  void _forgetMember() {
    if (_member != null) setState(() { _member = null; _memberStatus = 'Sync account to refresh your identity.'; });
  }
  Widget _memberCard() => _Panel(children:[
    EbolaMemberEntryCard(
      verified: _member != null,
      busy: _memberLoading,
      status: _memberStatus,
      onLogin: () => unawaited(_syncMember(EbolaAccountEntry.login)),
      onSignup: () => unawaited(_syncMember(EbolaAccountEntry.signup)),
      onEnter: () {
        if (_member == null) {
          unawaited(_syncMember());
        } else {
          _web('My member dashboard', 'https://ebolascan.online/dashboard.php');
        }
      },
    ),
    const SizedBox(height:8),
    if (_member != null) ...[
      Text(_member!.fullName, style:const TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
      EbolaReferralCard(member: _member),
      if (_member!.sponsorCode?.isNotEmpty == true) Text('Sponsor: ${_member!.sponsorCode}'),
      if (_member!.shopName?.isNotEmpty == true) Text('Shop: ${_member!.shopName}'),
      Text('PAN: ${_member!.panStatus ?? "Status unavailable"}'),
      Text('Aadhaar: ${_member!.aadhaarStatus ?? "Status unavailable"}'),
    ],
    if (_member != null) ...[
      const SizedBox(height:8),
      _PrimaryAction(label:'REFRESH ACCOUNT SESSION', icon:Icons.sync,
        onTap: () { if (!_memberLoading) unawaited(_syncMember()); }),
    ],
    TextButton.icon(onPressed:()=>_web('Secure KYC','https://ebolascan.online/share2mine.php'),
      icon:const Icon(Icons.verified_user_outlined),label:const Text('Open secure KYC / onboarding')),
    TextButton.icon(onPressed:()=>_web('My member dashboard','https://ebolascan.online/dashboard.php'),
      icon:const Icon(Icons.person_outline),label:const Text('Open my account / profile')),
  ]);
  Future<void> _openHealth(String mode) async {
    _forgetMember();
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => EbolaChehra360Scan(initialMode:mode)));
  }

  bool _cameraOpened = false;
  bool _cameraVisible = false;
  final DateTime _started = DateTime.now();
  DateTime? _sessionEnded;
  Timer? _ticker;
  StreamSubscription<BluetoothAdapterState>? _btListener;
  final List<String> _activity = [];
  bool _tracking = true;
  Duration get _duration => (_sessionEnded ?? DateTime.now()).difference(_started);
  @override void initState() {
    super.initState();
    _member = widget.initialMember;
    _memberStatus = 'Verified from member profile at entry.';
    // The direct Glass shortcut arrives ONLY with a freshly verified member.
    // Reuse the original single SDK owner; no alternate scanner or connection.
    if (widget.initialGlass) {
      _cameraOwner = widget.initialMember.userCode;
      _cameraOpened = true;
      _cameraVisible = true;
    }
    WidgetsBinding.instance.addObserver(this);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _tracking && _tab == 0) setState(() {});
    });
    _event('App session started');
    _btListener = FlutterBluePlus.adapterState.listen((state) {
      if (state == BluetoothAdapterState.on) _event('Bluetooth available');
    }, onError: (Object error) => _event('Bluetooth status unavailable: $error'));
  }
  void _event(String message) {
    if (!mounted) return;
    setState(() {
      _activity.insert(0, '${DateTime.now().toLocal().toIso8601String().substring(11,19)}  $message');
      if (_activity.length > 35) _activity.removeLast();
    });
  }
  @override void didChangeAppLifecycleState(AppLifecycleState state) {
    if(state==AppLifecycleState.paused || state==AppLifecycleState.detached) _forgetMember();
  }
  @override void dispose() { WidgetsBinding.instance.removeObserver(this); _ticker?.cancel(); _btListener?.cancel(); super.dispose(); }
  String _fmt(Duration d) {
    final h=d.inHours.toString().padLeft(2,'0');
    final m=(d.inMinutes%60).toString().padLeft(2,'0');
    final s=(d.inSeconds%60).toString().padLeft(2,'0');
    return '$h:$m:$s';
  }
  String? _cameraOwner;
  bool _cameraEntryBusy = false;
  Future<void> _openCamera() async {
    if (_cameraEntryBusy || _memberLoading) return;
    _cameraEntryBusy = true;
    try {
      await _syncMember();
      if (!mounted || _member == null) return;
      if (_cameraOwner != null && _cameraOwner != _member!.userCode) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(
          'Account changed. Close the app and use the correct member account. Camera session not opened.')));
        return;
      }
      _cameraOwner = _member!.userCode;
    } finally { _cameraEntryBusy = false; }
    _event('Opened native glasses camera controls');
    setState(() { _cameraOpened = true; _cameraVisible = true; });
  }
  void _web(String title, String url) {
    _forgetMember();
    _event('Opened $title');
    final target = Uri.tryParse(url);
    if (target != null && !target.hasQuery && ebolaMemberWebUrl(url) &&
        ['/dashboard.php', '/mainchatbar.php', '/krishna.php'].contains(target.path)) {
      _workspace(target.path == '/dashboard.php'
          ? EbolaWorkspaceStart.dashboard : EbolaWorkspaceStart.chat);
      return;
    }
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _WebPage(title: title, url: url)));
  }
  void _workspace(EbolaWorkspaceStart start) {
    _forgetMember();
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => EbolaAccountWeb(entry: EbolaAccountEntry.login, workspace: start)));
  }
  @override Widget build(BuildContext context) {
    final pages = [
      EbolaAionHomeV2(
        onGlasses: _openCamera,
        onMainchat: () => _web('EBOLA AI', 'https://ebolascan.online/mainchatbar.php'),
        onDashboard: () => _web('Dashboard', 'https://ebolascan.online/dashboard.php'),
        onService: _homeService,
        sessionDuration: _fmt(_duration),
        memberCard: _memberCard(),
      ), _commercePage(), _studioPage(), _healthPage(), _vaultPage(),
    ];
    final dashboard = Scaffold(
      appBar: AppBar(toolbarHeight: 74, titleSpacing: 14,
        title: const Row(children: [
          _RoundBrand(), SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text('EBOLAVERSE', style: TextStyle(fontSize: 21,
              fontWeight: FontWeight.w900, letterSpacing: .4)),
              Text('AI EMPOWERS EVERYONE', style: TextStyle(fontSize: 10,
                letterSpacing: 1.4))])),
        ]),
        actions: [IconButton(tooltip:'EBOLA VOICE', onPressed:_openEbolaVoice, icon:const Icon(Icons.phone_in_talk)),
          IconButton(tooltip:'KRISHNA AI', onPressed: () => _web(
          'KRISHNA AI','https://ebolascan.online/krishna.php'),
          icon: const Icon(Icons.auto_awesome))],
      ),
      body: SafeArea(child: pages[_tab]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) {
          setState(() => _tab=index);
          _event('Opened ${['Device','EBOLAPE','EBOLAVERSE','Health','Vault'][index]} tab');
        },
        indicatorColor: const Color(0xFFFFE5EA),
        backgroundColor: const Color(0xFFFFFFFF),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(color: states.contains(WidgetState.selected) ? _red : _ink, fontSize: 10, fontWeight: states.contains(WidgetState.selected) ? FontWeight.bold : FontWeight.normal)),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.visibility_outlined),
            selectedIcon: Icon(Icons.visibility), label:'Home'),
          NavigationDestination(icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront), label:'EBOLAPE'),
          NavigationDestination(icon: Icon(Icons.view_in_ar_outlined),
            selectedIcon: Icon(Icons.view_in_ar), label:'Verse'),
          NavigationDestination(icon: Icon(Icons.favorite_outline), selectedIcon: Icon(Icons.favorite), label:'Health'),
          NavigationDestination(icon: Icon(Icons.lock_outline),
            selectedIcon: Icon(Icons.lock), label:'Vault'),
        ],
      ),
    );
    // A single SDK owner survives navigation within the app session.
    return IndexedStack(index: _cameraVisible ? 1 : 0, children: [
      dashboard,
      if (_cameraOpened)
        EbolaAionCameraProbe(active: _cameraVisible, ownerCode: _cameraOwner,
          onClose: () => setState(() => _cameraVisible = false))
      else
        const SizedBox.shrink(),
    ]);
  }

  void _openMyAiAccount() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const EbolaMyAiAccountScreen()));
  }

  Future<void> _openPrivateVault([String mode = 'photo']) async {
    final uri = Uri.https('www.ebolascan.online', '/relay/secure/camera_vault.php', {'mode':mode});
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Open EBOLA Private Vault in your phone browser.')));
  }

  void _openEbolaVoice() {
    _forgetMember();
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (voiceContext) => EbolaVoiceScreen(
        onGlass: () {
          Navigator.of(voiceContext).pop();
          _openCamera();
        },
        onKrishna: () => _web('KRISHNA AI', 'https://ebolascan.online/krishna.php'),
        onAccount: _openMyAiAccount,
        onWallet: () => _web('Wallet', 'https://ebolascan.online/deposit.php'),
        onMarketplace: _openVerse,
      ),
    ));
  }

  void _homeService(String title) {
    if (title == 'EBOLA VOICE') { _openEbolaVoice(); return; }
    if (title == 'Private Vault') { setState(() => _tab=4); return; }
    // Keep the original local camera gallery distinct from the encrypted server gallery.
    if (title == 'Gallery') { _openCamera(); return; }
    if (title == 'Secure Gallery') { _workspace(EbolaWorkspaceStart.gallery); return; }
    if (title == 'XR Education') { _web('XR Education', 'https://ebolascan.online/xreducation.php'); return; }
    if (title == 'Face AI') { unawaited(_openHealth('face')); return; }
    if (title == 'Drive360') { unawaited(_openHealth('driver')); return; }
    if (title == 'Mirror360') { unawaited(_openHealth('mirror')); return; }
    if (title == 'Health Reports') { _web('My private health reports','https://ebolascan.online/ai/health/dashboard.php'); return; }
    if (title == 'Health') { setState(() => _tab = 3); return; }
    if (title == 'EBOLAVERSE') { setState(() => _tab = 2); return; }
    if (title == 'My AI Account') { _forgetMember(); _openMyAiAccount(); return; }
    const known = <String, String>{
      'EBOLAPE': 'https://www.ebolape.com',
      'EBOLAPE Flight': 'https://www.ebolape.com',
      'EBOLAPE Hotel': 'https://www.ebolape.com',
      'EBOLAPE Bus': 'https://www.ebolape.com',
      'EBOLAPE Rail': 'https://www.ebolape.com',
      'EBOLAPE Recharge': 'https://www.ebolape.com',
      'EBOLAPE Money Transfer': 'https://www.ebolape.com',
      'EBOLAPE Utility Bill': 'https://www.ebolape.com',
      'EBOLAPE Shop': 'https://www.ebolape.com',
      'Video Studio': 'https://ebolascan.online/videoaiworkforce.php',
      'Developer AI': 'https://ebolascan.online/developers/index.php',
      'Products List': 'https://ebolascan.online/aion/marketplace.php',
      'Agentic AI': 'https://ebolascan.online/ai/my_ai_account.php?tab=business_os',
      '6 Directors': 'https://ebolascan.online/ai/my_ai_account.php?tab=business_os',
      '30 Managers': 'https://ebolascan.online/ai/my_ai_account.php?tab=business_os',
      'AI Agents': 'https://ebolascan.online/ai/my_ai_account.php?tab=agents',
      'Google Automation': 'https://ebolascan.online/ai/my_ai_account.php?tab=google',
      'WhatsApp Automation': 'https://ebolascan.online/ai/my_ai_account.php?tab=whatsappcommerce',
      'Wallet': 'https://ebolascan.online/deposit.php',
      'EBOLA Hotel': 'https://ebolascan.online/arvrmarketplace.php',
      'EBOLA Restaurant': 'https://ebolascan.online/arvrmarketplace.php',
      'EBOLA Shop': 'https://ebolascan.online/arvrmarketplace.php',
      'EBOLA Home / Stay': 'https://ebolascan.online/arvrmarketplace.php',
      'Topstep Trading': 'https://ebolascan.online/ai/my_ai_account.php?tab=trading',
      'AI Memory': 'https://ebolascan.online/krishna.php',
      'Settings': 'https://ebolascan.online/dashboard.php',
      'Referral / MLM': 'https://ebolascan.online/dashboard.php',
      'Translate': 'https://ebolascan.online/krishna.php',
      'Nearby': 'https://ebolascan.online/krishna.php',
      'Students AI Teaching': 'https://ebolascan.online/krishna.php',
      'Blind Assist': 'https://ebolascan.online/krishna.php',
      'Facebook Automation': 'https://ebolascan.online/ai/my_ai_account.php?tab=automation',
    };
    final url = known[title];
    if (url != null) {
      _web(title, url);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('$title: dedicated authenticated page is not wired yet'),
      ));
    }
  }
  Widget _devicePage() => ListView(padding: const EdgeInsets.all(16),children: [
    const _SectionHeader(title:'DEVICE COMMAND CENTRE',
      subtitle:'V03 Pro • AIMB-G2 Pro • Camera & Voice', icon:Icons.visibility),
    _Panel(children: [
      const Row(children:[Icon(Icons.bluetooth_searching,color:_red),
        SizedBox(width:8), Expanded(child: Text('Your device connection status',
        style: TextStyle(fontWeight:FontWeight.bold,fontSize:16)))]),
      const SizedBox(height:12),
      _StateRow(Icons.sensors, 'Camera BLE',
        'Not verified in this dashboard — open hardware controls'),
      _StateRow(Icons.battery_unknown, 'Glasses battery',
        'Read from connected device; no estimated percentage'),
      _StateRow(Icons.camera_alt_outlined, 'Capture status',
        'Photo / video requires verified OEM camera connection'),
      const SizedBox(height:10),
      _PrimaryAction(label:'OPEN LIVE CAMERA & BLE CONTROLS',
        icon:Icons.bluetooth_connected, onTap:_openCamera),
      const SizedBox(height:6),
      const Text('Live Scan, Connect, Battery, Photo, Video and Voice are in '
        'the existing hardware test screen.',
        style:TextStyle(fontSize:12,color:Color(0xFF666666))),
    ]),
    const SizedBox(height:14),
    _Panel(children:[
      const _MiniTitle(Icons.grid_view_rounded, 'QUICK ACTIONS'),
      const SizedBox(height:10),
      _ActionGrid(items:[
        _Action('Detect Glass',Icons.bluetooth_searching,_openCamera),
        _Action('Connect',Icons.link,_openCamera),
        _Action('Take Photo',Icons.photo_camera,_openCamera),
        _Action('Start Video',Icons.videocam,_openCamera),
        _Action('Voice Command',Icons.mic,_openCamera),
        _Action('Download Media',Icons.download,_openCamera),
      ]),
      const SizedBox(height:8),
      const Text('All hardware actions open the existing real device probe; '
        'they do not claim successful capture.',
        style:TextStyle(fontSize:12,color:Color(0xFF666666))),
    ]),
    const SizedBox(height:14),
    _Panel(children:[
      const _MiniTitle(Icons.timer_outlined,'APP SESSION TIMER'),
      const SizedBox(height:10),
      Text(_fmt(_duration),style:const TextStyle(fontWeight:FontWeight.w900,
        fontSize:38,color:_darkRed,letterSpacing:2)),
      Text('Started: ${_started.toLocal().toString().substring(0,19)}',
        style:const TextStyle(fontSize:12)),
      Text(_tracking ? 'App session active' : 'Session ended',
        style: TextStyle(color:_tracking ? Colors.green[800] : Colors.grey[700])),
      if (_tracking) Align(alignment:Alignment.centerRight,
        child:TextButton.icon(onPressed:(){
          setState(() { _sessionEnded=DateTime.now();_tracking=false; });
          _event('App session ended');
        },icon:const Icon(Icons.stop_circle_outlined),label:const Text('End session'))),
      const Text('Tracks this app session only, not KRISHNA server processing '
        'or hardware camera recording time.',style:TextStyle(fontSize:11,
        color:Color(0xFF666666))),
    ]),
    const SizedBox(height:14),
    _Panel(children:[
      const _MiniTitle(Icons.list_alt,'APP ACTIVITY TIMELINE'),
      const SizedBox(height:8),
      for(final event in _activity.take(8)) Padding(
        padding:const EdgeInsets.symmetric(vertical:6),
        child:Row(children:[const Icon(Icons.circle,size:8,color:_red),
          const SizedBox(width:10),Expanded(child:Text(event,
            style:const TextStyle(fontSize:12)))])),
      const Text('Detailed BLE and capture logs are inside Hardware Controls.',
        style:TextStyle(fontSize:11,color:Color(0xFF777777))),
    ]),
  ]);

  Widget _merchantWalletPanel() => _Panel(children:[
    const _MiniTitle(Icons.account_balance_wallet_outlined, 'DEPOSIT & MERCHANT ACTIVATION'),
    const SizedBox(height:8),
    const Text('Same EBOLA wallet and subscription account. Active plan + 3 lifetime Relief purchases unlock website onboarding.'),
    const SizedBox(height:8),
    _ActionGrid(items:[
      _Action('Deposit',Icons.account_balance_wallet_outlined,()=>_web('Deposit','https://ebolascan.online/deposit.php')),
      _Action('Activate / Top-up',Icons.bolt,()=>_web('Activate / Top-up','https://ebolascan.online/deposit.php?tab=topup')),
      _Action('Activate Subscription',Icons.verified_outlined,()=>_web('Subscription Packages','https://ebolascan.online/deposit.php?tab=subscription')),
      _Action('Buy Relief',Icons.shopping_bag_outlined,()=>_web('Buy EBOLA Relief','https://ebolascan.online/deposit.php?tab=relief')),
      _Action('Merchant Status',Icons.fact_check_outlined,()=>_web('Merchant Status','https://ebolascan.online/relay/marketplace_merchant_status.php?view=html')),
    ]),
  ]);

  Widget _commercePage() => ListView(padding:const EdgeInsets.all(16),children:[
    const _SectionHeader(title:'EBOLAPE.COM',
      subtitle:'Commerce • Travel • Payments • AI Services',icon:Icons.shopping_bag),
    _GradientHero(title:'ONE PLATFORM FOR EVERYDAY BUSINESS',
      subtitle:'Shop • Hotels • Travel • Recharge • Wallet • QR • AI',
      icon:Icons.storefront),
    const SizedBox(height:14),
    _Panel(children:[
      const _MiniTitle(Icons.apps, 'EBOLAPE SERVICES'),
      const SizedBox(height:8),
      _ActionGrid(items:[
        _Action('Shop',Icons.shopping_cart_outlined,()=>_web('EBOLAPE Shop','https://www.ebolape.com')),
        _Action('Hotel',Icons.hotel_outlined,()=>_web('EBOLAPE Hotels','https://www.ebolape.com')),
        _Action('Flights',Icons.flight_outlined,()=>_web('EBOLAPE Flights','https://www.ebolape.com/flight-booking')),
        _Action('Recharge',Icons.phone_android,()=>_web('EBOLAPE Recharge','https://www.ebolape.com')),
        _Action('QR',Icons.qr_code_2,()=>_web('EBOLAPE','https://www.ebolape.com')),
        _Action('Wallet',Icons.account_balance_wallet_outlined,()=>_web('EBOLAPE Wallet','https://www.ebolape.com')),
        _Action('KRISHNA AI',Icons.auto_awesome,()=>_web('KRISHNA AI','https://ebolascan.online/krishna.php')),
        _Action('Media',Icons.perm_media_outlined,()=>setState(()=>_tab=2)),
      ]),
      const SizedBox(height:8),
      const Text('Services open the website; transactions and login require '
        'their existing server implementation.',
        style:TextStyle(fontSize:12,color:Color(0xFF777777))),
    ]),
    const SizedBox(height:12),
    _merchantWalletPanel(),
    const SizedBox(height:12),
    _PrimaryAction(label:'OPEN EBOLAPE.COM IN APP',icon:Icons.language,
      onTap:()=>_web('EBOLAPE','https://www.ebolape.com')),
  ]);

  Future<void> _openVerse() async {
    // Browser-based camera AR is more compatible than an unconfigured WebView.
    const url = 'https://ebolascan.online/arvrmarketplace.php';
    try {
      if (await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)) return;
    } catch (_) { /* fall back to browsing inside the app */ }
    if (mounted) _web('EBOLAVERSE', url);
  }

  Widget _healthPage() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const _SectionHeader(title: 'CHEHRA360 • FACE AI',
        subtitle: 'Native phone-camera wellness scan • Private pilot',
        icon: Icons.face_retouching_natural),
      const _GradientHero(title: 'Your face. Your health.',
        subtitle: 'Guided camera scan with available SDK results',
        icon: Icons.monitor_heart_outlined),
      const SizedBox(height: 16),
      _PrimaryAction(label: 'START FACE AI', icon: Icons.camera_front,
        onTap: () => _openHealth('face')),
      const SizedBox(height: 8),
      _PrimaryAction(label: 'DRIVE360 • PARKED SCAN', icon: Icons.directions_car,
        onTap: () => _openHealth('driver')),
      const SizedBox(height: 8),
      _PrimaryAction(label: 'MIRROR360', icon: Icons.face,
        onTap: () => _openHealth('mirror')),
      const SizedBox(height: 8),
      _PrimaryAction(label:'MY PRIVATE HEALTH REPORTS', icon:Icons.history,
        onTap:()=>_homeService('Health Reports')),
      const SizedBox(height: 14),
      const Text('Heart rate and other readings: Not measured until a completed scan. Open private reports for saved history.',
        style: TextStyle(color: Color(0xFF665B60))),
      const SizedBox(height: 8),
      const Text('Use a supported Android phone and good front lighting. '
        'Readings depend on the licensed SDK, signal quality and device. '
        'Not a medical diagnosis or fitness-to-drive decision.',
        style: TextStyle(color: Color(0xFF665B60))),
    ],
  );

  Widget _studioPage() => ListView(padding:const EdgeInsets.all(16),children:[
    _PrimaryAction(label:'117 PHOTO • VIDEO • AUDIO FUNCTIONS', icon:Icons.auto_awesome,
      onTap:()=>Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => const EbolaContextualWorkspace()))),
    const SizedBox(height:8),
    const _SectionHeader(title:'EBOLAVERSE',
      subtitle:'3D • AR • VR • XR • Intelligent shopping', icon:Icons.view_in_ar),
    _PrimaryAction(label:'CREATE 3D FROM PRODUCT / PHOTO', icon:Icons.view_in_ar,
      onTap:()=>openEbolaSpatialBrowser(context, EbolaSpatialDestination.studio)),
    const SizedBox(height:8),
    _PrimaryAction(label:'MY 3D • AR / VR / XR CLASSROOM', icon:Icons.school_outlined,
      onTap:()=>openEbolaSpatialBrowser(context, EbolaSpatialDestination.classroom)),
    const SizedBox(height:8),
    _PrimaryAction(label:'OPEN EBOLAVERSE MARKETPLACE', icon:Icons.view_in_ar,
      onTap:()=>openEbolaSpatialBrowser(context, EbolaSpatialDestination.marketplace)),
    const SizedBox(height:8),
    const Text('For a Glass photo: open Glass Capture, select your photo, then Create 3D. '
      'Browser AR / XR may ask you to sign in separately. Supported hardware is required for real spatial tracking.',
      style:TextStyle(fontSize:12,color:Color(0xFF665B60))),
    const SizedBox(height:12),
    _merchantWalletPanel(),
    const SizedBox(height:12),
    _PrimaryAction(label:'EBOLA VOICE • AI SALESMAN', icon:Icons.phone_in_talk, onTap:_openEbolaVoice),
    const SizedBox(height:12),
    _GradientHero(title:'CREATE • RENDER • ORGANIZE',
      subtitle:'Use your existing EBOLA media services',icon:Icons.movie_creation_outlined),
    const SizedBox(height:14),
    _Panel(children:[
      const _MiniTitle(Icons.auto_fix_high, 'STUDIO TOOLS'),
      const SizedBox(height:10),
      _ActionGrid(items:[
        _Action('Virtual Try-On',Icons.checkroom,_openVerse),
        _Action('3D / AR / XR',Icons.view_in_ar,
          ()=>openEbolaSpatialBrowser(context, EbolaSpatialDestination.classroom)),
        _Action('Video AI',Icons.movie_filter_outlined,()=>_web('Video AI Workforce',
          'https://ebolascan.online/videoaiworkforce.php')),
        _Action('AI Vision',Icons.document_scanner_outlined,()=>_web('KRISHNA Vision',
          'https://ebolascan.online/krishna.php')),
        _Action('Glass Capture',Icons.camera_alt_outlined,_openCamera),
      ]),
    ]),
    const SizedBox(height:14),
    _Panel(children:[
      const _MiniTitle(Icons.collections_outlined,'MEDIA GALLERY'),
      const SizedBox(height:8),
      Container(height:150,decoration:BoxDecoration(color:const Color(0xFFFFF4F4),
        borderRadius:BorderRadius.circular(16),border:Border.all(color:const Color(0xFFF3C5C5))),
        child:const Center(child:Column(mainAxisSize:MainAxisSize.min,children:[
          Icon(Icons.perm_media_outlined,color:_red,size:40),
          SizedBox(height:8), Text('Open your glass gallery',
            style:TextStyle(fontWeight:FontWeight.bold)),
          Text('View local photos and videos',style:TextStyle(fontSize:12)),
        ]))),
      const SizedBox(height:9),
      _PrimaryAction(label:'OPEN GLASS MEDIA IMPORT',icon:Icons.download,
        onTap:_openCamera),
    ]),
    const SizedBox(height:10),
    const Text('3D generation and media history depend on existing server '
      'endpoints; this UI does not invent completed renders.',
      style:TextStyle(color:Color(0xFF666666),fontSize:12)),
  ]);

  Widget _vaultPage() => ListView(padding:const EdgeInsets.all(16),children:[
    const _SectionHeader(title:'ENCRYPTED SECURE VAULT',
      subtitle:'Consent • Privacy • Media protection',icon:Icons.shield_outlined),
    _GradientHero(title:'YOUR DATA. YOUR CONTROL.',
      subtitle:'Authentication required before private media access',
      icon:Icons.lock_person_outlined),
    const SizedBox(height:14),
    _PrimaryAction(label:'SECURE GALLERY • ALL FILES',icon:Icons.folder_special_outlined,
      onTap:()=>_workspace(EbolaWorkspaceStart.gallery)),
    const SizedBox(height:8),
    _PrimaryAction(label:'KRISHNA AI • FLOATING CHAT & ATTACH',icon:Icons.attach_file,
      onTap:()=>_workspace(EbolaWorkspaceStart.chat)),
    const SizedBox(height:14),
    _Panel(children:[
      const _MiniTitle(Icons.photo_camera_outlined,'CAMERA & PRIVATE MEDIA'),
      const SizedBox(height:10),
      _PrimaryAction(label:'PHOTO',icon:Icons.photo_camera,onTap:()=>_openPrivateVault('photo')),
      const SizedBox(height:8),
      _PrimaryAction(label:'VIDEO',icon:Icons.videocam,onTap:()=>_openPrivateVault('video')),
      const SizedBox(height:8),
      _PrimaryAction(label:'AVATAR IMAGE',icon:Icons.person_outline,onTap:()=>_openPrivateVault('avatar')),
      const SizedBox(height:8),
      _PrimaryAction(label:'FACE CAPTURE',icon:Icons.face,onTap:()=>_openPrivateVault('face')),
      const SizedBox(height:8),
      _PrimaryAction(label:'GLASS MEDIA • SAVE',icon:Icons.lock_outline,onTap:_openCamera),
      const SizedBox(height:8),
      const Text('Save originals to your signed-in Vault. Local device copies are not automatically encrypted.'),
    ]),
    const SizedBox(height:14),
    _Panel(children:[
      const _MiniTitle(Icons.badge_outlined,'IDENTITY • PRIVATE KYC'),
      const SizedBox(height:10),
      _PrimaryAction(label:'AADHAAR FRONT',icon:Icons.credit_card,onTap:()=>_openPrivateVault('aadhaar_front')),
      const SizedBox(height:8),
      _PrimaryAction(label:'AADHAAR BACK',icon:Icons.credit_card,onTap:()=>_openPrivateVault('aadhaar_back')),
      const SizedBox(height:8),
      _PrimaryAction(label:'PAN CARD',icon:Icons.badge_outlined,onTap:()=>_openPrivateVault('pan')),
      const SizedBox(height:8),
      _PrimaryAction(label:'OTHER KYC',icon:Icons.folder_open,onTap:()=>_openPrivateVault('kyc')),
    ]),
    const SizedBox(height:14),
    _Panel(children:[
      const _MiniTitle(Icons.medical_services_outlined,'MEDICAL DOCUMENTS'),
      const SizedBox(height:10),
      _PrimaryAction(label:'PRESCRIPTION • OCR',icon:Icons.document_scanner_outlined,onTap:()=>_openPrivateVault('prescription')),
      const SizedBox(height:8),
      const Text('Review extracted text before saving. OCR does not verify identity or diagnose disease.'),
      const SizedBox(height:12),
      _PrimaryAction(label:'OPEN AUTHENTICATED KRISHNA',icon:Icons.shield_outlined,
        onTap:()=>_web('KRISHNA AI','https://ebolascan.online/krishna.php')),
    ]),
  ]);
}

class _WebPage extends StatefulWidget {
  final String title,url;
  const _WebPage({required this.title,required this.url});
  @override State<_WebPage> createState()=>_WebPageState();
}
class _WebPageState extends State<_WebPage> {
  // EBOLA_WEBVIEW_MOBILE_FIT_V2: presentation-only; never changes ebolape.com server.
  bool _fitToScreen = true;
  Future<void> _applyFitToScreen() async {
    if (!_fitToScreen) return;
    try {
      await _controller.runJavaScript(r'''(function() {
        var meta = document.querySelector('meta[name="viewport"]');
        if (!meta) {
          meta = document.createElement('meta');
          meta.setAttribute('name','viewport');
          document.head.appendChild(meta);
        }
        meta.setAttribute('content','width=device-width, initial-scale=1.0');
        var s = document.getElementById('ebola-app-mobile-fit');
        if (!s) { s=document.createElement('style'); s.id='ebola-app-mobile-fit'; document.head.appendChild(s); }
        s.textContent = 'html,body{margin-left:0!important;margin-right:0!important;} img,video{max-width:100%!important;height:auto!important;}';
        document.body.style.zoom='1';
        document.body.style.width='';
        var width = Math.max(document.body.scrollWidth,document.documentElement.scrollWidth);
        var view = document.documentElement.clientWidth || window.innerWidth;
        if (width > view + 4 && view > 0) {
          var factor = Math.max(0.28,Math.min(1,view/width));
          document.body.style.width=width+'px';
          document.body.style.zoom=String(factor);
        }
      })();''');
    } catch (error) {
      debugPrint('EBOLAPE mobile fit unavailable: $error');
    }
  }
  Future<void> _checkBlank(String url) async {
    await Future<void>.delayed(const Duration(seconds:2));
    if(!mounted || _loading || _error!=null) return;
    try {
      if(await _controller.currentUrl()!=url) return;
      final empty=await _controller.runJavaScriptReturningResult(
        'Boolean(document.body && !document.body.innerText.trim() && !document.body.querySelector("img,canvas,video,iframe,input,svg,button"))');
      if(mounted && await _controller.currentUrl()==url && empty.toString()=='true') {
        setState(()=>_error='The website returned empty content. Retry or check the server page.');
      }
    } catch (_) { /* Main resource error/timeout remains visible. */ }
  }
  late final WebViewController _controller;
  bool _loading=true;
  String? _error;
  Timer? _loadingTimeout;
  void _watchLoad() {
    _loadingTimeout?.cancel();
    _loadingTimeout=Timer(const Duration(seconds:40),(){
      if(mounted && _loading) setState((){_loading=false;_error='Server response timed out. Check connection and login.';});
    });
  }
  @override void dispose(){_loadingTimeout?.cancel();super.dispose();}
  @override void initState(){
    super.initState();
    _controller=WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted:(_){if(mounted)setState((){_loading=true;_error=null;});_watchLoad();},
        onPageFinished:(url){_loadingTimeout?.cancel();if(mounted)setState(()=>_loading=false); _applyFitToScreen(); unawaited(_checkBlank(url));},
        onWebResourceError:(e){if(e.isForMainFrame == true && mounted){
          _loadingTimeout?.cancel();setState((){_error='Website connection error (${e.errorCode})';_loading=false;});
        }},
      ))
      ..loadRequest(Uri.parse(widget.url));
    _watchLoad();
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(widget.title),actions:[
      IconButton(tooltip:'Fit website to phone width',
        icon:Icon(_fitToScreen ? Icons.fit_screen : Icons.zoom_out_map),
        onPressed:(){ setState(()=>_fitToScreen = !_fitToScreen); _controller.reload(); }),
      IconButton(icon:const Icon(Icons.refresh),onPressed:()=>_controller.reload())]),
    body:Stack(children:[
      WebViewWidget(controller:_controller),
      if(_loading)const LinearProgressIndicator(color:_red),
      if(_error!=null)Positioned.fill(child:ColoredBox(color:Colors.white,child:Center(child:Padding(padding:const EdgeInsets.all(20),
        child:Column(mainAxisSize:MainAxisSize.min,children:[
          Text('Website could not load: $_error',textAlign:TextAlign.center),
          const SizedBox(height:12), FilledButton(onPressed:()=>_controller.reload(),child:const Text('Retry')),
        ]))))),
    ]));
}

class _RoundBrand extends StatelessWidget{
  const _RoundBrand();
  @override Widget build(BuildContext context)=>Container(width:44,height:44,
    decoration:BoxDecoration(shape:BoxShape.circle,
      color:const Color(0xFFFFFFFF),border:Border.all(color:const Color(0xFFD00029),width:1.5)),
    child:ClipOval(child:Image.asset('assets/images/EBOLA.png',fit:BoxFit.contain,
      errorBuilder: (_, __, ___) => const Icon(Icons.auto_awesome,color:_red,size:27))));
}
class _SectionHeader extends StatelessWidget{
  final String title,subtitle; final IconData icon;
  const _SectionHeader({required this.title,required this.subtitle,required this.icon});
  @override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.only(bottom:14,top:4),
    child:Row(children:[Container(padding:const EdgeInsets.all(11),
      decoration:BoxDecoration(color:const Color(0xFFFFE8E8),
        borderRadius:BorderRadius.circular(14)),child:Icon(icon,color:_red)),
      const SizedBox(width:10), Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,
      children:[Text(title,style:const TextStyle(fontSize:17,
        fontWeight:FontWeight.w900,color:_ink)),
        Text(subtitle,style:const TextStyle(fontSize:12,color:Color(0xFF665B60)))]))]));
}
class _Panel extends StatelessWidget{
  final List<Widget> children;
  const _Panel({required this.children});
  @override Widget build(BuildContext context)=>Container(width:double.infinity,
    padding:const EdgeInsets.all(16),
    decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(18),
      boxShadow:const [BoxShadow(color:Color(0x15000000),blurRadius:16,offset:Offset(0,6))],
      border:Border.all(color:const Color(0xFFF4E0E0))),
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:children));
}
class _MiniTitle extends StatelessWidget{
  final IconData icon; final String title;
  const _MiniTitle(this.icon,this.title);
  @override Widget build(BuildContext context)=>Row(children:[Icon(icon,color:_red,size:22),
    const SizedBox(width:7),Flexible(child:Text(title,style:const TextStyle(fontSize:15,
      color:_darkRed,fontWeight:FontWeight.w900)))]);
}
class _StateRow extends StatelessWidget{
  final IconData icon; final String title,value;
  const _StateRow(this.icon,this.title,this.value);
  @override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.symmetric(vertical:7),
    child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Icon(icon,size:20,color:_red),const SizedBox(width:9),
      Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(title,style:const TextStyle(fontWeight:FontWeight.w700,fontSize:13)),
        Text(value,style:const TextStyle(color:Color(0xFF6A6A6A),fontSize:12))]))]));
}
class _PrimaryAction extends StatelessWidget{
  final String label;final IconData icon;final VoidCallback onTap;
  const _PrimaryAction({required this.label,required this.icon,required this.onTap});
  @override Widget build(BuildContext context)=>SizedBox(width:double.infinity,height:49,
    child:FilledButton.icon(style:FilledButton.styleFrom(backgroundColor:_red,
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(13))),
      onPressed:onTap,icon:Icon(icon),label:Text(label,style:const TextStyle(
        fontSize:12,fontWeight:FontWeight.w800))));
}
class _Action{
  final String title;final IconData icon;final VoidCallback onTap;
  const _Action(this.title,this.icon,this.onTap);
}
class _ActionGrid extends StatelessWidget{
  final List<_Action> items;
  const _ActionGrid({required this.items});
  @override Widget build(BuildContext context)=>LayoutBuilder(builder:(context,constraints){
    final n=constraints.maxWidth>=560?4:3;
    return GridView.builder(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),
      itemCount:items.length,gridDelegate:SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount:n,crossAxisSpacing:9,mainAxisSpacing:9,childAspectRatio:1.05),
      itemBuilder:(context,i){final e=items[i];return OutlinedButton(
        style:OutlinedButton.styleFrom(padding:const EdgeInsets.all(4),
          backgroundColor:i%4==0?const Color(0xFFFFF0F0):Colors.white,
          side:const BorderSide(color:Color(0xFFF0B6B6)),
          shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(13))),
        onPressed:e.onTap,child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
          Icon(e.icon,color:_red,size:27),const SizedBox(height:6),
          Text(e.title,textAlign:TextAlign.center,
            style:const TextStyle(color:_ink,fontSize:11,fontWeight:FontWeight.w800))]));});
  });
}
class _GradientHero extends StatelessWidget{
  final String title,subtitle;final IconData icon;
  const _GradientHero({required this.title,required this.subtitle,required this.icon});
  @override Widget build(BuildContext context)=>Container(
    width:double.infinity,padding:const EdgeInsets.all(22),
    decoration:BoxDecoration(borderRadius:BorderRadius.circular(20),
      gradient:const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,
        colors:[_darkRed,_red,Color(0xFFEA343D)])),
    child:Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,
      children:[Text(title,style:const TextStyle(color:Colors.white,
        fontSize:21,fontWeight:FontWeight.w900)),const SizedBox(height:8),
        Text(subtitle,style:const TextStyle(color:Color(0xFFFFE8E8),fontSize:13))])),
      const SizedBox(width:8),Icon(icon,size:70,color:Colors.white70)]));
}
