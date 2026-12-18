import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'founder_studio_page.dart';

class HteFounderStudioEntry extends StatefulWidget {
  const HteFounderStudioEntry({super.key});

  @override
  State<HteFounderStudioEntry> createState() => _HteFounderStudioEntryState();
}

class _HteFounderStudioEntryState extends State<HteFounderStudioEntry> {
  late final Future<bool> _ownerAccess = _checkOwnerAccess();

  Future<bool> _checkOwnerAccess() async {
    try {
      final role = await Supabase.instance.client.rpc('hte_my_role');
      return role?.toString().trim().toLowerCase() == 'owner';
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _ownerAccess,
      builder: (context, snapshot) {
        if (snapshot.data != true) return const SizedBox.shrink();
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
