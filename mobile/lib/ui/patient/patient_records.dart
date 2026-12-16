import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../clinic/catalog.dart';
import '../../clinic/models.dart';
import '../kit.dart';
import '../rx_view.dart';

class MyPrescriptionsScreen extends StatelessWidget {
  const MyPrescriptionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final list = store.prescriptionsOfPatient(currentAccount(context).patientId!);
    return Scaffold(
      appBar: AppBar(title: const Text('روشتاتي')),
      body: list.isEmpty
          ? const Padding(padding: EdgeInsets.all(16), child: EmptyNote('لا توجد روشتات بعد.'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final rx in list)
                  Card(
                    child: ListTile(
                      key: Key('rx-${rx.id}'),
                      title: Text(rx.items.map((i) => i.name).join('، '), maxLines: 2, overflow: TextOverflow.ellipsis),
                      subtitle: Text('${store.doctor(rx.doctorId).name} · ${fmtDate(rx.issuedAt)}'),
                      trailing: StatusChip(rx.status.label, tone: rxTone(rx.status)),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PrescriptionDetailScreen(rxId: rx.id))),
                    ),
                  ),
              ],
            ),
    );
  }
}

/// The prescription with a QR the pharmacy can check. The QR carries only the
/// code and a token that changes every minute, so a screenshot stops working.
class PrescriptionDetailScreen extends StatefulWidget {
  const PrescriptionDetailScreen({super.key, required this.rxId});
  final String rxId;

  @override
  State<PrescriptionDetailScreen> createState() => _PrescriptionDetailScreenState();
}

class _PrescriptionDetailScreenState extends State<PrescriptionDetailScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _token(String code) {
    final minute = DateTime.now().millisecondsSinceEpoch ~/ 60000;
    final bytes = utf8.encode('$code:$minute');
    var h = 0;
    for (final b in bytes) {
      h = (h * 31 + b) & 0x7fffffff;
    }
    return h.toRadixString(36).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final rx = store.prescriptionById(widget.rxId)!;
    final d = store.doctor(rx.doctorId);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('الروشتة')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  if (!rx.closed) ...[
                    Container(
                      color: Colors.white,
                      padding: const EdgeInsets.all(8),
                      child: QrImageView(data: 'MEDRX|${rx.code}|${_token(rx.code)}', size: 200),
                    ),
                    const SizedBox(height: 4),
                    Text('الرمز يتجدد كل دقيقة', style: theme.textTheme.bodySmall),
                  ],
                  const SizedBox(height: 8),
                  SelectableText(rx.code, key: const Key('rx-code'), textDirection: TextDirection.ltr, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 1.5)),
                  const SizedBox(height: 8),
                  StatusChip(rx.status.label, tone: rxTone(rx.status)),
                  const SizedBox(height: 12),
                  InfoRow('الطبيب', '${d.name} (${d.specialty})'),
                  InfoRow('التاريخ', fmtDate(rx.issuedAt)),
                  InfoRow('صالحة حتى', fmtDate(rx.expiresAt)),
                ],
              ),
            ),
          ),
          if (!rx.closed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'اعرض الرمز أو الرقم في أي صيدلية مشتركة. الصيدلية تقدر تصرف كل الروشتة أو جزء منها.',
                style: theme.textTheme.bodyMedium,
              ),
            ),
          const SectionTitle('الأدوية'),
          RxItemsView(rx: rx),
          if (rx.events.isNotEmpty) ...[
            const SectionTitle('سجل الصرف'),
            for (final e in rx.events)
              ListTile(dense: true, leading: const Icon(Icons.local_pharmacy_outlined), title: Text(e.summary), subtitle: Text('${store.facility(e.pharmacyId).name} · ${fmtDayTime(e.at)}')),
          ],
        ],
      ),
    );
  }
}

class MyOrdersScreen extends StatelessWidget {
  const MyOrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final list = store.ordersOfPatient(currentAccount(context).patientId!);
    return Scaffold(
      appBar: AppBar(title: const Text('التحاليل والأشعة')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const BookServiceScreen())),
        icon: const Icon(Icons.add),
        label: const Text('احجز تحليل أو أشعة'),
      ),
      body: list.isEmpty
          ? const Padding(padding: EdgeInsets.all(16), child: EmptyNote('لا توجد طلبات بعد.'))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [for (final o in list) OrderTile(order: o)],
            ),
    );
  }
}

class OrderTile extends StatelessWidget {
  const OrderTile({super.key, required this.order, this.showPatient = false});
  final ServiceOrder order;
  final bool showPatient;

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    return Card(
      child: ListTile(
        key: Key('order-${order.id}'),
        leading: Icon(order.type == OrderType.lab ? Icons.science_outlined : Icons.monitor_heart_outlined),
        title: Text(order.tests.join('، ')),
        subtitle: Text(showPatient ? '${store.patient(order.patientId).fullName} · ${fmtDay(order.createdAt)}' : '${store.facility(order.facilityId).name} · ${fmtDay(order.createdAt)}'),
        trailing: StatusChip(order.status.label, tone: orderTone(order.status)),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderDetailScreen(orderId: order.id))),
      ),
    );
  }
}

/// Read-only view of an order and its result (patient and doctor).
class OrderDetailScreen extends StatelessWidget {
  const OrderDetailScreen({super.key, required this.orderId});
  final String orderId;

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final o = store.orders.firstWhere((x) => x.id == orderId);
    return Scaffold(
      appBar: AppBar(title: Text(o.type == OrderType.lab ? 'طلب تحليل' : 'طلب أشعة')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InfoRow('رقم الطلب', o.code),
                  InfoRow('المطلوب', o.tests.join('، ')),
                  InfoRow('المكان', store.facility(o.facilityId).name),
                  InfoRow('طلبه', o.doctorId == null ? 'المريض مباشرة' : store.doctor(o.doctorId!).name),
                  if (o.scheduledAt != null) InfoRow('الموعد', fmtDayTime(o.scheduledAt!)),
                  const SizedBox(height: 8),
                  StatusChip(o.status.label, tone: orderTone(o.status)),
                ],
              ),
            ),
          ),
          const SectionTitle('النتيجة'),
          if (o.resultText == null)
            const EmptyNote('النتيجة لم تصدر بعد. هيوصلك إشعار أول ما تجهز.')
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(o.resultText!, key: const Key('result-text'), style: const TextStyle(height: 1.7)),
                    const SizedBox(height: 8),
                    Text('صدرت ${fmtDayTime(o.resultAt!)}', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The patient books a lab test or a scan without a doctor's order.
class BookServiceScreen extends StatefulWidget {
  const BookServiceScreen({super.key});

  @override
  State<BookServiceScreen> createState() => _BookServiceScreenState();
}

class _BookServiceScreenState extends State<BookServiceScreen> {
  OrderType _type = OrderType.lab;
  final _tests = <String>{};

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final facilities = store.facilitiesOf(_type == OrderType.lab ? FacilityType.lab : FacilityType.radiology);
    final options = _type == OrderType.lab ? labTests : radiologyTests;
    return Scaffold(
      appBar: AppBar(title: const Text('احجز تحليل أو أشعة')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<OrderType>(
            segments: const [
              ButtonSegment(value: OrderType.lab, label: Text('تحاليل'), icon: Icon(Icons.science_outlined)),
              ButtonSegment(value: OrderType.radiology, label: Text('أشعة'), icon: Icon(Icons.monitor_heart_outlined)),
            ],
            selected: {_type},
            onSelectionChanged: (s) => setState(() {
              _type = s.first;
              _tests.clear();
            }),
          ),
          const SectionTitle('اختر'),
          for (final t in options)
            CheckboxListTile(
              value: _tests.contains(t),
              title: Text(t),
              onChanged: (v) => setState(() => v == true ? _tests.add(t) : _tests.remove(t)),
            ),
          const SectionTitle('المكان'),
          for (final f in facilities)
            Card(
              child: ListTile(
                title: Text(f.name),
                subtitle: Text('${f.city} · ${f.address}'),
                trailing: FilledButton(
                  onPressed: _tests.isEmpty
                      ? null
                      : () => runGuarded(context, () {
                            store.orderByPatient(_type, currentAccount(context).patientId!, f.id, _tests.toList());
                            Navigator.of(context).pop();
                          }, success: 'تم إرسال الطلب إلى ${f.name}'),
                  child: const Text('احجز'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class MedicalRecordScreen extends StatelessWidget {
  const MedicalRecordScreen({super.key, this.patientId});

  /// When null: the logged-in patient's own record.
  final String? patientId;

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final id = patientId ?? currentAccount(context).patientId!;
    final p = store.patient(id);
    return Scaffold(
      appBar: AppBar(title: Text(patientId == null ? 'ملفي الطبي' : p.fullName)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PatientSummaryCard(patient: p),
          const SectionTitle('السجل الطبي بالترتيب الزمني'),
          TimelineList(patientId: id),
        ],
      ),
    );
  }
}

class PatientSummaryCard extends StatelessWidget {
  const PatientSummaryCard({super.key, required this.patient});
  final PatientRec patient;

  @override
  Widget build(BuildContext context) {
    String list(List<String> l) => l.isEmpty ? 'لا يوجد' : l.join('، ');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InfoRow('الاسم', patient.fullName),
            InfoRow('الرقم الطبي', patient.code),
            InfoRow('السن', '${patient.age} سنة · ${patient.gender == 'male' ? 'ذكر' : 'أنثى'}'),
            InfoRow('الحساسية', list(patient.allergies)),
            InfoRow('أمراض مزمنة', list(patient.chronic)),
            InfoRow('عمليات سابقة', list(patient.surgeries)),
            InfoRow('أدوية حالية', list(patient.currentMeds)),
          ],
        ),
      ),
    );
  }
}

class TimelineList extends StatelessWidget {
  const TimelineList({super.key, required this.patientId});
  final String patientId;

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final entries = store.timeline(patientId);
    if (entries.isEmpty) return const EmptyNote('لا يوجد سجل بعد.');
    IconData icon(TimelineKind k) => switch (k) {
          TimelineKind.visit => Icons.medical_services_outlined,
          TimelineKind.prescription => Icons.receipt_long_outlined,
          TimelineKind.lab => Icons.science_outlined,
          TimelineKind.radiology => Icons.monitor_heart_outlined,
        };
    return Column(
      children: [
        for (final e in entries)
          Card(
            child: ListTile(
              leading: Icon(icon(e.kind), color: Theme.of(context).colorScheme.primary),
              title: Text(e.title),
              subtitle: Text('${e.subtitle}\n${fmtDate(e.at)}'),
              isThreeLine: true,
              onTap: switch (e.kind) {
                TimelineKind.prescription => () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PrescriptionDetailScreen(rxId: e.refId!))),
                TimelineKind.lab || TimelineKind.radiology => () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderDetailScreen(orderId: e.refId!))),
                TimelineKind.visit => null,
              },
            ),
          ),
      ],
    );
  }
}
