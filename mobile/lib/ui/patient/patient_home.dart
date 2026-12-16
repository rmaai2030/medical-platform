import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../clinic/models.dart';
import '../../core/phone.dart';
import '../common.dart';
import '../kit.dart';
import '../theme.dart';
import 'booking.dart';
import 'health.dart';
import 'more.dart';
import 'patient_records.dart';
import 'service_booking.dart';

/// The patient's app: four tabs at the bottom, the home screen first.
class PatientShell extends StatefulWidget {
  const PatientShell({super.key});

  @override
  State<PatientShell> createState() => _PatientShellState();
}

class _PatientShellState extends State<PatientShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final pid = activePatientId(context);
    final upcoming = store.appointmentsOfPatient(pid).where((a) => a.status == ApptStatus.booked && a.start.isAfter(DateTime.now())).length;
    return Scaffold(
      body: switch (_tab) {
        1 => const MyAppointmentsScreen(),
        2 => const MedicalRecordScreen(),
        3 => const PatientMoreScreen(),
        _ => PatientHome(onTab: (i) => setState(() => _tab = i)),
      },
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppTheme.line))),
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: [
            const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'الرئيسية'),
            NavigationDestination(
              key: const Key('nav-appointments'),
              icon: Badge(isLabelVisible: upcoming > 0, label: Text('$upcoming'), child: const Icon(Icons.event_note_outlined)),
              selectedIcon: const Icon(Icons.event_note_rounded),
              label: 'مواعيدي',
            ),
            const NavigationDestination(key: Key('nav-record'), icon: Icon(Icons.folder_shared_outlined), selectedIcon: Icon(Icons.folder_shared_rounded), label: 'ملفي'),
            const NavigationDestination(key: Key('nav-more'), icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view_rounded), label: 'المزيد'),
          ],
        ),
      ),
    );
  }
}

class PatientHome extends StatelessWidget {
  const PatientHome({super.key, this.onTab});

  /// Switches the bottom tab (demo shell only).
  final ValueChanged<int>? onTab;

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
    void open(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          // ---------------------------------------------------------- header
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [AppTheme.brand, AppTheme.brandDark],
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
              ),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            ),
            padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 12, 20, 28),
            child: Theme(
              data: theme.copyWith(iconTheme: const IconThemeData(color: Colors.white)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: Colors.white24,
                        child: Text(firstName.characters.first, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(isFamily ? 'ملف $firstName' : 'أهلاً، $firstName',
                                style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800)),
                            Text(isFamily ? 'فرد من الأسرة' : 'صحتك كلها في مكان واحد', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                          ],
                        ),
                      ),
                      if (session.isDemo) const _Bell(),
                      const IconTheme(data: IconThemeData(color: Colors.white), child: AccountMenu()),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(16)),
                    child: Row(
                      children: [
                        const Icon(Icons.badge_outlined, color: Colors.white70, size: 20),
                        const SizedBox(width: 8),
                        const Text('رقمك الطبي', style: TextStyle(color: Colors.white70, fontSize: 13)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            profile.patientCode,
                            key: const Key('patient-code'),
                            textDirection: TextDirection.ltr,
                            textAlign: TextAlign.right,
                            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: 1.2),
                          ),
                        ),
                        IconButton(
                          tooltip: 'نسخ',
                          icon: const Icon(Icons.copy_rounded, color: Colors.white, size: 20),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: profile.patientCode));
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم نسخ الرقم الطبي')));
                          },
                        ),
                      ],
                    ),
                  ),
                  if (!session.isDemo) ...[
                    const SizedBox(height: 8),
                    Text('${profile.fullName} · ${formatLocalPhone(me.phone)}', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  ],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: session.isDemo
                ? _Services(open: open, onTab: onTab)
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _comingSoon()),
          ),
        ],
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
  const _Services({required this.open, this.onTab});
  final void Function(Widget) open;
  final ValueChanged<int>? onTab;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final store = ClinicScope.of(context);
    final patientId = activePatientId(context);
    final upcoming = store
        .appointmentsOfPatient(patientId)
        .where((a) => a.status == ApptStatus.booked && a.start.isAfter(DateTime.now().subtract(const Duration(hours: 1))))
        .toList();
    final openRx = store.prescriptionsOfPatient(patientId).where((r) => !r.closed).toList();
    final ready = store.ordersOfPatient(patientId).where((o) => o.status == OrderStatus.resultReady).toList();
    final unreadMsgs = store.threadsOfPatient(patientId).where((t) => !t.messages.last.fromPatient).length;
    final ads = store.adsFor(store.patient(patientId).governorate);
    final bp = store.vitalsOf(patientId, VitalKind.bloodPressure);
    final sugar = store.vitalsOf(patientId, VitalKind.sugar);
    String n(double v) => v.toStringAsFixed(0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The search floats over the bottom edge of the header.
        Transform.translate(
          offset: const Offset(0, -22),
          child: DecoratedBox(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), boxShadow: AppTheme.shadow),
            child: TextField(
              key: const Key('home-search'),
              textInputAction: TextInputAction.search,
              onSubmitted: (q) => open(FindDoctorScreen(initialQuery: q)),
              decoration: InputDecoration(
                prefixIcon: Icon(Icons.auto_awesome, color: theme.colorScheme.primary),
                hintText: 'اكتب اللي محتاجه: دكتور باطنة أقرب موعد',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
              ),
            ),
          ),
        ),

        // -------------------------------------------------- quick actions
        GridView(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, mainAxisSpacing: 10, crossAxisSpacing: 10, mainAxisExtent: 108),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            _Action(key: const Key('tile-book'), icon: Icons.medical_services_outlined, label: 'احجز دكتور', color: const Color(0xFF0B6E77), onTap: () => open(const FindDoctorScreen())),
            _Action(key: const Key('tile-book-lab'), icon: Icons.science_outlined, label: 'تحاليل', color: const Color(0xFF6A4BB5), onTap: () => open(const BookFacilityScreen())),
            _Action(
              key: const Key('tile-book-scan'),
              icon: Icons.monitor_heart_outlined,
              label: 'أشعة',
              color: const Color(0xFF2F6FB3),
              onTap: () => open(const BookFacilityScreen(initialType: OrderType.radiology)),
            ),
            _Action(
              key: const Key('tile-rx'),
              icon: Icons.receipt_long_outlined,
              label: 'روشتاتي',
              color: const Color(0xFFB4532A),
              badge: openRx.isEmpty ? null : '${openRx.length}',
              onTap: () => open(const MyPrescriptionsScreen()),
            ),
            _Action(
              key: const Key('tile-results'),
              icon: Icons.task_alt,
              label: 'نتائجي',
              color: const Color(0xFF1B7A46),
              badge: ready.isEmpty ? null : '${ready.length}',
              onTap: () => open(const MyOrdersScreen()),
            ),
            _Action(
              key: const Key('tile-messages'),
              icon: Icons.chat_bubble_outline,
              label: 'رسائلي',
              color: const Color(0xFF8A5A00),
              badge: unreadMsgs == 0 ? null : '$unreadMsgs',
              onTap: () => open(const MessagesScreen()),
            ),
            _Action(key: const Key('tile-meds'), icon: Icons.alarm, label: 'أدويتي', color: const Color(0xFFAD2E5E), onTap: () => open(const RemindersScreen())),
            _Action(key: const Key('tile-photo-rx'), icon: Icons.add_a_photo_outlined, label: 'صورة روشتة', color: const Color(0xFF3E6B1F), onTap: () => open(const PhotoToPharmacyScreen())),
          ],
        ),

        // ------------------------------------------------ next appointment
        if (upcoming.isNotEmpty) ...[
          const SectionTitle('موعدك الجاي'),
          _NextAppointment(appointmentId: upcoming.first.id, onTap: () => onTab != null ? onTab!(1) : open(const MyAppointmentsScreen())),
        ],
        if (ready.isNotEmpty) ...[
          const SizedBox(height: 10),
          _Highlight(
            icon: Icons.task_alt,
            color: const Color(0xFF1B7A46),
            title: 'نتيجتك جاهزة',
            subtitle: ready.first.tests.join('، '),
            onTap: () => open(OrderDetailScreen(orderId: ready.first.id)),
          ),
        ],

        // ---------------------------------------------------------- health
        const SectionTitle('صحتي'),
        SizedBox(
          height: 112,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _HealthCard(
                key: const Key('tile-vitals'),
                icon: Icons.favorite_outline,
                color: const Color(0xFFC0392B),
                title: 'الضغط',
                value: bp.isEmpty ? 'سجّل قياس' : '${n(bp.last.value)}/${n(bp.last.value2 ?? 0)}',
                onTap: () => open(const VitalsScreen()),
              ),
              _HealthCard(
                icon: Icons.water_drop_outlined,
                color: const Color(0xFF6A4BB5),
                title: 'السكر',
                value: sugar.isEmpty ? 'سجّل قياس' : n(sugar.last.value),
                onTap: () => open(const VitalsScreen()),
              ),
              _HealthCard(key: const Key('tile-emergency'), icon: Icons.emergency_outlined, color: const Color(0xFF9B2C20), title: 'كارت الطوارئ', value: 'جاهز', onTap: () => open(const EmergencyCardScreen())),
              _HealthCard(key: const Key('tile-family'), icon: Icons.family_restroom, color: const Color(0xFF0B6E77), title: 'الأسرة', value: 'الملفات', onTap: () => open(const FamilyScreen())),
            ],
          ),
        ),

        // ------------------------------------------------------------- ads
        if (ads.isNotEmpty) ...[
          const SectionTitle('عروض'),
          SizedBox(
            height: 136,
            child: ListView(scrollDirection: Axis.horizontal, children: [for (final a in ads) _AdCard(ad: a)]),
          ),
        ],
      ],
    );
  }
}

/// A square shortcut with a colored icon.
class _Action extends StatelessWidget {
  const _Action({super.key, required this.icon, required this.label, required this.color, required this.onTap, this.badge});
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: AppTheme.line)),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Badge(
                isLabelVisible: badge != null,
                label: Text(badge ?? ''),
                child: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
                  child: Icon(icon, color: color, size: 25),
                ),
              ),
              const SizedBox(height: 8),
              Text(label, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}

class _NextAppointment extends StatelessWidget {
  const _NextAppointment({required this.appointmentId, required this.onTap});
  final String appointmentId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final a = store.appointments.firstWhere((x) => x.id == appointmentId);
    final d = store.doctor(a.doctorId);
    const months = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: AppTheme.shadow),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 62,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(color: const Color(0xFFD5EEF0), borderRadius: BorderRadius.circular(14)),
                      child: Column(children: [
                        Text('${a.start.day}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppTheme.brand, height: 1.1)),
                        Text(months[a.start.month - 1], style: const TextStyle(fontSize: 12, color: AppTheme.brand, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(d.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                          Text('${d.specialty} · ${a.type.label}', style: Theme.of(context).textTheme.bodySmall),
                          const SizedBox(height: 4),
                          Row(children: [
                            const Icon(Icons.schedule, size: 16, color: AppTheme.brand),
                            const SizedBox(width: 4),
                            Text(fmtTime(a.start), style: const TextStyle(fontWeight: FontWeight.w700)),
                            const SizedBox(width: 12),
                            const Icon(Icons.place_outlined, size: 16, color: AppTheme.brand),
                            const SizedBox(width: 4),
                            Expanded(child: Text(a.type == VisitType.home ? a.address : d.clinic, maxLines: 1, overflow: TextOverflow.ellipsis)),
                          ]),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              QueueBanner(appointmentId: a.id),
            ],
          ),
        ),
      ),
    );
  }
}

class _Highlight extends StatelessWidget {
  const _Highlight({required this.icon, required this.color, required this.title, required this.subtitle, required this.onTap});
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            CircleAvatar(backgroundColor: color, foregroundColor: Colors.white, child: Icon(icon)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(fontWeight: FontWeight.w800, color: color)),
                Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
            Icon(Icons.chevron_left, color: color),
          ]),
        ),
      ),
    );
  }
}

class _HealthCard extends StatelessWidget {
  const _HealthCard({super.key, required this.icon, required this.color, required this.title, required this.value, required this.onTap});
  final IconData icon;
  final Color color;
  final String title;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            width: 128,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: AppTheme.line)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, color: color),
                Text(title, style: Theme.of(context).textTheme.bodySmall),
                Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Everything else, grouped.
class PatientMoreScreen extends StatelessWidget {
  const PatientMoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    void open(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    Widget group(String title, List<Widget> items) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle(title),
            Container(
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppTheme.line)),
              child: Column(children: [
                for (var i = 0; i < items.length; i++) ...[
                  items[i],
                  if (i < items.length - 1) const Divider(height: 1, indent: 60),
                ],
              ]),
            ),
          ],
        );
    return Scaffold(
      appBar: AppBar(title: const Text('المزيد'), automaticallyImplyLeading: false, actions: const [AccountMenu()]),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          group('الحجز والطلبات', [
            _Row(icon: Icons.medical_services_outlined, title: 'احجز دكتور أو تحليل أو أشعة', onTap: () => open(const FindDoctorScreen())),
            _Row(icon: Icons.receipt_long_outlined, title: 'روشتاتي', onTap: () => open(const MyPrescriptionsScreen())),
            _Row(icon: Icons.science_outlined, title: 'التحاليل والأشعة', onTap: () => open(const MyOrdersScreen())),
            _Row(icon: Icons.add_a_photo_outlined, title: 'ابعت صورة روشتة لصيدلية', onTap: () => open(const PhotoToPharmacyScreen())),
            _Row(icon: Icons.chat_bubble_outline, title: 'رسائلي', onTap: () => open(const MessagesScreen())),
          ]),
          group('صحتي', [
            _Row(icon: Icons.alarm, title: 'أدويتي ومواعيدها', onTap: () => open(const RemindersScreen())),
            _Row(icon: Icons.monitor_heart_outlined, title: 'قياسات الضغط والسكر والوزن', onTap: () => open(const VitalsScreen())),
            _Row(key: const Key('tile-vaccines'), icon: Icons.vaccines_outlined, title: 'سجل التطعيمات', onTap: () => open(const VaccinationsScreen())),
            _Row(icon: Icons.emergency_outlined, title: 'كارت الطوارئ والتأمين', onTap: () => open(const EmergencyCardScreen())),
          ]),
          group('حسابي وخصوصيتي', [
            _Row(icon: Icons.family_restroom, title: 'ملفات الأسرة', onTap: () => open(const FamilyScreen())),
            _Row(key: const Key('tile-share'), icon: Icons.key_outlined, title: 'كود لفتح ملفك عند أي دكتور', onTap: () => open(const ShareCodeScreen())),
            _Row(key: const Key('tile-privacy'), icon: Icons.lock_outline, title: 'الخصوصية: مين يشوف ملفي', onTap: () => open(const PrivacyScreen())),
            _Row(icon: Icons.notifications_outlined, title: 'الإشعارات', onTap: () => open(const NotificationsScreen())),
          ]),
          group('المساعدة', [
            _Row(key: const Key('tile-support'), icon: Icons.support_agent, title: 'المساعدة والشكاوى', onTap: () => open(const SupportScreen())),
          ]),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({super.key, required this.icon, required this.title, required this.onTap});
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(color: const Color(0xFFD5EEF0), borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: AppTheme.brand, size: 20),
      ),
      title: Text(title, style: const TextStyle(fontSize: 15)),
      trailing: const Icon(Icons.chevron_left, color: Color(0xFF8A9A9E)),
      onTap: onTap,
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
      icon: Badge(isLabelVisible: n > 0, label: Text('$n'), child: const Icon(Icons.notifications_outlined, color: Colors.white)),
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
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 10),
      child: SizedBox(
        width: 260,
        child: Material(
          key: Key('ad-${ad.id}'),
          color: const Color(0xFFFFF8E8),
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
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
                          builder: (_) => BookFacilityScreen(
                            initialType: f.type == FacilityType.lab ? OrderType.lab : OrderType.radiology,
                            initialFacilityId: f.id,
                          ),
                        ));
                      },
                      child: const Text('احجز'),
                    ),
                ],
              ),
            ),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFF1DFB0))),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const StatusChip('إعلان', tone: Tone.warn),
                    const SizedBox(width: 6),
                    Expanded(child: Text(ad.ownerName, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall)),
                  ]),
                  const SizedBox(height: 6),
                  Text(ad.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  Expanded(child: Text(ad.body, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
