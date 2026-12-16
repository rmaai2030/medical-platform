import 'package:flutter/material.dart';

import '../../clinic/models.dart';
import '../kit.dart';

class FindDoctorScreen extends StatefulWidget {
  const FindDoctorScreen({super.key});

  @override
  State<FindDoctorScreen> createState() => _FindDoctorScreenState();
}

class _FindDoctorScreenState extends State<FindDoctorScreen> {
  String? _specialty;

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final doctors = store.findDoctors(specialty: _specialty);
    return Scaffold(
      appBar: AppBar(title: const Text('حجز موعد')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('التخصص', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(label: const Text('الكل'), selected: _specialty == null, onSelected: (_) => setState(() => _specialty = null)),
              for (final s in store.specialties)
                ChoiceChip(label: Text(s), selected: _specialty == s, onSelected: (_) => setState(() => _specialty = s)),
            ],
          ),
          const SizedBox(height: 12),
          for (final d in doctors)
            Card(
              child: ListTile(
                key: Key('doctor-${d.id}'),
                leading: CircleAvatar(child: Text(d.name.replaceFirst('د. ', '').characters.first)),
                title: Text(d.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('${d.specialty}\n${d.city} · ${d.clinic} · الكشف ${d.fee} جنيه'),
                isThreeLine: true,
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DoctorBookingScreen(doctorId: d.id))),
              ),
            ),
          const SizedBox(height: 8),
          Text('الأطباء والعيادات هنا وهمية للتجربة.', style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class DoctorBookingScreen extends StatefulWidget {
  const DoctorBookingScreen({super.key, required this.doctorId});
  final String doctorId;

  @override
  State<DoctorBookingScreen> createState() => _DoctorBookingScreenState();
}

class _DoctorBookingScreenState extends State<DoctorBookingScreen> {
  late DateTime _day;
  DateTime? _slot;

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _day = DateTime(n.year, n.month, n.day);
  }

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final d = store.doctor(widget.doctorId);
    final start = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
    final dayOptions = List.generate(7, (i) => DateTime(start.year, start.month, start.day + i));
    final slots = store.freeSlots(d.id, _day);

    return Scaffold(
      appBar: AppBar(title: Text(d.name)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InfoRow('التخصص', d.specialty),
                  InfoRow('العيادة', d.clinic),
                  InfoRow('العنوان', '${d.address} (${d.governorate})'),
                  InfoRow('سعر الكشف', '${d.fee} جنيه، يُدفع في العيادة'),
                  InfoRow('المواعيد', 'من ${fmtTime(DateTime(2000, 1, 1, d.startHour))} إلى ${fmtTime(DateTime(2000, 1, 1, d.endHour))}، عدا الجمعة'),
                ],
              ),
            ),
          ),
          const SectionTitle('اختر اليوم'),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final day in dayOptions)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      label: Text(fmtDay(day)),
                      selected: day == _day,
                      onSelected: (_) => setState(() {
                        _day = day;
                        _slot = null;
                      }),
                    ),
                  ),
              ],
            ),
          ),
          const SectionTitle('المواعيد المتاحة'),
          if (slots.isEmpty)
            const EmptyNote('لا توجد مواعيد متاحة في هذا اليوم. جرّب يوماً آخر.')
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in slots)
                  ChoiceChip(
                    key: Key('slot-${s.hour}-${s.minute}'),
                    label: Text(fmtTime(s)),
                    selected: s == _slot,
                    onSelected: (_) => setState(() => _slot = s),
                  ),
              ],
            ),
          const SizedBox(height: 24),
          SizedBox(
            height: 56,
            child: FilledButton(
              key: const Key('confirm-booking'),
              onPressed: _slot == null
                  ? null
                  : () {
                      final patientId = currentAccount(context).patientId!;
                      runGuarded(context, () {
                        store.book(patientId, d.id, _slot!);
                        Navigator.of(context).popUntil((r) => r.isFirst);
                      }, success: 'تم حجز موعدك ${fmtDayTime(_slot!)} مع ${d.name}');
                    },
              child: Text(_slot == null ? 'اختر موعداً' : 'تأكيد الحجز ${fmtTime(_slot!)}'),
            ),
          ),
        ],
      ),
    );
  }
}

class MyAppointmentsScreen extends StatelessWidget {
  const MyAppointmentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final patientId = currentAccount(context).patientId!;
    final all = store.appointmentsOfPatient(patientId).reversed.toList();
    return Scaffold(
      appBar: AppBar(title: const Text('مواعيدي')),
      body: all.isEmpty
          ? const Padding(padding: EdgeInsets.all(16), child: EmptyNote('لا توجد مواعيد بعد.'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final a in all)
                  Card(
                    child: ListTile(
                      title: Text(store.doctor(a.doctorId).name),
                      subtitle: Text('${fmtDayTime(a.start)}\n${store.doctor(a.doctorId).clinic}'),
                      isThreeLine: true,
                      trailing: switch (a.status) {
                        ApptStatus.done => const StatusChip('تمت', tone: Tone.good),
                        ApptStatus.cancelled => const StatusChip('ملغي', tone: Tone.bad),
                        ApptStatus.booked => TextButton(
                            onPressed: () => runGuarded(context, () => store.cancelAppointment(a.id), success: 'تم إلغاء الموعد'),
                            child: const Text('إلغاء'),
                          ),
                      },
                    ),
                  ),
              ],
            ),
    );
  }
}
