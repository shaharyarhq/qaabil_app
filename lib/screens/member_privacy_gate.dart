import 'package:flutter/material.dart';

import '../auth/member_session.dart';
import '../services/member_api.dart';
import '../widgets/website_links.dart';
import 'account_deletion_screen.dart';

/// No external playback, public posting or push registration before eligibility.
class MemberPrivacyGate extends StatefulWidget {
  const MemberPrivacyGate({super.key, required this.child});
  final Widget child;
  @override
  State<MemberPrivacyGate> createState() => _MemberPrivacyGateState();
}

class _MemberPrivacyGateState extends State<MemberPrivacyGate> {
  DateTime? _birthDate;
  String? _error;
  bool _busy = false;
  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await SessionScope.of(context)
          .declareDateOfBirth(_birthDate!.toIso8601String().substring(0, 10));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not save your choice. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    if (session.member == null || session.member!.canLearn) {
      return widget.child;
    }
    final unknown = session.member!.ageBand == null;
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy & safety')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Icon(
              unknown ? Icons.privacy_tip_outlined : Icons.shield_outlined,
              size: 48,
            ),
            const SizedBox(height: 16),
            Text(
              unknown ? 'When were you born?' : 'Protected mode',
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Text(
              unknown
                  ? 'Enter your date of birth so we can apply the right privacy protections. Qaabil membership is currently for ages 13 and above.'
                  : 'Qaabil currently supports members aged 13 and above. Under-13 member access is unavailable. AI sharing, uploads, public reviews, third-party playback and mobile push are blocked. You can sign out to browse the public course catalogue.',
            ),
            if (unknown) ...[
              const SizedBox(height: 16),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.cake_outlined),
                title: Text(
                  _birthDate == null
                      ? 'Choose date of birth'
                      : '${_birthDate!.day}/${_birthDate!.month}/${_birthDate!.year}',
                ),
                onTap: _busy
                    ? null
                    : () async {
                        final date = await showDatePicker(
                          context: context,
                          initialDate: DateTime(DateTime.now().year - 18),
                          firstDate: DateTime(1900),
                          lastDate: DateTime.now(),
                        );
                        if (date != null && mounted) {
                          setState(() => _birthDate = date);
                        }
                      },
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              FilledButton(
                onPressed: _birthDate == null || _busy ? null : _save,
                child: Text(_busy ? 'Saving…' : 'Continue'),
              ),
            ],
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: _busy ? null : session.logout,
              child: const Text('Sign out'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const AccountDeletionScreen(),
                ),
              ),
              child: const Text('Delete account'),
            ),
            const WebsiteLinks(),
          ],
        ),
      ),
    );
  }
}
