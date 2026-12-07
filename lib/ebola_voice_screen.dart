import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _red = Color(0xFFD00029);
const _deepRed = Color(0xFF94001E);
const _ink = Color(0xFF242024);
const _muted = Color(0xFF685B60);
const _background = Color(0xFFFFF8F9);

/// Presentation only. Telephony operations require the separately deployed
/// authenticated EBOLA VOICE backend. No credentials or provider pricing here.
class EbolaVoiceScreen extends StatelessWidget {
  const EbolaVoiceScreen({
    super.key,
    required this.onGlass,
    required this.onKrishna,
    required this.onAccount,
    required this.onWallet,
    required this.onMarketplace,
  });

  final VoidCallback onGlass;
  final VoidCallback onKrishna;
  final VoidCallback onAccount;
  final VoidCallback onWallet;
  final VoidCallback onMarketplace;

  Future<void> _details(BuildContext context, _VoiceItem item) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      showDragHandle: true,
      builder: (sheet) => SafeArea(child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.viewInsetsOf(sheet).bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min, children: [
          Icon(item.icon, color: _red, size: 38),
          const SizedBox(height: 10),
          Text(item.title, textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900, color: _ink)),
          const SizedBox(height: 12),
          const _PreviewBadge(),
          const SizedBox(height: 12),
          Text(item.detail, style: const TextStyle(fontSize: 15, height: 1.45, color: _ink)),
          if (item.id == 'dialer') ...[
            const SizedBox(height: 16),
            const TextField(
              key: Key('voice-dialer-number'),
              keyboardType: TextInputType.phone,
              maxLength: 20,
              decoration: InputDecoration(labelText: 'Phone number', border: OutlineInputBorder()),
            ),
            FilledButton.icon(key: const Key('voice-call-inactive'), onPressed: null, icon: const Icon(Icons.call), label: const Text('CALL • NOT CONNECTED')),
          ],
          if (item.command.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: _background, borderRadius: BorderRadius.circular(12)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('EXAMPLE VOICE COMMAND', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: _deepRed)),
                const SizedBox(height: 5),
                Text(item.command, style: const TextStyle(fontSize: 15, color: _ink)),
              ])),
            OutlinedButton.icon(onPressed: () async {
              await Clipboard.setData(ClipboardData(text: item.command));
              if (!sheet.mounted) return;
              ScaffoldMessenger.of(sheet).showSnackBar(const SnackBar(content: Text('Example command copied')));
            }, icon: const Icon(Icons.copy), label: const Text('COPY EXAMPLE COMMAND')),
          ],
          if (item.id == 'settings')
            OutlinedButton.icon(onPressed: () {
              Navigator.of(sheet).pop();
              onAccount();
            }, icon: const Icon(Icons.account_circle_outlined), label: const Text('OPEN MY AI ACCOUNT')),
        ]),
      )),
    );
  }

  Future<void> _agents(BuildContext context) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (page) =>
      Scaffold(
        backgroundColor: _red,
        appBar: AppBar(title: const Text('AI Agents'), backgroundColor: Colors.white, foregroundColor: _deepRed),
        body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('EBOLA AI BUSINESS FORCE', textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          const Text('One Platform • Thousands of Businesses', textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white, fontSize: 14)),
          const SizedBox(height: 16),
          const _PreviewBadge(),
          const SizedBox(height: 14),
          _MenuGrid(items: _business, business: true,
            onTap: (item) {
              if (item.id == 'glass') {
                Navigator.of(page).pop();
                onGlass();
              } else {
                _details(page, item);
              }
            }),
          const SizedBox(height: 18),
          const Text('CEO • 6 Directors • 30 Managers • 178 registered agents',
            textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          const Text('Existing workforce structure; live calling tasks require activation.',
            textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 12)),
          const SizedBox(height: 12),
          FilledButton.tonalIcon(onPressed: onAccount, icon: const Icon(Icons.account_tree),
            label: const Text('OPEN AI COMPANY OS')),
          FilledButton.tonalIcon(onPressed: onKrishna, icon: const Icon(Icons.auto_awesome),
            label: const Text('OPEN KRISHNA AI')),
          FilledButton.tonalIcon(onPressed: onMarketplace, icon: const Icon(Icons.storefront),
            label: const Text('OPEN AR/VR MARKETPLACE')),
        ])),
      )));
  }

  void _open(BuildContext context, _VoiceItem item) {
    switch (item.id) {
      case 'agents': _agents(context); return;
      case 'wallet': onWallet(); return;
      case 'glass': onGlass(); return;
      default: _details(context, item);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData(useMaterial3: true, colorScheme: ColorScheme.fromSeed(seedColor: _red),
        scaffoldBackgroundColor: _background),
      child: Scaffold(
        appBar: AppBar(backgroundColor: Colors.white, foregroundColor: _deepRed,
          title: const Text('EBOLAVERSE', style: TextStyle(fontWeight: FontWeight.w900)),
          actions: [IconButton(tooltip: 'My EBOLA account', onPressed: onAccount,
            icon: const Icon(Icons.account_circle_outlined))]),
        body: SafeArea(child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 24), children: [
          Container(padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(colors: [_deepRed, _red],
                begin: Alignment.topLeft, end: Alignment.bottomRight)),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('EBOLA VOICE', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
                const SizedBox(height: 6),
                const Text('Your Personal AI Communication System', style: TextStyle(color: Colors.white, fontSize: 13)),
                const SizedBox(height: 8),
                Image.asset('assets/images/ebola_voice_glasses.png', height: 40, fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              ])),
              const SizedBox(width: 10),
              Image.asset('assets/images/EBOLA.png', width: 54, height: 54, fit: BoxFit.contain),
            ])),
          const SizedBox(height: 12),
          const _PreviewBadge(),
          const SizedBox(height: 10),
          _MenuGrid(items: _main, onTap: (item) => _open(context, item)),
          const SizedBox(height: 16),
          const Text('Your wallet • Verified usage • Applicable GST', textAlign: TextAlign.center,
            style: TextStyle(color: _muted, fontSize: 12)),
          const SizedBox(height: 6),
          const Text('Customer tariff and estimated charges will be shown before live service activation. No voice charges in this preview.',
            textAlign: TextAlign.center, style: TextStyle(color: _muted, fontSize: 12)),
          const SizedBox(height: 14),
          const Text('AI EMPOWERS EVERYONE', textAlign: TextAlign.center,
            style: TextStyle(color: _deepRed, fontWeight: FontWeight.w900, fontSize: 12)),
        ])),
      ),
    );
  }
}

class _VoiceItem {
  const _VoiceItem(this.id, this.icon, this.title, this.detail, [this.command = '']);
  final String id;
  final IconData icon;
  final String title;
  final String detail;
  final String command;
}

const _sales = _VoiceItem('sales', Icons.shopping_cart_outlined, 'AI Sales',
  'Answer product enquiries, explain approved offers and assist with orders and delivery enquiries for your shop after connection.',
  'Hey Ebola, explain today’s shop offer.');
const _care = _VoiceItem('care', Icons.headset_mic_outlined, 'Customer Care',
  'Handle service requests and escalate unresolved issues to the shop owner after activation.');
const _follow = _VoiceItem('followup', Icons.sync, 'Follow-up',
  'Prepare follow-ups for customers who have agreed to receive calls. Opt-out and calling windows must be respected.',
  'Hey Ebola, prepare a customer follow-up.');
const _booking = _VoiceItem('bookings', Icons.calendar_today_outlined, 'Bookings',
  'Prepare appointment, hotel, restaurant and service booking enquiries, and personal reminders. Confirm availability before booking.');
const _campaign = _VoiceItem('campaigns', Icons.campaign_outlined, 'Campaigns',
  'Preview opted-in recipients, approved messages, estimated charges and schedule before sending. No campaign is sent here.');
const _glass = _VoiceItem('glass', Icons.visibility_outlined, 'AI Glass',
  'Open existing EBOLA Glass camera and hardware controls.');
const _main = <_VoiceItem>[
  _VoiceItem('dialer', Icons.call_outlined, 'Dialer',
    'Enter a number. Live calling is unavailable until the authenticated voice service is connected. Confirm the recipient and charges before a live call.',
    'Hey Ebola, call my family.'),
  _VoiceItem('number', Icons.phone_android, 'My Number',
    'No voice number has been assigned by this preview. Availability and verification must be confirmed by the server.'),
  _VoiceItem('agents', Icons.smart_toy_outlined, 'AI Agents', 'Open the AI business workforce.'),
  _VoiceItem('contacts', Icons.contacts_outlined, 'Contacts',
    'View authorized contacts and your QR customers after connection. QR signup alone is not marketing consent.'),
  _campaign,
  _VoiceItem('whatsapp', Icons.chat_bubble_outline, 'WhatsApp',
    'Approved WhatsApp conversations, customer service and follow-ups will appear when your account is connected.'),
  _VoiceItem('sms', Icons.sms_outlined, 'SMS / RCS',
    'Compose approved messages, subject to account availability and recipient consent. Sending is not active.'),
  _VoiceItem('records', Icons.history, 'Call Records',
    'No live call records have been loaded. Only the signed-in account’s verified records may be shown.'),
  _booking, _sales, _care, _follow,
  _VoiceItem('subaccounts', Icons.groups_outlined, 'Subaccounts',
    'Manage authorized shop accounts and roles after server activation.'),
  _VoiceItem('reports', Icons.bar_chart, 'Reports',
    'Verified call usage, costs and customer outcomes will be shown when connected. No invented reports.'),
  _VoiceItem('wallet', Icons.account_balance_wallet_outlined, 'Wallet', 'Open the existing EBOLA wallet.'),
  _glass,
  _VoiceItem('numberstore', Icons.dialpad, 'Number Store',
    'Browse eligible numbers and customer tariffs after server connection. No number is offered or booked by this preview.'),
  _VoiceItem('settings', Icons.settings_outlined, 'Settings',
    'Manage your multilingual voice preferences, call settings, notifications and privacy when the voice service is connected.'),
];

const _business = <_VoiceItem>[
  _VoiceItem('callcentre', Icons.headset_mic_outlined, 'AI Call Centre',
    'Plan consent-based incoming and outgoing customer service calls. Live call queues are not connected.'),
  _VoiceItem('sales', Icons.shopping_cart_outlined, 'AI Salesman', 'Answer product enquiries, explain approved offers and assist with orders after activation.', 'Hey Ebola, explain today’s shop offer.'),
  _VoiceItem('followup', Icons.phone_callback, 'AI Follow-up', 'Prepare customer follow-ups only for customers who have agreed to receive calls.', 'Hey Ebola, prepare a customer follow-up.'),
  _VoiceItem('campaigns', Icons.campaign_outlined, 'AI Marketing', 'Prepare approved campaigns for opted-in customers. Review recipient list and tariff before sending.'),
  _VoiceItem('bookings', Icons.calendar_today_outlined, 'AI Booking Agent', 'Check appointment and booking availability after account connection; no bookings created here.'),
  _VoiceItem('reception', Icons.badge_outlined, 'AI Receptionist', 'Plan a greeting, message capture and routing for incoming calls after number activation.'),
  _VoiceItem('glass', Icons.visibility_outlined, 'AI Glass Assistant', 'Open your existing EBOLA Glass controls.'),
  _VoiceItem('reminder', Icons.account_balance_wallet_outlined, 'AI Payment Reminder',
    'Prepare reminders for verified outstanding payments with appropriate customer permission. No money is collected or messages sent here.'),
];

class _MenuGrid extends StatelessWidget {
  const _MenuGrid({required this.items, required this.onTap, this.business = false});
  final List<_VoiceItem> items;
  final ValueChanged<_VoiceItem> onTap;
  final bool business;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    final columns = business || constraints.maxWidth < 315 ||
        MediaQuery.textScalerOf(context).scale(13) > 18 ? 2 : 3;
    return GridView.count(
      crossAxisCount: columns,
      mainAxisExtent: business ? 112 : 96,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 8,
      mainAxisSpacing: 8,
      children: [for (final item in items)
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: Color(0xFFF0DDE1))),
          clipBehavior: Clip.antiAlias,
          child: InkWell(key: Key('voice-menu-${item.id}'), onTap: () => onTap(item),
            child: Padding(padding: const EdgeInsets.all(7), child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(item.icon, size: 26, color: _red),
                const SizedBox(height: 8),
                Flexible(child: Text(item.title, textAlign: TextAlign.center, maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: business ? _deepRed : _ink, fontSize: 13, fontWeight: FontWeight.w700))),
              ]))),
        ),
      ],
    );
  });
}

class _PreviewBadge extends StatelessWidget {
  const _PreviewBadge();
  @override
  Widget build(BuildContext context) => const Align(
    alignment: Alignment.centerLeft,
    child: Chip(
      avatar: Icon(Icons.lock_outline, color: _deepRed, size: 17),
      label: Text('PREVIEW • CALLING NOT ACTIVE', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _deepRed)),
      backgroundColor: Color(0xFFFFE6EA), side: BorderSide(color: Color(0xFFFFB6C3)),
    ),
  );
}
