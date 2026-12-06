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
    'Join EBOLAVERSE • AI EMPOWERS EVERYONE\n${uri.toString()}';

class EbolaReferralCard extends StatefulWidget {
  const EbolaReferralCard({super.key, required this.member,
    this.onShare, this.onCopy, this.onOpen});

  final EbolaHealthSession? member;
  // Optional platform callbacks make the user-triggered actions testable.
  final Future<void> Function(String)? onShare;
  final Future<void> Function(String)? onCopy;
  final Future<bool> Function(Uri)? onOpen;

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
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF0B6C0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('USER CODE', style: TextStyle(
            color: Color(0xFF760009), fontSize: 12,
            fontWeight: FontWeight.w800)),
          SelectableText(uri == null ? 'Sign in to activate' : widget.member!.userCode,
            style: const TextStyle(color: Color(0xFF760009),
              fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          const Text('MY REFERRAL LINK', style: TextStyle(
            color: Color(0xFF760009), fontSize: 12,
            fontWeight: FontWeight.w800)),
          if (uri != null)
            TextButton(
              key: const Key('referral-open'),
              onPressed: enabled ? () => _run(_open) : null,
              style: TextButton.styleFrom(padding: EdgeInsets.zero,
                alignment: Alignment.centerLeft),
              child: Text(uri.toString(), style: const TextStyle(
                decoration: TextDecoration.underline,
                color: Color(0xFF9B0023))),
            )
          else
            const Text('Sign in / sync account to get your personal link.',
              style: TextStyle(color: Color(0xFF636363), fontSize: 12)),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 6, children: [
            FilledButton.icon(
              key: const Key('referral-share'),
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD0002D)),
              onPressed: enabled ? () => _run(_share) : null,
              icon: const Icon(Icons.share_outlined),
              label: const Text('Share link')),
            OutlinedButton.icon(
              key: const Key('referral-copy'),
              onPressed: enabled ? () => _run(_copy) : null,
              icon: const Icon(Icons.copy),
              label: const Text('Copy link')),
          ]),
          const SizedBox(height: 4),
          const Text('Share only your signup invitation. Other account details stay private.',
            style: TextStyle(color: Color(0xFF636363), fontSize: 11)),
        ],
      ),
    );
  }
}
