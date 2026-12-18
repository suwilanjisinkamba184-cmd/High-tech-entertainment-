import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'founder_studio_page.dart';
import 'hte_theme.dart';

/// Flutter-owned member area. Supabase RLS remains authoritative for every
/// profile and booking operation; no service-role credentials are used here.
class HteMemberCenterPage extends StatefulWidget {
  const HteMemberCenterPage({super.key});

  @override
  State<HteMemberCenterPage> createState() => _HteMemberCenterPageState();
}

class _HteMemberCenterPageState extends State<HteMemberCenterPage> {
  final SupabaseClient _client = Supabase.instance.client;
  late Future<_MemberData> _data;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  Future<_MemberData> _load() async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Sign in to manage your HTE account.');
    final values = await Future.wait<dynamic>([
      _client
          .from('profiles')
          .select('display_name,bio,phone,avatar_url')
          .eq('id', user.id)
          .maybeSingle(),
      _client
          .from('bookings')
          .select('id,booking_type,requested_date,message,status,created_at')
          .eq('user_id', user.id)
          .order('created_at', ascending: false),
      _client
          .from('contact_messages')
          .select('id,subject,message,created_at')
          .eq('user_id', user.id)
          .order('created_at', ascending: false),
      _client.rpc('hte_my_role'),
    ]);
    final bookings = <Map<String, dynamic>>[
      for (final row in (values[1] as List).whereType<Map>())
        Map<String, dynamic>.from(row),
      for (final row in (values[2] as List).whereType<Map>())
        if ((row['subject']?.toString() ?? '').toLowerCase().startsWith(
          'booking request',
        ))
          <String, dynamic>{
            'id': row['id'],
            'booking_type': row['subject'].toString().replaceFirst(
              RegExp(r'^Booking request\s*[—-]?\s*', caseSensitive: false),
              '',
            ),
            'requested_date': RegExp(
              r'^Preferred date:([^\r\n]+)',
              multiLine: true,
            ).firstMatch(row['message']?.toString() ?? '')?.group(1),
            'message': row['message'],
            'status': 'pending',
            'created_at': row['created_at'],
          },
    ];
    bookings.sort(
      (a, b) => (b['created_at']?.toString() ?? '').compareTo(
        a['created_at']?.toString() ?? '',
      ),
    );
    final profile = values[0] is Map
        ? Map<String, dynamic>.from(values[0] as Map)
        : <String, dynamic>{};
    return _MemberData(
      profile: profile,
      bookings: bookings,
      role: values[3]?.toString() ?? 'member',
    );
  }

  void _refresh() => setState(() => _data = _load());

  Future<void> _editProfile(Map<String, dynamic> profile) async {
    final name = TextEditingController(
      text: profile['display_name']?.toString() ?? '',
    );
    final bio = TextEditingController(text: profile['bio']?.toString() ?? '');
    final phone = TextEditingController(
      text: profile['phone']?.toString() ?? '',
    );
    final avatar = TextEditingController(
      text: profile['avatar_url']?.toString() ?? '',
    );
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit your profile'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                maxLength: 120,
                decoration: const InputDecoration(labelText: 'Display name'),
              ),
              TextField(
                controller: bio,
                maxLength: 2000,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Bio'),
              ),
              TextField(
                controller: phone,
                maxLength: 60,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Phone or WhatsApp',
                ),
              ),
              TextField(
                controller: avatar,
                maxLength: 500,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'Avatar image URL (optional)',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save profile'),
          ),
        ],
      ),
    );
    if (accepted == true) {
      setState(() => _saving = true);
      try {
        final user = _client.auth.currentUser;
        if (user == null) {
          throw StateError('Your session expired. Sign in again.');
        }
        await _client.from('profiles').upsert({
          'id': user.id,
          'display_name': name.text.trim(),
          'bio': bio.text.trim(),
          'phone': phone.text.trim(),
          'avatar_url': avatar.text.trim(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        });
        _refresh();
        if (mounted) _notice('Profile saved.');
      } catch (_) {
        if (mounted) {
          _notice(
            'Your profile could not be saved. Check your connection and try again.',
            error: true,
          );
        }
      } finally {
        if (mounted) setState(() => _saving = false);
      }
    }
    name.dispose();
    bio.dispose();
    phone.dispose();
    avatar.dispose();
  }

  Future<void> _requestBooking() async {
    final user = _client.auth.currentUser;
    if (user == null) return;
    final name = TextEditingController();
    final email = TextEditingController(text: user.email ?? '');
    final service = ValueNotifier<String>('Recording session');
    final date = TextEditingController();
    final message = TextEditingController();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Request a booking'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                maxLength: 120,
                decoration: const InputDecoration(labelText: 'Your name'),
              ),
              TextField(
                controller: email,
                maxLength: 254,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
              ),
              ValueListenableBuilder<String>(
                valueListenable: service,
                builder: (context, value, _) => DropdownButtonFormField<String>(
                  initialValue: value,
                  decoration: const InputDecoration(labelText: 'Service'),
                  items:
                      const [
                            'Recording session',
                            'Beat production',
                            'Mixing and mastering',
                            'Artist promotion',
                            'Music video',
                            'Software development',
                            'Other',
                          ]
                          .map(
                            (x) => DropdownMenuItem(value: x, child: Text(x)),
                          )
                          .toList(),
                  onChanged: (next) {
                    if (next != null) service.value = next;
                  },
                ),
              ),
              TextField(
                controller: date,
                decoration: const InputDecoration(
                  labelText: 'Preferred date (optional)',
                  hintText: 'YYYY-MM-DD',
                ),
              ),
              TextField(
                controller: message,
                maxLength: 3000,
                minLines: 3,
                maxLines: 5,
                decoration: const InputDecoration(labelText: 'Project details'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Send request'),
          ),
        ],
      ),
    );
    if (accepted == true) {
      if (name.text.trim().isEmpty || email.text.trim().isEmpty) {
        _notice('Enter your name and email before sending.', error: true);
      } else {
        setState(() => _saving = true);
        try {
          final serviceName = service.value;
          await _client.rpc(
            'submit_booking_request',
            params: {
              'p_name': name.text.trim(),
              'p_email': email.text.trim(),
              'p_subject': 'Booking request — $serviceName',
              'p_message':
                  'Service: $serviceName\nPreferred date: ${date.text.trim().isEmpty ? 'Flexible' : date.text.trim()}\nPreferred time: Flexible\nPhone / WhatsApp: Not provided\n\nProject details:\n${message.text.trim()}',
            },
          );
          _refresh();
          if (mounted) {
            _notice(
              'Booking request sent. HTE will reply to confirm the details.',
            );
          }
        } catch (_) {
          if (mounted) {
            _notice(
              'Your booking request could not be sent. Try again in a moment.',
              error: true,
            );
          }
        } finally {
          if (mounted) setState(() => _saving = false);
        }
      }
    }
    name.dispose();
    email.dispose();
    date.dispose();
    message.dispose();
    service.dispose();
  }

  void _notice(String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? HteColors.danger : HteColors.surfaceRaised,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('HTE Member Centre')),
    body: FutureBuilder<_MemberData>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _state('Account details are unavailable.', retry: _refresh);
        }
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: HteColors.gold),
          );
        }
        final data = snapshot.data!;
        final profile = data.profile;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            Card(
              color: HteColors.surface,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile['display_name']?.toString().trim().isNotEmpty ==
                              true
                          ? profile['display_name'].toString()
                          : (_client.auth.currentUser?.email ?? 'HTE Member'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _client.auth.currentUser?.email ?? '',
                      style: const TextStyle(color: HteColors.secondaryText),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Account role: ${data.role}',
                      style: const TextStyle(color: HteColors.gold),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _saving
                              ? null
                              : () => _editProfile(profile),
                          icon: const Icon(Icons.edit_outlined),
                          label: const Text('Edit profile'),
                        ),
                        FilledButton.icon(
                          onPressed: _saving ? null : _requestBooking,
                          icon: const Icon(Icons.event_available_outlined),
                          label: const Text('Request a booking'),
                        ),
                        IconButton(
                          onPressed: _saving ? null : _refresh,
                          tooltip: 'Refresh account',
                          icon: const Icon(Icons.refresh),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Your booking requests',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            if (data.bookings.isEmpty)
              const _AccountEmpty(
                text: 'Booking requests you send to HTE will appear here.',
              )
            else
              ...data.bookings.map(
                (booking) => Card(
                  color: HteColors.surface,
                  child: ListTile(
                    leading: const Icon(
                      Icons.event_note_outlined,
                      color: HteColors.gold,
                    ),
                    title: Text(
                      booking['booking_type']?.toString().trim().isNotEmpty ==
                              true
                          ? booking['booking_type'].toString()
                          : 'Service request',
                    ),
                    subtitle: Text(
                      'Status: ${booking['status'] ?? 'pending'}${booking['requested_date'] == null ? '' : '\nPreferred date: ${booking['requested_date']}'}',
                    ),
                    isThreeLine: booking['requested_date'] != null,
                  ),
                ),
              ),
            if (data.role.toLowerCase() == 'owner') ...[
              const SizedBox(height: 20),
              const SizedBox(height: 6),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => const HteFounderStudioPage(),
                  ),
                ),
                icon: const Icon(Icons.admin_panel_settings_outlined),
                label: const Text('Open Founder Studio'),
              ),
            ],
            if (_saving)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(
                  child: CircularProgressIndicator(color: HteColors.gold),
                ),
              ),
          ],
        );
      },
    ),
  );

  Widget _state(String text, {VoidCallback? retry}) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, textAlign: TextAlign.center),
          if (retry != null) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: retry,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ],
      ),
    ),
  );
}

class _MemberData {
  const _MemberData({
    required this.profile,
    required this.bookings,
    required this.role,
  });
  final Map<String, dynamic> profile;
  final List<Map<String, dynamic>> bookings;
  final String role;
}

class _AccountEmpty extends StatelessWidget {
  const _AccountEmpty({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Card(
    color: HteColors.surface,
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Text(text, style: const TextStyle(color: HteColors.secondaryText)),
    ),
  );
}
