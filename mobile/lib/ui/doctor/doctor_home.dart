import 'package:flutter/material.dart';

import '../../clinic/models.dart';
import '../kit.dart';
import '../patient/patient_records.dart';
import '../patient/more.dart';
import 'visit_screen.dart';

class DoctorHome extends StatelessWidget {
  const DoctorHome({super.key});

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final doctorId = currentAccount(context).doctorId!;
    final d = store.doctor(doctorId);
    final now = DateTime.now();
    final today = store.appointmentsOfDoctorOn(doctorId, now);
    final waiting = today.where((a) => a.status == ApptStatus.booked).length;
    final issued = store.prescriptionsByDoctor(doctorId);
    final orders = store.ordersByDoctor(doctorId);
    final dispensed = issued.where((r) => r.status == RxStatus.dispensed || r.status == RxStatus.partial).length;

    return Scaffold(
      appBar: AppBar(title: const Text('عيادتي'), actions: const [AccountMenu()]),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(d.name, style: Theme.of(context).textTheme.headlineSmall),
          Text('${d.specialty} · ${d.clinic}، ${d.city}'),
          const SizedBox(height: 12),
          Row(
            children: [
              _Stat(label: 'مواعيد اليوم', value: '${today.length}'),
              _Stat(label: 'في الانتظار', value: '$waiting'),
              _Stat(label: 'روشتات صُرفت', value: issued.isEmpty ? '–' : '$dispensed من ${issued.length}'),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                key: const Key('call-next'),
                icon: const Icon(Icons.campaign_outlined),
                label: const Text('نادي اللي بعده'),
                onPressed: () => runGuarded(context, () => store.callNext(doctorId), success: 'وصل إشعار للمريض إن دوره جه'),
              ),
              OutlinedButton.icon(
                key: const Key('open-by-code'),
                icon: const Icon(Icons.key_outlined),
                label: const Text('فتح ملف بكود المريض'),
                onPressed: () async {
                  final code = await askText(context, title: 'الكود اللي مع المريض (6 أرقام)');
                  if (code == null || !context.mounted) return;
                  try {
                    final p = store.openByShareCode(doctorId, code);
                    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => VisitScreen(patientId: p.id)));
                  } on StateError catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
                  }
                },
              ),
            ],
          ),
          ..._messages(context, doctorId),
          SectionTitle('مواعيد اليوم (${fmtDay(now)})'),
          if (today.isEmpty) const EmptyNote('لا توجد مواعيد اليوم.'),
          for (final a in today)
            Card(
              child: ListTile(
                key: Key('appt-${a.id}'),
                leading: CircleAvatar(child: Text(fmtTime(a.start).split(' ').first, style: const TextStyle(fontSize: 12))),
                title: Text(store.patient(a.patientId).fullName),
                subtitle: Text('${store.patient(a.patientId).age} سنة · ${fmtTime(a.start)}${a.type == VisitType.clinic ? '' : ' · ${a.type.label}'}'),
                trailing: a.status == ApptStatus.done ? const StatusChip('تم الكشف', tone: Tone.good) : const StatusChip('في الانتظار', tone: Tone.info),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => VisitScreen(patientId: a.patientId, appointmentId: a.status == ApptStatus.booked ? a.id : null),
                )),
              ),
            ),
          ..._refills(context, doctorId),
          _RatingCard(doctorId: doctorId),
          const SectionTitle('مواعيد قادمة'),
          ..._upcoming(context, doctorId),
          const SectionTitle('آخر الروشتات'),
          if (issued.isEmpty) const EmptyNote('لم تكتب روشتات بعد.'),
          for (final rx in issued.take(5))
            Card(
              child: ListTile(
                title: Text(store.patient(rx.patientId).fullName),
                subtitle: Text('${rx.items.map((i) => i.name).join('، ')}\n${fmtDayTime(rx.issuedAt)}'),
                isThreeLine: true,
                trailing: StatusChip(rx.status.label, tone: rxTone(rx.status)),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PrescriptionDetailScreen(rxId: rx.id))),
              ),
            ),
          const SectionTitle('التحاليل والأشعة المطلوبة'),
          if (orders.isEmpty) const EmptyNote('لا توجد طلبات.'),
          for (final o in orders.take(5)) OrderTile(order: o, showPatient: true),
        ],
      ),
    );
  }

  List<Widget> _messages(BuildContext context, String doctorId) {
    final store = ClinicScope.of(context);
    final list = store.threadsOfDoctor(doctorId);
    if (list.isEmpty) return const [];
    return [
      SectionTitle('رسائل المرضى (${store.unansweredFor(doctorId: doctorId)} بدون رد)'),
      for (final t in list.take(5))
        Card(
          child: ListTile(
            key: Key('doc-thread-${t.id}'),
            leading: Icon(t.messages.last.fromPatient ? Icons.mark_chat_unread_outlined : Icons.chat_outlined),
            title: Text(store.patient(t.patientId).fullName),
            subtitle: Text(t.messages.last.text, maxLines: 1, overflow: TextOverflow.ellipsis),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ChatScreen(threadId: t.id, asPatient: false))),
          ),
        ),
    ];
  }

  List<Widget> _refills(BuildContext context, String doctorId) {
    final store = ClinicScope.of(context);
    final list = store.refillsForDoctor(doctorId);
    if (list.isEmpty) return const [];
    return [
      SectionTitle('طلبات تجديد روشتات (${list.length})'),
      for (final r in list)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(store.patient(r.patientId).fullName, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(store.prescriptionById(r.rxId)!.items.map((i) => '${i.name} ${i.dose} ${i.frequency}').join('\n')),
                OverflowBar(
                  alignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => runGuarded(context, () => store.decideRefill(r.id, doctorId, false), success: 'اتبعت للمريض إنه يحجز متابعة'),
                      child: const Text('محتاج كشف'),
                    ),
                    FilledButton(
                      key: Key('approve-${r.id}'),
                      onPressed: () => runGuarded(context, () => store.decideRefill(r.id, doctorId, true), success: 'اتجددت الروشتة'),
                      child: const Text('جدّد'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
    ];
  }

  List<Widget> _upcoming(BuildContext context, String doctorId) {
    final store = ClinicScope.of(context);
    final now = DateTime.now();
    final endOfToday = DateTime(now.year, now.month, now.day + 1);
    final list = store.appointments
        .where((a) => a.doctorId == doctorId && a.status == ApptStatus.booked && !a.start.isBefore(endOfToday))
        .toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    if (list.isEmpty) return const [EmptyNote('لا توجد حجوزات قادمة.')];
    return [
      for (final a in list.take(5))
        Card(
          child: ListTile(
            title: Text(store.patient(a.patientId).fullName),
            subtitle: Text(fmtDayTime(a.start)),
            trailing: const Icon(Icons.chevron_left),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => VisitScreen(patientId: a.patientId, appointmentId: a.id))),
          ),
        ),
    ];
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          child: Column(
            children: [
              Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              Text(label, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

class _RatingCard extends StatelessWidget {
  const _RatingCard({required this.doctorId});
  final String doctorId;

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final r = store.ratingOf(doctorId);
    if (r.count == 0) return const SizedBox.shrink();
    final last = store.reviewsOf(doctorId).first;
    return Card(
      child: ListTile(
        leading: const Icon(Icons.star_rounded, color: Color(0xFFE0A100)),
        title: Text('تقييمك ${r.avg.toStringAsFixed(1)} من 5 (${r.count} تقييم)'),
        subtitle: Text('آخر رأي: ${last.text.isEmpty ? 'بدون تعليق' : last.text}'),
      ),
    );
  }
}
