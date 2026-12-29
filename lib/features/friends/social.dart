import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/app_config.dart';
import '../../core/utils/formatters.dart';
import '../auth/application/auth_providers.dart';
import '../split_bills/domain/split_bill.dart';

typedef RowData = Map<String, dynamic>;
final socialProvider = Provider((ref) {
  final id = ref.watch(authControllerProvider.select((a) => a.user?.id));
  final client = ref.watch(supabaseClientProvider);
  return id == null || client == null ? null : Social(client, id);
});

class Social {
  Social(this.client, this.id);
  final SupabaseClient client;
  final String id;
  Future<RowData> call(String action, [RowData args = const {}]) async {
    if (client.auth.currentUser?.id != id) throw StateError('Sesi berubah');
    final data = await client.rpc(
      'domas_social',
      params: {'action': action, 'args': args},
    );
    return Map<String, dynamic>.from(data as Map);
  }
}

final profileProvider = FutureProvider(
  (ref) async =>
      (await ref.watch(socialProvider)?.call('profile'))?['handle'] as String?,
);
final inboxProvider = StreamProvider.autoDispose<List<RowData>>((ref) {
  final s = ref.watch(socialProvider);
  if (s == null) return Stream.value([]);
  return s.client
      .from('domas_inbox')
      .stream(primaryKey: ['id'])
      .eq('recipient', s.id)
      .order('created_at', ascending: false);
});
String? usernameError(String value) =>
    RegExp(r'^[a-zA-Z0-9_]{3,24}$').hasMatch(value.trim())
    ? null
    : 'Gunakan 3–24 huruf, angka, atau garis bawah.';
String? inviteToken(String input) {
  final m = RegExp(
    r'(?:^|/teman/)([a-fA-F0-9]{8}-(?:[a-fA-F0-9]{4}-){3}[a-fA-F0-9]{12})$',
  ).firstMatch(input.trim());
  return m?.group(1);
}

String errorText(Object e) {
  if (e is PostgrestException) {
    if (e.code == '23505') {
      return 'Username sudah dipakai atau relasi sudah ada.';
    }
    if (e.code == 'P0001') return e.message;
  }
  return 'Tidak dapat terhubung. Coba lagi.';
}

void notice(BuildContext c, String message) {
  if (c.mounted) {
    ScaffoldMessenger.of(c)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class UsernameGate extends ConsumerStatefulWidget {
  const UsernameGate({super.key, required this.child});
  final Widget child;
  @override
  ConsumerState<UsernameGate> createState() => _Gate();
}

class _Gate extends ConsumerState<UsernameGate> {
  String name = '';
  String? error;
  bool saving = false;
  Future<void> save() async {
    if (saving) return;
    setState(() => error = usernameError(name));
    if (error != null) return;
    setState(() => saving = true);
    try {
      await ref.read(socialProvider)!.call('claim', {
        'query': name.trim().toLowerCase(),
      });
      if (mounted) ref.invalidate(profileProvider);
    } catch (e) {
      if (mounted) setState(() => error = errorText(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(socialProvider) == null) return widget.child;
    final profile = ref.watch(profileProvider);
    if (profile.asData?.value != null) return widget.child;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'DOMAS   /   PROFIL',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 16),
                  if (profile.isLoading)
                    const LinearProgressIndicator()
                  else if (profile.hasError) ...[
                    const Text('Profil belum bisa dimuat.'),
                    OutlinedButton(
                      onPressed: () => ref.invalidate(profileProvider),
                      child: const Text('Coba lagi'),
                    ),
                  ] else ...[
                    Text(
                      'Pilih username',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Teman dapat menemukan akunmu lewat username ini. Pilih dengan teliti karena username tidak dapat diubah di sini.',
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      enabled: !saving,
                      onChanged: (v) => name = v,
                      onSubmitted: (_) => save(),
                      decoration: InputDecoration(
                        prefixText: '@',
                        labelText: 'Username',
                        border: const OutlineInputBorder(),
                        errorText: error,
                        errorMaxLines: 3,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: saving ? null : save,
                      child: Text(
                        saving ? 'Menyimpan…' : 'Simpan dan lanjutkan',
                      ),
                    ),
                  ],
                  TextButton(
                    onPressed: () =>
                        ref.read(authControllerProvider.notifier).signOut(),
                    child: const Text('Keluar'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<bool> confirm(
  BuildContext c,
  String title,
  String body,
  String action,
) async =>
    await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;
List<RowData> friends(RowData data) => (data['people'] as List)
    .cast<RowData>()
    .where((p) => p['state'] == 'Teman')
    .toList();

class FriendsPage extends ConsumerStatefulWidget {
  const FriendsPage({super.key, this.token});
  final String? token;
  @override
  ConsumerState<FriendsPage> createState() => _FriendsState();
}

class _FriendsState extends ConsumerState<FriendsPage> {
  final query = TextEditingController();
  RowData? data;
  bool busy = false;
  String? error;
  Social get api => ref.read(socialProvider)!;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        run(() async {
          if (widget.token != null) await search(widget.token!);
        });
      }
    });
  }

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  Future<void> run([Future<void> Function()? task]) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await task?.call();
      if (!mounted) return;
      final d = await api.call('list');
      if (mounted) setState(() => data = d);
    } catch (e) {
      if (mounted) setState(() => error = errorText(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> search(String input) async {
    final token = inviteToken(input);
    final p = await api.call(
      'search',
      token == null ? {'query': input.trim()} : {'token': token},
    );
    if (!mounted) return;
    if (p.isEmpty) {
      notice(context, 'Akun tidak ditemukan atau undangan kedaluwarsa.');
      return;
    }
    if (await confirm(
          context,
          'Tambah teman?',
          '${p['name']}  ·  @${p['handle']}',
          'Kirim permintaan',
        ) &&
        mounted) {
      await api.call('request', {'peer': p['peer']});
      if (mounted) {
        query.clear();
        notice(context, 'Permintaan terkirim.');
      }
    }
  }

  Future<void> invite() async {
    final t = (await api.call('invite'))['token'];
    if (!mounted) return;
    final base = AppConfig.hasGuestBaseUrl
        ? AppConfig.guestBaseUrl.replaceFirst(RegExp(r'/+$'), '')
        : (Uri.base.scheme.startsWith('http') ? Uri.base.origin : '');
    final link = base.startsWith('http') ? '$base/teman/$t' : '$t';
    await showDialog<void>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Undangan teman'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              QrImageView(data: link, size: 192, backgroundColor: Colors.white),
              const Text(
                'Berlaku 24 jam. Kode baru menggantikan kode sebelumnya.',
              ),
              SelectableText(link),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: link));
              if (d.mounted) Navigator.pop(d);
            },
            child: const Text('Salin undangan'),
          ),
        ],
      ),
    );
  }

  Future<void> scan() async {
    bool done = false;
    final token = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Pindai QR teman'),
        content: SizedBox(
          width: 300,
          height: 300,
          child: MobileScanner(
            errorBuilder: (_, _) => const Center(
              child: Text(
                'Kamera tidak tersedia. Tempel tautan di kolom pencarian.',
              ),
            ),
            onDetect: (capture) {
              final t = inviteToken(
                capture.barcodes.firstOrNull?.rawValue ?? '',
              );
              if (!done && t != null && d.mounted) {
                done = true;
                Navigator.pop(d, t);
              }
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: const Text('Batal'),
          ),
        ],
      ),
    );
    if (token != null && mounted) await search(token);
  }

  Widget person(RowData p) {
    final state = p['state'];
    final actions = <String, String>{
      if (state == 'Masuk') 'accept': 'Terima',
      if (state == 'Masuk' || state == 'Terkirim')
        'reject': state == 'Masuk' ? 'Tolak' : 'Batalkan',
      if (state == 'Diblokir') 'unblock': 'Buka blokir' else 'block': 'Blokir',
    };
    return Card(
      child: ListTile(
        title: Text(p['name'] as String),
        subtitle: Text('@${p['handle']}'),
        trailing: PopupMenuButton<String>(
          enabled: !busy,
          tooltip: 'Kelola @${p['handle']}',
          itemBuilder: (_) => [
            for (final a in actions.entries)
              PopupMenuItem(value: a.key, child: Text(a.value)),
          ],
          onSelected: (key) => run(() async {
            if (key == 'block' &&
                !await confirm(
                  context,
                  'Blokir @${p['handle']}?',
                  'Pertemanan dan permintaan akan dihapus. Pengingat langsung dihentikan.',
                  'Blokir',
                )) {
              return;
            }
            await api.call(key, {'peer': p['peer']});
          }),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final people = (data?['people'] as List? ?? []).cast<RowData>();
    return RefreshIndicator(
      onRefresh: run,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(18),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Teman',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
              IconButton(
                onPressed: busy ? null : () => run(),
                tooltip: 'Muat ulang',
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          if (data != null) Text('@${data!['handle']}'),
          const SizedBox(height: 16),
          TextField(
            controller: query,
            enabled: !busy,
            onSubmitted: (v) => run(() => search(v)),
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              labelText: 'Email, @username, atau tautan',
              suffixIcon: IconButton(
                tooltip: 'Cari teman',
                onPressed: () => run(() => search(query.text)),
                icon: const Icon(Icons.search),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              FilledButton.icon(
                onPressed: busy ? null : () => run(invite),
                icon: const Icon(Icons.qr_code),
                label: const Text('QR & tautan'),
              ),
              OutlinedButton.icon(
                onPressed: busy ? null : () => run(scan),
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Pindai QR'),
              ),
            ],
          ),
          if (busy) const LinearProgressIndicator(),
          if (error != null) Text(error!),
          if (people.isEmpty && !busy)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Cari teman atau bagikan undangan untuk mulai membagi tagihan.',
              ),
            ),
          for (final state in ['Masuk', 'Teman', 'Terkirim', 'Diblokir'])
            if (people.any((p) => p['state'] == state)) ...[
              Padding(
                padding: const EdgeInsets.only(top: 20, bottom: 6),
                child: Text(
                  state == 'Masuk' ? 'Permintaan masuk' : state,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              ...people.where((p) => p['state'] == state).map(person),
            ],
        ],
      ),
    );
  }
}

Future<RowData?> pickFriend(
  BuildContext c,
  WidgetRef ref,
  Set<String?> excluded,
) async {
  try {
    final list = friends(await ref.read(socialProvider)!.call('list'))
        .where((p) => !excluded.contains(p['peer']));
    if (!c.mounted) return null;
    return await showDialog<RowData>(
      context: c,
      builder: (d) => SimpleDialog(
        title: const Text('Pilih teman'),
        children: [
          if (list.isEmpty)
            const ListTile(
              title: Text('Belum ada teman lain. Tambahkan lewat menu Teman.'),
            ),
          for (final p in list)
            ListTile(
              title: Text('@${p['handle']}'),
              subtitle: Text(p['name'] as String),
              onTap: () => Navigator.pop(d, p),
            ),
        ],
      ),
    );
  } catch (e) {
    if (c.mounted) notice(c, errorText(e));
    return null;
  }
}

String requestId() {
  final r = Random.secure();
  return List.generate(32, (_) => r.nextInt(16).toRadixString(16)).join();
}

Future<void> remind(
  BuildContext c,
  WidgetRef ref,
  String bill,
  List<SplitBillMember> members,
) async {
  final api = ref.read(socialProvider);
  if (api == null) return;
  try {
    final people = friends(await api.call('list'));
    final unpaid = members.where((m) => !m.isPaid && m.amountOwed > 0);
    final eligible = unpaid
        .where((m) => people.any((p) => p['peer'] == m.friendId))
        .toList();
    if (!c.mounted) return;
    final choice = await showDialog<int>(
      context: c,
      builder: (d) => SimpleDialog(
        title: const Text('Pengingat DOMAS'),
        children: [
          if (eligible.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.group_outlined),
              title: Text('Ingatkan semua (${eligible.length})'),
              onTap: () => Navigator.pop(d, -1),
            ),
          if (unpaid.isEmpty)
            const ListTile(title: Text('Tidak ada tagihan tertunggak.')),
          for (final m in unpaid)
            ListTile(
              title: Text(m.name),
              subtitle: Text(
                eligible.contains(m)
                    ? 'Ingatkan @${people.firstWhere((p) => p['peer'] == m.friendId)['handle']}'
                    : m.friendId == null
                    ? 'Hubungkan ke teman'
                    : 'Teman tidak tersedia',
              ),
              enabled: m.friendId == null || eligible.contains(m),
              trailing: Icon(
                m.friendId == null ? Icons.link : Icons.notifications_outlined,
              ),
              onTap: () => Navigator.pop(d, m.id),
            ),
        ],
      ),
    );
    if (!c.mounted || choice == null) return;
    final chosen = unpaid.where((m) => choice == -1 || choice == m.id).toList();
    if (choice != -1 && chosen.first.friendId == null) {
      final p = await pickFriend(
        c,
        ref,
        members.map((m) => m.friendId).toSet(),
      );
      if (!c.mounted || p == null) return;
      if (!await confirm(
        c,
        'Hubungkan ${chosen.first.name}?',
        '@${p['handle']} akan bisa melihat seluruh rincian setelah menerima pengingat.',
        'Hubungkan',
      )) {
        return;
      }
      await api.call('link', {
        'bill': bill,
        'member': choice,
        'peer': p['peer'],
      });
      if (c.mounted) notice(c, 'Terhubung. Pilih Ingatkan untuk mengirim.');
      return;
    }
    final targets = chosen
        .where(eligible.contains)
        .map((m) => m.friendId)
        .toList();
    final names = people
        .where((p) => targets.contains(p['peer']))
        .map((p) => '@${p['handle']}')
        .join(', ');
    if (!await confirm(
      c,
      'Kirim pengingat?',
      '$names\n${chosen.length - targets.length} peserta dilewati.',
      'Kirim',
    )) {
      return;
    }
    final args = {
      'bill': bill,
      if (choice != -1) 'member': choice,
      'targets': targets,
      'request': requestId(),
    };
    RowData result;
    try {
      result = await api.call('send', args);
    } on PostgrestException {
      rethrow;
    } catch (_) {
      if (!c.mounted ||
          !await confirm(
            c,
            'Pengiriman belum terkonfirmasi',
            'Ulangi permintaan yang sama tanpa membuat pengingat ganda?',
            'Coba lagi',
          )) {
        return;
      }
      result = await api.call('send', args);
    }
    final count = result['count'] as int;
    if (c.mounted) {
      notice(c, '$count terkirim, ${chosen.length - count} dilewati.');
    }
  } catch (e) {
    if (c.mounted) notice(c, errorText(e));
  }
}

class ReminderPage extends ConsumerStatefulWidget {
  const ReminderPage({super.key, required this.id});
  final String id;
  @override
  ConsumerState<ReminderPage> createState() => _ReminderState();
}

class _ReminderState extends ConsumerState<ReminderPage> {
  late Future<RowData> result = load();
  Future<RowData> load() async {
    final api = ref.read(socialProvider)!;
    final row = await api.client
        .from('domas_inbox')
        .select('bill')
        .eq('id', widget.id)
        .single();
    final data = await api.call('details', row);
    await api.call('read', {'id': widget.id});
    return data;
  }

  @override
  void didUpdateWidget(ReminderPage old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id) result = load();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<RowData>(
    future: result,
    builder: (c, s) {
      if (s.hasError) {
        return Center(
          child: TextButton(
            onPressed: () => setState(() => result = load()),
            child: const Text('Tagihan tidak tersedia. Coba lagi'),
          ),
        );
      }
      if (s.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      final d = s.requireData;
      String money(dynamic n) => CurrencyFormatter.formatIdr(n as num);
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            d['title'] as String,
            style: Theme.of(c).textTheme.headlineMedium,
          ),
          Text(
            'Total ${money(d['total'])} · Pajak ${money(d['tax'])} · Diskon ${money(d['discount'])}',
          ),
          if (d['payment'] != null)
            SelectableText('Pembayaran: ${d['payment']}'),
          const Divider(),
          const Text('Peserta'),
          for (final m in d['members'] as List)
            ListTile(
              title: Text('${m['name']}'),
              subtitle: Text(m['paid'] == true ? 'Lunas' : 'Belum lunas'),
              trailing: Text(money(m['amount'])),
            ),
          const Divider(),
          const Text('Pesanan'),
          for (final i in d['items'] as List? ?? [])
            ListTile(
              title: Text("${i['qty']} × ${i['name']}"),
              subtitle: Text("${i['people'] ?? ''}"),
              trailing: Text(money(i['price'] * i['qty'])),
            ),
        ],
      );
    },
  );
}
