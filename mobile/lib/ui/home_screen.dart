import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/phone.dart';
import 'common.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = SessionScope.of(context);
    final me = session.me!;
    final profile = me.ownProfile!;
    final firstName = profile.fullName.split(' ').first;

    return Scaffold(
      appBar: AppBar(
        title: const Text('الرئيسية'),
        actions: [
          PopupMenuButton<String>(
            key: const Key('menu'),
            onSelected: (v) {
              if (v == 'logout') session.logout();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'logout', child: Text('تسجيل الخروج')),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('أهلاً $firstName', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 16),
            Card(
              color: theme.colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('رقمك الطبي', style: theme.textTheme.titleSmall),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            profile.patientCode,
                            key: const Key('patient-code'),
                            textDirection: TextDirection.ltr,
                            textAlign: TextAlign.right,
                            style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 1.5),
                          ),
                        ),
                        IconButton(
                          tooltip: 'نسخ',
                          icon: const Icon(Icons.copy),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: profile.patientCode));
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم نسخ الرقم الطبي')));
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(profile.fullName, style: theme.textTheme.titleMedium),
                    Text(
                      formatLocalPhone(me.phone),
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.right,
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'الرقم ده ثابت مدى الحياة. اديه للطبيب أو الصيدلية لما يطلبوه.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text('الخدمات', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            const _ComingSoon(icon: Icons.calendar_month_outlined, title: 'حجز موعد مع طبيب'),
            const _ComingSoon(icon: Icons.receipt_long_outlined, title: 'روشتاتي'),
            const _ComingSoon(icon: Icons.folder_shared_outlined, title: 'ملفي الطبي'),
            const _ComingSoon(icon: Icons.science_outlined, title: 'التحاليل والأشعة'),
          ],
        ),
      ),
    );
  }
}

class _ComingSoon extends StatelessWidget {
  const _ComingSoon({required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        enabled: false,
        leading: Icon(icon),
        title: Text(title),
        trailing: const Chip(label: Text('قريباً')),
      ),
    );
  }
}
