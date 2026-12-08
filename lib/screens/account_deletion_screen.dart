import 'package:flutter/material.dart';

import '../auth/member_session.dart';
import '../services/member_api.dart';

class AccountDeletionScreen extends StatefulWidget {
  const AccountDeletionScreen({super.key});
  @override
  State<AccountDeletionScreen> createState() => _AccountDeletionScreenState();
}

class _AccountDeletionScreenState extends State<AccountDeletionScreen> {
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _receipt;
  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || _confirmation.text != 'DELETE' || _password.text.isEmpty) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final receipt = await SessionScope.of(context)
          .requestAccountDeletion(_password.text);
      _password.clear();
      if (mounted) setState(() => _receipt = receipt);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not confirm the request. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Delete account')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (_receipt != null) ...[
            const Icon(Icons.check_circle_outline, size: 48),
            const Text(
              'Deletion requested',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const Text(
              'Your sign-in sessions and reminders have stopped. Your account and associated data are queued for permanent deletion.',
            ),
            const SizedBox(height: 16),
            SelectableText('Request reference: $_receipt'),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
              child: const Text('Done'),
            ),
          ] else ...[
            const Text(
              'Permanently delete your Qaabil account?',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Text(
              'This deletes your profile, learning history, quiz answers and uploads, reviews, and Qaabil-hosted video submissions and attachments. It cannot be undone. Videos on your own YouTube account remain on YouTube.',
            ),
            const SizedBox(height: 12),
            const Text(
              'Access and reminders stop when you confirm. Hosted-file cleanup is retried if a provider is temporarily unavailable.',
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _password,
              obscureText: true,
              enabled: !_busy,
              autofillHints: const [AutofillHints.password],
              decoration: const InputDecoration(labelText: 'Current password'),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _confirmation,
              enabled: !_busy,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Type DELETE to confirm',
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy || _confirmation.text != 'DELETE'
                  ? null
                  : _submit,
              child: Text(
                _busy
                    ? 'Requesting deletion…'
                    : 'Permanently delete my account',
              ),
            ),
          ],
        ],
      ),
    ),
  );
}
