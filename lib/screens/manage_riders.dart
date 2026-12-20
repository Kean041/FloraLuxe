import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../models/flora_models.dart';
import '../services/firebase_flora_repository.dart';
import '../widgets/common_widgets.dart';

class ManageRidersPage extends StatefulWidget {
  const ManageRidersPage({
    required this.loadRiders,
    required this.loadRequests,
    required this.findAccount,
    required this.changeAccess,
    super.key,
  });

  final Future<List<FirebaseAccount>> Function() loadRiders;
  final Future<List<FirebaseAccount>> Function() loadRequests;
  final Future<FirebaseAccount?> Function(String email) findAccount;
  final Future<void> Function(FirebaseAccount, {required bool decline})
  changeAccess;

  @override
  State<ManageRidersPage> createState() => _ManageRidersPageState();
}

class _ManageRidersPageState extends State<ManageRidersPage> {
  final _email = TextEditingController();
  late Future<List<FirebaseAccount>> _roster = widget.loadRiders();
  late Future<List<FirebaseAccount>> _requests = widget.loadRequests();

  void _refresh() {
    _roster = widget.loadRiders();
    _requests = widget.loadRequests();
  }

  bool _busy = false;
  String? _notice;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _manage([FirebaseAccount? rider, bool decline = false]) async {
    if (_busy) return;
    final email = _email.text.trim().toLowerCase();
    if (rider == null &&
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      return showFloraError(context, 'Enter the full email used to register.');
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      final target = rider ?? await widget.findAccount(email);
      if (!mounted) return;
      if (target == null) {
        setState(
          () => _notice =
              'No account found. Ask the rider to use Create Account first.',
        );
        return;
      }
      final account = target.account;
      if (account.role == AccountRole.admin) {
        setState(
          () => _notice =
              'This is a florist account. Use a separate rider account.',
        );
        return;
      }
      if (rider == null && account.role == AccountRole.rider) {
        setState(() {
          _notice = 'This account is already an approved rider.';
          _roster = widget.loadRiders();
        });
        return;
      }
      final removing = account.role == AccountRole.rider;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: Text(
            decline
                ? 'Decline rider request?'
                : removing
                ? 'Remove rider access?'
                : 'Approve rider?',
          ),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                account.name,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(account.email, style: const TextStyle(color: floraMuted)),
              const SizedBox(height: 16),
              Text(
                decline
                    ? 'This account will keep customer access.'
                    : removing
                    ? 'This account will return to customer access. Its password and order history will be kept.'
                    : 'This customer will switch to the rider dashboard and can view and update deliveries assigned to them.',
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                decline
                    ? 'Decline request'
                    : removing
                    ? 'Remove access'
                    : 'Approve rider',
              ),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      await widget.changeAccess(target, decline: decline);
      if (!mounted) return;
      _email.clear();
      setState(() {
        _refresh();
        _notice = decline
            ? 'Rider request declined.'
            : removing
            ? 'Rider access removed. Ask ${account.name} to sign in again as a customer.'
            : '${account.name} is approved. Ask them to sign out and sign back in to see deliveries.';
      });
    } on FirebaseDataException catch (error) {
      if (mounted) await showFloraError(context, error.message);
    } catch (_) {
      if (mounted) {
        await showFloraError(
          context,
          'Could not confirm rider access. Check your connection and refresh the list.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Manage Riders')),
    body: SafeArea(
      child: ShopFrame(
        maxWidth: 600,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            FutureBuilder<List<FirebaseAccount>>(
              future: _requests,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Text(
                    'Could not load requests. Refresh riders to try again.',
                  );
                }
                final requests = snapshot.data;
                if (requests == null) return const LinearProgressIndicator();
                if (requests.isEmpty) return const SizedBox.shrink();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pending rider requests',
                      style: displayStyle.copyWith(fontSize: 23),
                    ),
                    for (final request in requests)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(request.account.name),
                        subtitle: Text(request.account.email),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Decline ${request.account.email}',
                              onPressed: _busy
                                  ? null
                                  : () => _manage(request, true),
                              icon: const Icon(Icons.close),
                            ),
                            IconButton(
                              tooltip: 'Approve ${request.account.email}',
                              onPressed: _busy ? null : () => _manage(request),
                              icon: const Icon(Icons.check),
                            ),
                          ],
                        ),
                      ),
                    const Divider(),
                  ],
                );
              },
            ),
            Text('Approve a rider', style: displayStyle.copyWith(fontSize: 23)),
            const SizedBox(height: 6),
            const Text(
              'You can also find an existing customer by their registered email.',
              style: TextStyle(color: floraMuted, height: 1.45),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _email,
              enabled: !_busy,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.search,
              autocorrect: false,
              decoration: fieldDecoration(
                'Registered email',
                Icons.mail_outline,
              ),
              onSubmitted: (_) => _manage(),
              onChanged: (_) {
                if (_notice != null) setState(() => _notice = null);
              },
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _busy ? null : () => _manage(),
              icon: const Icon(Icons.search),
              label: Text(_busy ? 'Please wait…' : 'Find account'),
            ),
            if (_notice != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    _notice!,
                    style: const TextStyle(color: floraRose),
                  ),
                ),
              ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Approved riders',
                    style: displayStyle.copyWith(fontSize: 21),
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh riders',
                  icon: const Icon(Icons.refresh),
                  onPressed: _busy ? null : () => setState(_refresh),
                ),
              ],
            ),
            FutureBuilder<List<FirebaseAccount>>(
              future: _roster,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const LinearProgressIndicator();
                }
                if (snapshot.hasError) {
                  return const Text(
                    'Could not load riders. Check your connection and tap Refresh.',
                  );
                }
                final riders = snapshot.requireData;
                if (riders.isEmpty) {
                  return const Text('No riders approved yet.');
                }
                return Column(
                  children: [
                    for (final rider in riders)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Card(
                          child: ListTile(
                            leading: const Icon(
                              Icons.delivery_dining,
                              color: floraRose,
                            ),
                            title: Text(rider.account.name),
                            subtitle: Text(rider.account.email),
                            trailing: IconButton(
                              tooltip:
                                  'Remove rider access for ${rider.account.email}',
                              onPressed: _busy ? null : () => _manage(rider),
                              icon: const Icon(Icons.person_remove_outlined),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}
