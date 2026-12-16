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
  DateTime? _day;
  DateTime? _slot;

  List<DateTime> _days() {
    final n = DateTime.now();
    return List.generate(14, (i) => DateTime(n.year, n.month, n.day + i));
  }

  DateTime _dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

  void _confirm(DateTime at) {
    final store = ClinicScope.of(context);
    final d = store.doctor(widget.doctorId);
    final patientId = currentAccount(context).patientId!;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      store.book(patientId, d.id, at);
      navigator.popUntil((r) => r.isFirst);
      messenger.showSnackBar(SnackBar(content: Text('تم حجز موعدك ${fmtDayTime(at)} مع ${d.name}')));
    } on StateError catch (e) {
      final next = store.nextFree(d.id, at);
      setState(() => _slot = null);
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('الموعد اتحجز'),
          content: Text(next == null ? '${e.message}\nلا توجد مواعيد متاحة قريباً.' : '${e.message}\nأقرب موعد متاح: ${fmtDayTime(next)}'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('اختار موعد تاني')),
            if (next != null)
              FilledButton(
                key: const Key('book-suggested'),
                onPressed: () {
                  Navigator.pop(ctx);
                  _confirm(next);
                },
                child: const Text('احجزه'),
              ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final d = store.doctor(widget.doctorId);
    final days = _days();
    final day = _day ?? days.firstWhere((x) => store.freeSlots(d.id, x).isNotEmpty, orElse: () => days.first);
    final view = store.slotsView(d.id, day);
    final working = d.workDays.contains(day.weekday);
    final freeCount = view.where((v) => v.free).length;
    final next = (!working || freeCount == 0) ? store.nextFree(d.id, DateTime(day.year, day.month, day.day + 1)) : null;
    final theme = Theme.of(context);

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
                ],
              ),
            ),
          ),
          const SectionTitle('اختر اليوم'),
          SizedBox(
            height: 64,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final x in days)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      label: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(fmtDay(x)),
                          Text(
                            !d.workDays.contains(x.weekday)
                                ? 'مغلق'
                                : store.freeSlots(d.id, x).isEmpty
                                    ? 'كامل العدد'
                                    : '${store.freeSlots(d.id, x).length} متاح',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ],
                      ),
                      selected: x == day,
                      onSelected: (_) => setState(() {
                        _day = x;
                        _slot = null;
                      }),
                    ),
                  ),
              ],
            ),
          ),
          SectionTitle('المواعيد – ${fmtDay(day)}'),
          if (!working)
            const EmptyNote('العيادة مغلقة في هذا اليوم.')
          else if (view.isEmpty)
            const EmptyNote('انتهت مواعيد هذا اليوم.')
          else if (freeCount == 0)
            const EmptyNote('كل مواعيد هذا اليوم محجوزة.'),
          if (next != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: FilledButton.tonal(
                key: const Key('nearest-slot'),
                onPressed: () => setState(() {
                  _day = _dayOf(next);
                  _slot = next;
                }),
                child: Text('أقرب موعد متاح: ${fmtDayTime(next)}'),
              ),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final v in view)
                ChoiceChip(
                  key: Key('slot-${v.at.hour}-${v.at.minute}'),
                  label: Text(
                    v.free ? fmtTime(v.at) : '${fmtTime(v.at)} · محجوز',
                    style: v.free ? null : TextStyle(decoration: TextDecoration.lineThrough, color: theme.disabledColor),
                  ),
                  selected: v.at == _slot,
                  onSelected: v.free ? (_) => setState(() => _slot = v.at) : null,
                ),
            ],
          ),
          if (view.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('المواعيد المشطوبة محجوزة لمرضى آخرين.', style: theme.textTheme.bodySmall)),
          const SizedBox(height: 24),
          SizedBox(
            height: 56,
            child: FilledButton(
              key: const Key('confirm-booking'),
              onPressed: _slot == null ? null : () => _confirm(_slot!),
              child: Text(_slot == null ? 'اختر موعداً' : 'تأكيد الحجز ${fmtDayTime(_slot!)}'),
            ),
          ),
          if (_slot != null)
            TextButton(
              key: const Key('simulate-taken'),
              onPressed: () {
                final other = store.patients.values.firstWhere((p) => p.id != currentAccount(context).patientId);
                store.book(other.id, d.id, _slot!);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('محاكاة: مريض تاني حجز الموعد ده. اضغط تأكيد الحجز وشوف اللي هيحصل')));
              },
              child: const Text('للتجربة: خلّي مريض تاني يحجز الموعد ده قبلك'),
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
