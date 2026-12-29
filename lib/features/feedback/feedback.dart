import 'package:flutter/foundation.dart';

import '../../core/theme/app_colors.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../auth/application/auth_providers.dart';

const channel = MethodChannel('domas/feedback');
bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
bool _open = false;

String feedbackPage(Uri uri) {
  final path = uri.pathSegments.firstOrNull;
  return const {
        'beranda',
        'profil',
        'teman',
        'pengingat',
        'guest',
        'saldo',
        'transaksi',
        'anggaran',
        'split-bill',
        'langganan',
        'laporan',
        'login',
        'register',
      }.contains(path)
      ? path!
      : 'domas';
}

class FeedbackListener extends StatefulWidget {
  const FeedbackListener({
    super.key,
    required this.router,
    required this.child,
  });
  final GoRouter router;
  final Widget child;
  @override
  State<FeedbackListener> createState() => _ListenerState();
}

class _ListenerState extends State<FeedbackListener> {
  @override
  void initState() {
    super.initState();
    if (_android) {
      channel.setMethodCallHandler((call) async {
        if (!mounted ||
            call.method != 'shake' ||
            WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed)
          return;
        final nav = widget.router.routerDelegate.navigatorKey.currentState;
        if (nav?.overlay != null)
          await showFeedbackForm(
            nav!.overlay!.context,
            widget.router.routeInformationProvider.value.uri,
          );
      });
    }
  }

  @override
  void dispose() {
    if (_android) channel.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

Future<void> showFeedbackForm(BuildContext context, Uri uri) async {
  if (_open) return;
  _open = true;
  try {
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      constraints: const BoxConstraints(maxWidth: 520),
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => FeedbackForm(page: feedbackPage(uri)),
    );
  } finally {
    _open = false;
  }
}

class FeedbackSettings extends StatefulWidget {
  const FeedbackSettings({super.key});
  @override
  State<FeedbackSettings> createState() => _SettingsState();
}

class _SettingsState extends State<FeedbackSettings> {
  bool? enabled;
  @override
  void initState() {
    super.initState();
    if (_android) load();
  }

  Future<void> load() async {
    try {
      final value = await channel.invokeMethod<bool>('enabled');
      if (mounted) setState(() => enabled = value);
    } on MissingPluginException {
      return;
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Column(
      children: [
        ListTile(
          leading: const Icon(Icons.feedback_outlined),
          title: const Text('Masukan & laporan'),
          subtitle: const Text('Laporkan masalah atau usulkan fitur'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => showFeedbackForm(context, GoRouterState.of(context).uri),
        ),
        if (enabled != null)
          SwitchListTile(
            title: const Text('Goyang HP untuk memberi masukan'),
            value: enabled!,
            onChanged: (value) async {
              await channel.invokeMethod<void>('toggle', value);
              if (mounted) setState(() => enabled = value);
            },
          ),
      ],
    ),
  );
}

class FeedbackForm extends ConsumerStatefulWidget {
  const FeedbackForm({super.key, required this.page});
  final String page;
  @override
  ConsumerState<FeedbackForm> createState() => _FormState();
}

class _FormState extends ConsumerState<FeedbackForm> {
  final message = TextEditingController();
  String category = 'Masalah';
  bool submitting = false;
  String? status;
  @override
  void dispose() {
    message.dispose();
    super.dispose();
  }

  Future<void> submit(String mode) async {
    final body = message.text.trim();
    if (body.isEmpty) {
      setState(() => status = 'Tulis masukan terlebih dahulu.');
      return;
    }
    setState(() {
      submitting = true;
      status = null;
    });
    try {
      final text = 'DOMAS • $category • ${widget.page}\n$body';
      if (mode == 'copy') {
        await Clipboard.setData(ClipboardData(text: text));
        if (mounted) setState(() => status = 'Masukan disalin.');
      } else if (mode == 'share') {
        await channel.invokeMethod<void>('share', text);
      } else {
        final db = ref.read(supabaseClientProvider)!;
        final uid = db.auth.currentUser!.id;
        await db.from('domas_feedback').insert({
          'user_id': uid,
          'category': category,
          'page': widget.page,
          'message': body,
        });
        if (!mounted) return;
        final messenger = ScaffoldMessenger.of(context);
        Navigator.pop(context);
        messenger.showSnackBar(
          const SnackBar(content: Text('Terima kasih! Masukan terkirim.')),
        );
      }
    } catch (_) {
      if (mounted)
        setState(
          () => status = 'Belum bisa menyelesaikan tindakan. Coba lagi atau salin masukan.',
        );
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final signedIn =
        ref.watch(supabaseClientProvider)?.auth.currentUser != null;
    final page =
        const {
          'guest': 'Tagihan tamu',
          'pengingat': 'Rincian tagihan',
          'split-bill': 'Split Bill',
          'login': 'Masuk',
          'register': 'Daftar',
          'domas': 'DOMAS',
        }[widget.page] ??
        '${widget.page[0].toUpperCase()}${widget.page.substring(1)}';
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final large = scale > 1.25;
    const muted = TextStyle(
      fontSize: 13,
      height: 1.4,
      color: AppColors.onSurfaceVariant,
    );
    const label = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: AppColors.onSurface,
    );
    final primary = signedIn
        ? 'send'
        : _android
        ? 'share'
        : 'copy';
    Widget action(String mode, IconData icon, String title) =>
        IconButton.outlined(
          tooltip: title,
          onPressed: submitting ? null : () => submit(mode),
          style: IconButton.styleFrom(
            minimumSize: const Size.square(48),
            side: const BorderSide(color: AppColors.surfaceContainerHigh),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          icon: Icon(icon, size: 21, color: AppColors.onSurface),
        );
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Beri masukan',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.onSurface,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text('Halaman $page', style: muted),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Batal',
                          onPressed: submitting
                              ? null
                              : () => Navigator.pop(context),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    const Text('Kategori', style: label),
                    const SizedBox(height: 8),
                    LayoutBuilder(
                      builder: (context, box) {
                        final vertical = box.maxWidth < 265 * scale;
                        return DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.surfaceLow,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Wrap(
                              children: [
                                for (final type in [
                                  'Masalah',
                                  'Saran',
                                  'Lainnya',
                                ])
                                  SizedBox(
                                    width: vertical
                                        ? box.maxWidth - 8
                                        : (box.maxWidth - 8) / 3,
                                    child: Semantics(
                                      selected: type == category,
                                      child: TextButton(
                                        style: TextButton.styleFrom(
                                          minimumSize: const Size(0, 46),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 2,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              11,
                                            ),
                                          ),
                                          foregroundColor: type == category
                                              ? AppColors.onTintBlue
                                              : AppColors.onSurfaceVariant,
                                          backgroundColor: type == category
                                              ? Colors.white
                                              : Colors.transparent,
                                          side: type == category
                                              ? const BorderSide(
                                                  color:
                                                      AppColors.googleBlueDark,
                                                )
                                              : BorderSide.none,
                                          textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        onPressed: submitting
                                            ? null
                                            : () => setState(() {
                                                category = type;
                                                status = null;
                                              }),
                                        child: Text(type),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 18),
                    const Text('Pesan Anda', style: label),
                    const SizedBox(height: 8),
                    TextField(
                      controller: message,
                      enabled: !submitting,
                      minLines: MediaQuery.viewInsetsOf(context).bottom > 0
                          ? 3
                          : 4,
                      maxLines: 6,
                      maxLength: 2000,
                      onChanged: (_) {
                        if (status != null) setState(() => status = null);
                      },
                      buildCounter:
                          (
                            _, {
                            required currentLength,
                            required isFocused,
                            required maxLength,
                          }) => currentLength == 0
                          ? null
                          : Text('$currentLength / $maxLength', style: muted),
                      decoration: InputDecoration(
                        contentPadding: const EdgeInsets.all(14),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        hintStyle: muted.copyWith(fontSize: 15),
                        hintMaxLines: 3,
                        hintText: category == 'Masalah'
                            ? 'Ceritakan masalah yang Anda alami…'
                            : 'Tulis masukan di sini…',
                      ),
                    ),
                    if (status != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(status!, style: label),
                      ),
                    const SizedBox(height: 12),
                    Text(
                      signedIn
                          ? 'DOMAS menerima ID akun, halaman, kategori, dan pesan. Jangan sertakan PIN atau data keuangan.'
                          : 'Masuk untuk mengirim langsung ke DOMAS. Hindari PIN dan data keuangan.',
                      style: muted,
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1, color: AppColors.surfaceContainer),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: Row(
                children: [
                  if (primary != 'copy') ...[
                    action('copy', Icons.copy_rounded, 'Salin'),
                    const SizedBox(width: 8),
                  ],
                  if (signedIn && _android) ...[
                    action('share', Icons.share_outlined, 'Bagikan'),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 10,
                        ),
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: submitting ? null : () => submit(primary),
                      child: Text(
                        submitting
                            ? 'Memproses…'
                            : signedIn
                            ? (large ? 'Kirim' : 'Kirim ke DOMAS')
                            : _android
                            ? 'Bagikan'
                            : 'Salin',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
