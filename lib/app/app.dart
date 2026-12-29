import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_theme.dart';
import '../features/feedback/feedback.dart';
import 'router/app_router.dart';

class InisiatorApp extends ConsumerWidget {
  const InisiatorApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'DOMAS',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      builder: (_, child) => FeedbackListener(router: router, child: child!),
      routerConfig: router,
    );
  }
}
