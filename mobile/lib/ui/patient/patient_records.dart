import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../clinic/models.dart';
import '../kit.dart';
import '../rx_view.dart';
import 'health.dart';
import 'service_booking.dart';

class MyPrescriptionsScreen extends StatelessWidget {
  const MyPrescriptionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final list = store.prescriptionsOfPatient(activePatientId(context));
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
          _PharmacySection(rxId: rx.id),
          _RefillSection(rxId: rx.id),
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

/// Send the prescription to a pharmacy to prepare it or deliver it.
class _PharmacySection extends StatelessWidget {
  const _PharmacySection({required this.rxId});
  final String rxId;

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final rx = store.prescriptionById(rxId)!;
    final po = store.pharmacyOrderOfRx(rxId);
    if (po != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('طلب الصيدلية'),
          Card(
            child: ListTile(
              key: const Key('pharmacy-order'),
              leading: Icon(po.delivery ? Icons.delivery_dining_outlined : Icons.storefront_outlined),
              title: Text(store.facility(po.pharmacyId).name),
              subtitle: Text(po.delivery ? 'توصيل إلى: ${po.address}' : 'استلام من الصيدلية'),
              trailing: StatusChip(po.status.label, tone: po.status == PharmacyOrderStatus.unavailable ? Tone.bad : Tone.info),
            ),
          ),
        ],
      );
    }
    if (rx.closed) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: OutlinedButton.icon(
        key: const Key('send-to-pharmacy'),
        icon: const Icon(Icons.local_pharmacy_outlined),
        label: const Text('ابعتها لصيدلية تجهزها أو توصلها'),
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => _SendToPharmacySheet(rxId: rxId, patientContext: context),
        ),
      ),
    );
  }
}

class _SendToPharmacySheet extends StatefulWidget {
  const _SendToPharmacySheet({required this.rxId, required this.patientContext});
  final String rxId;
  final BuildContext patientContext;

  @override
  State<_SendToPharmacySheet> createState() => _SendToPharmacySheetState();
}

class _SendToPharmacySheetState extends State<_SendToPharmacySheet> {
  bool _delivery = false;
  final _address = TextEditingController();

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final options = store.pharmaciesFor(widget.rxId);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: ListView(
        shrinkWrap: true,
        children: [
          Text('اختر صيدلية', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('هستلم بنفسي')),
              ButtonSegment(value: true, label: Text('توصيل للبيت')),
            ],
            selected: {_delivery},
            onSelectionChanged: (s) => setState(() => _delivery = s.first),
          ),
          if (_delivery) ...[
            const SizedBox(height: 8),
            TextField(key: const Key('delivery-address'), controller: _address, decoration: const InputDecoration(labelText: 'عنوان التوصيل')),
          ],
          const SizedBox(height: 8),
          for (final o in options)
            Card(
              child: ListTile(
                key: Key('pick-${o.f.id}'),
                title: Text(o.f.name),
                subtitle: Text('${o.f.city} · ${o.f.address}\nمتوفر ${o.available} من ${o.total} حسب آخر تحديث للصيدلية'),
                isThreeLine: true,
                trailing: StatusChip(o.available == o.total ? 'متوفر كله' : 'متوفر جزء', tone: o.available == o.total ? Tone.good : Tone.warn),
                onTap: () {
                  final navigator = Navigator.of(context);
                  try {
                    store.sendToPharmacy(widget.rxId, o.f.id, delivery: _delivery, address: _address.text);
                    navigator.pop();
                    ScaffoldMessenger.of(widget.patientContext).showSnackBar(SnackBar(content: Text('وصلت الروشتة لـ ${o.f.name}. الدفع عند الاستلام')));
                  } on StateError catch (e) {
                    ScaffoldMessenger.of(widget.patientContext).showSnackBar(SnackBar(content: Text(e.message)));
                  }
                },
              ),
            ),
          Text('الدفع للصيدلية عند الاستلام. التطبيق لا يأخذ فلوس.', style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// Chronic patients ask the same doctor to renew.
class _RefillSection extends StatelessWidget {
  const _RefillSection({required this.rxId});
  final String rxId;

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final rx = store.prescriptionById(rxId)!;
    if (rx.status == RxStatus.cancelled) return const SizedBox.shrink();
    final mine = store.refills.where((r) => r.rxId == rxId).toList();
    final last = mine.isEmpty ? null : mine.last;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: switch (last?.status) {
        RefillStatus.pending => const Card(child: ListTile(leading: Icon(Icons.hourglass_top), title: Text('طلبت تجديد الروشتة'), subtitle: Text('في انتظار رد الطبيب'))),
        RefillStatus.approved => Card(
            child: ListTile(
              leading: const Icon(Icons.check_circle, color: Color(0xFF1B6B3A)),
              title: const Text('وافق الطبيب على التجديد'),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PrescriptionDetailScreen(rxId: last!.newRxId!))),
            ),
          ),
        _ => TextButton.icon(
            key: const Key('request-refill'),
            icon: const Icon(Icons.autorenew),
            label: Text(last?.status == RefillStatus.declined ? 'الطبيب رفض التجديد. اطلب تاني' : 'علاج مستمر؟ اطلب تجديد الروشتة من الطبيب'),
            onPressed: () => runGuarded(context, () => store.requestRefill(rxId, rx.patientId), success: 'وصل الطلب للطبيب'),
          ),
      },
    );
  }
}

class MyOrdersScreen extends StatelessWidget {
  const MyOrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final list = store.ordersOfPatient(activePatientId(context));
    return Scaffold(
      appBar: AppBar(title: const Text('التحاليل والأشعة')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const BookFacilityScreen())),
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
        subtitle: Text([
          showPatient ? store.patient(order.patientId).fullName : store.facility(order.facilityId).name,
          if (order.scheduledAt != null) 'موعد ${fmtDayTime(order.scheduledAt!)}' else fmtDay(order.createdAt),
          if (order.homeCollection) 'سحب من المنزل',
        ].join(' · ')),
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
                  if (o.homeCollection) InfoRow('سحب العينة', 'في البيت: ${o.address}'),
                  const SizedBox(height: 8),
                  StatusChip(o.status.label, tone: orderTone(o.status)),
                ],
              ),
            ),
          ),
          if (o.scheduledAt == null && (o.status == OrderStatus.fresh || o.status == OrderStatus.accepted))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: FilledButton.icon(
                key: const Key('book-order-time'),
                icon: const Icon(Icons.event_available),
                label: const Text('احجز موعد'),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookFacilityScreen(orderId: o.id))),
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

class MedicalRecordScreen extends StatelessWidget {
  const MedicalRecordScreen({super.key, this.patientId});

  /// When null: the logged-in patient's own record.
  final String? patientId;

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final id = patientId ?? activePatientId(context);
    final p = store.patient(id);
    return Scaffold(
      appBar: AppBar(title: Text(patientId == null ? 'ملفي الطبي' : p.fullName)),
      floatingActionButton: patientId != null
          ? null
          : FloatingActionButton.extended(
              key: const Key('add-external'),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AddExternalRecordScreen())),
              icon: const Icon(Icons.upload_file),
              label: const Text('أضف تقرير قديم'),
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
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
            if (patient.bloodType.isNotEmpty) InfoRow('فصيلة الدم', patient.bloodType),
            if (patient.insuranceCompany.isNotEmpty) InfoRow('التأمين', '${patient.insuranceCompany} · ${patient.insuranceNumber}'),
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
          TimelineKind.external => Icons.history_edu_outlined,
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
                TimelineKind.external => () => showDialog<void>(
                      context: context,
                      builder: (ctx) {
                        final x = store.externalRecords.firstWhere((r) => r.id == e.refId);
                        return AlertDialog(
                          title: Text(x.title),
                          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
                            if (x.image != null) Image.memory(Uint8List.fromList(x.image!), height: 240, fit: BoxFit.contain),
                            Text('${x.kind} · ${fmtDate(x.date)}\n\n${x.note.isEmpty ? 'بدون ملاحظات' : x.note}\n\nأضافه المريض بنفسه، وليس صادراً من جهة على المنصة.'),
                          ])),
                          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق'))],
                        );
                      },
                    ),
              },
            ),
          ),
      ],
    );
  }
}
