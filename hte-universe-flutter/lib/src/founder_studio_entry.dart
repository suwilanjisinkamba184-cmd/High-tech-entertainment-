import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'founder_studio_page.dart';

/// Shows the Founder Studio entry only when Supabase confirms the owner role.
/// The page itself repeats the role check and Supabase RLS remains authoritative.
class HteFounderStudioEntry extends StatefulWidget {
  const HteFounderStudioEntry({super.key, this.loadRole});

  /// Injectable role loader keeps the access presentation independently testable.
  final Future<String?> Function()? loadRole;

  @override
  State<HteFounderStudioEntry> createState() => _HteFounderStudioEntryState();
}

class _HteFounderStudioEntryState extends State<HteFounderStudioEntry> {
  late final Future<String?> _role = _loadRole();

  Future<String?> _loadRole() async {
    try {
      final role =
          await (widget.loadRole?.call() ??
              Supabase.instance.client.rpc('hte_my_role').then(
                (value) => value?.toString(),
              ));
      return role?.trim().toLowerCase();
    } catch (_) {
      // Fail closed if the role service is unavailable.
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: _role,
      builder: (context, snapshot) {
        if (snapshot.data != 'owner') return const SizedBox.shrink();
        return OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => const HteFounderStudioPage(),
            ),
          ),
          icon: const Icon(Icons.dashboard_customize_outlined),
          label: const Text('Founder Studio'),
        );
      },
    );
  }
}
