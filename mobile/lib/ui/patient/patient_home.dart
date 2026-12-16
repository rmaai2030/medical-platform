import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../clinic/models.dart';
import '../../core/phone.dart';
import '../common.dart';
import '../kit.dart';
import 'booking.dart';
import 'patient_records.dart';

class PatientHome extends StatelessWidget {
  const PatientHome({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = SessionScope.of(context);
    final me = session.me!;
    final profile = me.ownProfile!;
    final firstName = profile.fullName.split(' ').first;

    return Scaffold(
      appBar: AppBar(title: const Text('الرئيسية'), actions: const [AccountMenu()]),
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
                    Text(formatLocalPhone(me.phone), textDirection: TextDirection.ltr, textAlign: TextAlign.right, style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 8),
                    Text('الرقم ده ثابت مدى الحياة. اديه للطبيب أو الصيدلية لما يطلبوه.', style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ),
            if (session.isDemo) const _Services() else ..._comingSoon(),
          ],
        ),
      ),
    );
  }

  List<Widget> _comingSoon() => const [
        SectionTitle('الخدمات'),
        _ComingSoon(icon: Icons.calendar_month_outlined, title: 'حجز موعد مع طبيب'),
        _ComingSoon(icon: Icons.receipt_long_outlined, title: 'روشتاتي'),
        _ComingSoon(icon: Icons.folder_shared_outlined, title: 'ملفي الطبي'),
        _ComingSoon(icon: Icons.science_outlined, title: 'التحاليل والأشعة'),
      ];
}

class _Services extends StatelessWidget {
  const _Services();

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final patientId = currentAccount(context).patientId!;
    final upcoming = store
        .appointmentsOfPatient(patientId)
        .where((a) => a.status == ApptStatus.booked && a.start.isAfter(DateTime.now().subtract(const Duration(hours: 1))))
        .toList();
    final openRx = store.prescriptionsOfPatient(patientId).where((r) => !r.closed).toList();
    final ready = store.ordersOfPatient(patientId).where((o) => o.status == OrderStatus.resultReady).toList();

    void open(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (upcoming.isNotEmpty) ...[
          const SectionTitle('موعدك الجاي'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.event_available),
              title: Text(store.doctor(upcoming.first.doctorId).name),
              subtitle: Text('${fmtDayTime(upcoming.first.start)}\n${store.doctor(upcoming.first.doctorId).clinic}'),
              isThreeLine: true,
              onTap: () => open(const MyAppointmentsScreen()),
            ),
          ),
        ],
        if (ready.isNotEmpty)
          Card(
            color: const Color(0xFFDDF3E4),
            child: ListTile(
              leading: const Icon(Icons.task_alt, color: Color(0xFF1B6B3A)),
              title: Text('نتيجة جاهزة: ${ready.first.tests.join('، ')}'),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => open(OrderDetailScreen(orderId: ready.first.id)),
            ),
          ),
        const SectionTitle('الخدمات'),
        _Tile(key: const Key('tile-book'), icon: Icons.calendar_month_outlined, title: 'حجز موعد مع طبيب', onTap: () => open(const FindDoctorScreen())),
        _Tile(icon: Icons.event_note_outlined, title: 'مواعيدي', badge: upcoming.isEmpty ? null : '${upcoming.length}', onTap: () => open(const MyAppointmentsScreen())),
        _Tile(
          key: const Key('tile-rx'),
          icon: Icons.receipt_long_outlined,
          title: 'روشتاتي',
          badge: openRx.isEmpty ? null : '${openRx.length}',
          onTap: () => open(const MyPrescriptionsScreen()),
        ),
        _Tile(key: const Key('tile-results'), icon: Icons.science_outlined, title: 'التحاليل والأشعة', onTap: () => open(const MyOrdersScreen())),
        _Tile(key: const Key('tile-record'), icon: Icons.folder_shared_outlined, title: 'ملفي الطبي', onTap: () => open(const MedicalRecordScreen())),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({super.key, required this.icon, required this.title, required this.onTap, this.badge});
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
        title: Text(title),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (badge != null) StatusChip(badge!, tone: Tone.info),
            const Icon(Icons.chevron_left),
          ],
        ),
        onTap: onTap,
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
      child: ListTile(enabled: false, leading: Icon(icon), title: Text(title), trailing: const Chip(label: Text('قريباً'))),
    );
  }
}
