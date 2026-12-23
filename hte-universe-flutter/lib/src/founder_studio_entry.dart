import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'founder_access_policy.dart';
import 'founder_studio_page.dart';

class HteFounderStudioEntry extends StatefulWidget {
  const HteFounderStudioEntry({super.key});

  @override
  State<HteFounderStudioEntry> createState() => _HteFounderStudioEntryState();
}

class _HteFounderStudioEntryState extends State<HteFounderStudioEntry>
    with WidgetsBindingObserver {
  final SupabaseClient _client = Supabase.instance.client;
  StreamSubscription<AuthState>? _authSubscription;
  int _requestGeneration = 0;
  String? _checkedUserId;
  bool _checking = true;
  bool _ownerAccess = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _authSubscription = _client.auth.onAuthStateChange.listen((_) {
      unawaited(_refreshOwnerAccess());
    });
    unawaited(_refreshOwnerAccess());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshOwnerAccess());
    }
  }

  Future<void> _refreshOwnerAccess() async {
    final generation = ++_requestGeneration;
    final requestedUserId = _client.auth.currentUser?.id;

    if (requestedUserId == null) {
      if (!mounted) return;
      setState(() {
        _checkedUserId = null;
        _ownerAccess = false;
        _checking = false;
      });
      return;
    }

    if (mounted) {
      setState(() {
        _checking = true;
        if (_checkedUserId != requestedUserId) {
          _ownerAccess = false;
        }
      });
    }

    try {
      final role = await _client.rpc('hte_my_role');
      if (!mounted || generation != _requestGeneration) return;
      final currentUserId = _client.auth.currentUser?.id;
      setState(() {
        _checkedUserId = requestedUserId;
        _ownerAccess = hasFounderStudioAccess(
          requestedUserId: requestedUserId,
          currentUserId: currentUserId,
          role: role?.toString(),
        );
        _checking = false;
      });
    } catch (_) {
      if (!mounted || generation != _requestGeneration) return;
      setState(() {
        _checkedUserId = requestedUserId;
        _ownerAccess = false;
        _checking = false;
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final subscription = _authSubscription;
    if (subscription != null) unawaited(subscription.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_checking || !_ownerAccess) return const SizedBox.shrink();
    return OutlinedButton.icon(
      onPressed: () => Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const HteFounderStudioPage(),
        ),
      ),
      icon: const Icon(Icons.dashboard_customize_outlined),
      label: const Text('Founder Studio'),
    );
  }
}
