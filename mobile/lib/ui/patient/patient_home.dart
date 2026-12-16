import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../clinic/models.dart';
import '../../core/phone.dart';
import '../common.dart';
import '../kit.dart';
import 'booking.dart';
import 'health.dart';
import 'more.dart';
import 'service_booking.dart';
import 'patient_records.dart';

class PatientHome extends StatelessWidget {
  const PatientHome({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = SessionScope.of(context);
    final me = session.me!;
    final own = me.ownProfile!;
    final rec = session.isDemo ? ClinicScope.of(context).patient(activePatientId(context)) : null;
    final profile = (fullName: rec?.fullName ?? own.fullName, patientCode: rec?.code ?? own.patientCode);
    final isFamily = rec != null && rec.id != currentAccount(context).patientId;
    final firstName = profile.fullName.split(' ').first;

    return Scaffold(
      appBar: AppBar(
        title: const Text('الرئيسية'),
        actions: [
          if (session.isDemo) const _Bell(),
          const AccountMenu(),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                Expanded(child: Text(isFamily ? 'ملف $firstName' : 'أهلاً $firstName', style: theme.textTheme.headlineSmall)),
                if (session.isDemo)
                  TextButton.icon(
                    key: const Key('switch-profile'),
                    icon: const Icon(Icons.family_restroom),
                    label: const Text('الأسرة'),
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const FamilyScreen())),
                  ),
              ],
            ),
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
    final patientId = activePatientId(context);
    final upcoming = store
        .appointmentsOfPatient(patientId)
        .where((a) => a.status == ApptStatus.booked && a.start.isAfter(DateTime.now().subtract(const Duration(hours: 1))))
        .toList();
    final openRx = store.prescriptionsOfPatient(patientId).where((r) => !r.closed).toList();
    final ready = store.ordersOfPatient(patientId).where((o) => o.status == OrderStatus.resultReady).toList();
    final ads = store.adsFor(store.patient(patientId).governorate);

    void open(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        TextField(
          key: const Key('home-search'),
          readOnly: false,
          textInputAction: TextInputAction.search,
          onSubmitted: (q) => open(FindDoctorScreen(initialQuery: q)),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.auto_awesome),
            hintText: 'دوّر بكلامك: دكتور باطنة أقرب موعد',
          ),
        ),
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
          QueueBanner(appointmentId: upcoming.first.id),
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
        if (ads.isNotEmpty) ...[
          const SectionTitle('عروض'),
          SizedBox(
            height: 132,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [for (final a in ads) _AdCard(ad: a)],
            ),
          ),
        ],
        const SectionTitle('الخدمات'),
        _Tile(key: const Key('tile-book'), icon: Icons.calendar_month_outlined, title: 'احجز: دكتور أو تحليل أو أشعة', onTap: () => open(const FindDoctorScreen())),
        _Tile(icon: Icons.event_note_outlined, title: 'مواعيدي', badge: upcoming.isEmpty ? null : '${upcoming.length}', onTap: () => open(const MyAppointmentsScreen())),
        _Tile(
          key: const Key('tile-rx'),
          icon: Icons.receipt_long_outlined,
          title: 'روشتاتي',
          badge: openRx.isEmpty ? null : '${openRx.length}',
          onTap: () => open(const MyPrescriptionsScreen()),
        ),
        _Tile(key: const Key('tile-results'), icon: Icons.science_outlined, title: 'التحاليل والأشعة', onTap: () => open(const MyOrdersScreen())),
        _Tile(
          key: const Key('tile-messages'),
          icon: Icons.chat_outlined,
          title: 'رسائلي مع الدكتور والصيدلية',
          badge: store.threadsOfPatient(patientId).where((t) => !t.messages.last.fromPatient).isEmpty ? null : '${store.threadsOfPatient(patientId).where((t) => !t.messages.last.fromPatient).length}',
          onTap: () => open(const MessagesScreen()),
        ),
        _Tile(key: const Key('tile-photo-rx'), icon: Icons.add_a_photo_outlined, title: 'روشتة ورقية؟ ابعت صورتها لصيدلية', onTap: () => open(const PhotoToPharmacyScreen())),
        _Tile(key: const Key('tile-book-lab'), icon: Icons.biotech_outlined, title: 'احجز تحليل أو أشعة (في الفرع أو البيت)', onTap: () => open(const BookFacilityScreen())),
        _Tile(key: const Key('tile-record'), icon: Icons.folder_shared_outlined, title: 'ملفي الطبي', onTap: () => open(const MedicalRecordScreen())),
        const SectionTitle('صحتي'),
        _Tile(key: const Key('tile-meds'), icon: Icons.alarm, title: 'أدويتي ومواعيدها', onTap: () => open(const RemindersScreen())),
        _Tile(key: const Key('tile-vitals'), icon: Icons.monitor_heart_outlined, title: 'قياسات الضغط والسكر والوزن', onTap: () => open(const VitalsScreen())),
        _Tile(key: const Key('tile-emergency'), icon: Icons.emergency_outlined, title: 'كارت الطوارئ والتأمين', onTap: () => open(const EmergencyCardScreen())),
        _Tile(key: const Key('tile-family'), icon: Icons.family_restroom, title: 'ملفات الأسرة', onTap: () => open(const FamilyScreen())),
        _Tile(key: const Key('tile-vaccines'), icon: Icons.vaccines_outlined, title: 'سجل التطعيمات', onTap: () => open(const VaccinationsScreen())),
        _Tile(key: const Key('tile-share'), icon: Icons.key_outlined, title: 'كود لفتح ملفك عند أي دكتور', onTap: () => open(const ShareCodeScreen())),
        _Tile(key: const Key('tile-privacy'), icon: Icons.lock_outline, title: 'الخصوصية: مين يشوف ملفي', onTap: () => open(const PrivacyScreen())),
        _Tile(key: const Key('tile-support'), icon: Icons.support_agent, title: 'المساعدة والشكاوى', onTap: () => open(const SupportScreen())),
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

class _Bell extends StatelessWidget {
  const _Bell();

  @override
  Widget build(BuildContext context) {
    final n = ClinicScope.of(context).unreadOf(activePatientId(context));
    return IconButton(
      key: const Key('bell'),
      tooltip: 'الإشعارات',
      icon: Badge(isLabelVisible: n > 0, label: Text('$n'), child: const Icon(Icons.notifications_outlined)),
      onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NotificationsScreen())),
    );
  }
}

class _AdCard extends StatelessWidget {
  const _AdCard({required this.ad});
  final Ad ad;

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final f = ad.facilityId == null ? null : store.facility(ad.facilityId!);
    return SizedBox(
      width: 260,
      child: Card(
        key: Key('ad-${ad.id}'),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: Text(ad.title),
              content: Text('${ad.body}\n\n${ad.ownerName}${f == null ? '' : ' · ${f.city}، ${f.address}'}\n\nإعلان مدفوع راجعته إدارة المنصة.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق')),
                if (f != null && f.type != FacilityType.pharmacy)
                  FilledButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => BookFacilityScreen(initialType: f.type == FacilityType.lab ? OrderType.lab : OrderType.radiology),
                      ));
                    },
                    child: const Text('احجز'),
                  ),
              ],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const StatusChip('إعلان', tone: Tone.warn),
                  const SizedBox(width: 6),
                  Expanded(child: Text(ad.ownerName, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall)),
                ]),
                const SizedBox(height: 6),
                Text(ad.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                Expanded(child: Text(ad.body, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
