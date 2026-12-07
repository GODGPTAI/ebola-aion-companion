import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'ebola_health_auth.dart';

/// Existing website signup contract, using only the authenticated member code.
/// Never use a sponsor code, an editable input, or an anonymous default.
Uri? ebolaReferralUri(EbolaHealthSession? member) {
  final code = member?.userCode;
  if (code == null ||
      !RegExp(r'^EBOLA[A-Z0-9]+$').hasMatch(code) ||
      code.length > 100) {
    return null;
  }
  return Uri.https('ebolascan.online', '/signup.php', {'ref': code});
}

String ebolaReferralShareText(Uri uri) =>
    'Join EBOLAVERSE • AI EMPOWERS EVERYONE\n'
    'Register with my personal referral link:\n${uri.toString()}';

Uri ebolaReferralWhatsAppUri(Uri uri) => Uri.parse(
    'https://wa.me/?text=${Uri.encodeComponent(ebolaReferralShareText(uri))}');

class EbolaReferralCard extends StatefulWidget {
  const EbolaReferralCard({super.key, required this.member,
    this.onShare, this.onCopy, this.onOpen, this.onWhatsApp});

  final EbolaHealthSession? member;
  // Optional platform callbacks make the user-triggered actions testable.
  final Future<void> Function(String)? onShare;
  final Future<void> Function(String)? onCopy;
  final Future<bool> Function(Uri)? onOpen;
  final Future<bool> Function(Uri)? onWhatsApp;

  @override
  State<EbolaReferralCard> createState() => _EbolaReferralCardState();
}

class _EbolaReferralCardState extends State<EbolaReferralCard> {
  bool _busy = false;

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _run(Future<void> Function(Uri) action) async {
    final uri = ebolaReferralUri(widget.member);
    if (_busy || uri == null) return;
    setState(() => _busy = true);
    try {
      await action(uri);
    } catch (_) {
      _message('Unable to complete action. Please retry.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share(Uri uri) async {
    final message = ebolaReferralShareText(uri);
    if (widget.onShare != null) {
      await widget.onShare!(message);
    } else {
      final box = context.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(ShareParams(
        text: message,
        subject: 'Join EBOLAVERSE',
        sharePositionOrigin: box == null
            ? null : box.localToGlobal(Offset.zero) & box.size,
      ));
    }
    // Opening a share chooser is not confirmation that an invite was sent.
  }

  Future<void> _whatsApp(Uri uri) async {
    final target = ebolaReferralWhatsAppUri(uri);
    bool opened = false;
    try {
      opened = widget.onWhatsApp != null
          ? await widget.onWhatsApp!(target)
          : await launchUrl(target, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Fall back to the existing share chooser if the platform cannot open it.
    }
    if (!opened && mounted) await _share(uri);
  }

  Future<void> _copy(Uri uri) async {
    if (widget.onCopy != null) {
      await widget.onCopy!(uri.toString());
    } else {
      await Clipboard.setData(ClipboardData(text: uri.toString()));
    }
    _message('Referral link copied.');
  }

  Future<void> _open(Uri uri) async {
    final opened = widget.onOpen != null
        ? await widget.onOpen!(uri)
        : await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened) _message('Unable to open link. Use Copy link instead.');
  }

  @override
  Widget build(BuildContext context) {
    final uri = ebolaReferralUri(widget.member);
    final enabled = uri != null && !_busy;
    const red = Color(0xFFD00029);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF0B6C0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: const BoxDecoration(
              color: Color(0xFFFFF2F4), shape: BoxShape.circle),
            child: const Icon(Icons.person_add_alt_1, color: red, size: 28),
          ),
          const SizedBox(height: 8),
          const Text('INVITE & SHARE', textAlign: TextAlign.center,
            style: TextStyle(color: red, fontSize: 17,
              fontWeight: FontWeight.w900, letterSpacing: 1)),
          const SizedBox(height: 12),
          const Text('USER CODE', style: TextStyle(
            color: Color(0xFF636363), fontSize: 11,
            fontWeight: FontWeight.w700)),
          SelectableText(uri == null ? 'Sign in to activate' : widget.member!.userCode,
            textAlign: TextAlign.center,
            style: const TextStyle(color: red, fontSize: 22,
              fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          const Text('MY REFERRAL LINK', style: TextStyle(
            color: Color(0xFF636363), fontSize: 11,
            fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          if (uri != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF2F4),
                borderRadius: BorderRadius.circular(12),
              ),
              child: TextButton(
                key: const Key('referral-open'),
                onPressed: enabled ? () => _run(_open) : null,
                style: TextButton.styleFrom(alignment: Alignment.center),
                child: Text(uri.toString(), textAlign: TextAlign.center,
                  style: const TextStyle(decoration: TextDecoration.underline,
                    color: Color(0xFF94001E), fontSize: 13)),
              ),
            )
          else
            const Text('Sign in / sync account to get your personal link.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF636363), fontSize: 12)),
          const SizedBox(height: 12),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const Key('referral-whatsapp'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF087D36),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14))),
                  onPressed: enabled ? () => _run(_whatsApp) : null,
                  icon: const Icon(Icons.chat_outlined),
                  label: const Text('SHARE ON WHATSAPP',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 6,
            children: [
              FilledButton.icon(
                key: const Key('referral-share'),
                style: FilledButton.styleFrom(backgroundColor: red),
                onPressed: enabled ? () => _run(_share) : null,
                icon: const Icon(Icons.share_outlined),
                label: const Text('Share link')),
              OutlinedButton.icon(
                key: const Key('referral-copy'),
                onPressed: enabled ? () => _run(_copy) : null,
                icon: const Icon(Icons.copy),
                label: const Text('Copy link')),
            ]),
          const SizedBox(height: 8),
          const Text('Share only your signup invitation. Other account details stay private.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF636363), fontSize: 11)),
        ],
      ),
    );
  }
}
