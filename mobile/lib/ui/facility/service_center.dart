import 'package:flutter/material.dart';

import '../../clinic/models.dart';
import '../kit.dart';

/// Home of a lab or a radiology center: incoming orders, by status.
class ServiceCenterHome extends StatefulWidget {
  const ServiceCenterHome({super.key});

  @override
  State<ServiceCenterHome> createState() => _ServiceCenterHomeState();
}

class _ServiceCenterHomeState extends State<ServiceCenterHome> {
  bool _showDone = false;

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final f = store.facility(currentAccount(context).facilityId!);
    final all = store.ordersOfFacility(f.id);
    final active = all.where((o) => o.status != OrderStatus.resultReady && o.status != OrderStatus.completed && o.status != OrderStatus.cancelled).toList();
    final done = all.where((o) => !active.contains(o)).toList();
    final shown = _showDone ? done : active;

    return Scaffold(
      appBar: AppBar(title: Text(f.type == FacilityType.lab ? 'المعمل' : 'مركز الأشعة'), actions: const [AccountMenu()]),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(f.name, style: Theme.of(context).textTheme.headlineSmall),
          Text('${f.city} · ${f.address}'),
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: false, label: Text('قيد التنفيذ (${active.length})')),
              ButtonSegment(value: true, label: Text('مكتملة (${done.length})')),
            ],
            selected: {_showDone},
            onSelectionChanged: (s) => setState(() => _showDone = s.first),
          ),
          const SizedBox(height: 12),
          if (shown.isEmpty) EmptyNote(_showDone ? 'لا توجد طلبات مكتملة.' : 'لا توجد طلبات جديدة.'),
          for (final o in shown)
            Card(
              child: ListTile(
                key: Key('center-order-${o.id}'),
                title: Text(store.patient(o.patientId).fullName),
                subtitle: Text('${o.tests.join('، ')}\n${o.doctorId == null ? 'حجز مباشر من المريض' : store.doctor(o.doctorId!).name} · ${fmtDay(o.createdAt)}'),
                isThreeLine: true,
                trailing: StatusChip(o.status.label, tone: orderTone(o.status)),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ProcessOrderScreen(orderId: o.id))),
              ),
            ),
        ],
      ),
    );
  }
}

class ProcessOrderScreen extends StatefulWidget {
  const ProcessOrderScreen({super.key, required this.orderId});
  final String orderId;

  @override
  State<ProcessOrderScreen> createState() => _ProcessOrderScreenState();
}

class _ProcessOrderScreenState extends State<ProcessOrderScreen> {
  final _result = TextEditingController();

  @override
  void dispose() {
    _result.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final o = store.orders.firstWhere((x) => x.id == widget.orderId);
    final p = store.patient(o.patientId);
    final flow = orderFlow(o.type);
    final idx = flow.indexOf(o.status);
    final canAdvance = idx >= 0 && idx < flow.length - 2;
    final canResult = o.status != OrderStatus.cancelled && o.status != OrderStatus.completed && o.resultText == null && idx >= 2;
    final isLab = o.type == OrderType.lab;

    return Scaffold(
      appBar: AppBar(title: Text(o.code)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InfoRow('المريض', '${p.fullName} (${p.age} سنة، ${p.gender == 'male' ? 'ذكر' : 'أنثى'})'),
                  if (!isLab && p.allergies.isNotEmpty) InfoRow('حساسية', p.allergies.join('، ')),
                  InfoRow('المطلوب', o.tests.join('، ')),
                  InfoRow('طلبه', o.doctorId == null ? 'المريض مباشرة' : store.doctor(o.doctorId!).name),
                  if (o.scheduledAt != null) InfoRow('الموعد', fmtDayTime(o.scheduledAt!)),
                ],
              ),
            ),
          ),
          Text('المركز يرى بيانات الطلب فقط، وليس الملف الطبي للمريض.', style: Theme.of(context).textTheme.bodySmall),
          const SectionTitle('مراحل الطلب'),
          for (var i = 0; i < flow.length; i++)
            ListTile(
              dense: true,
              leading: Icon(
                i < idx || o.status == OrderStatus.resultReady || o.status == OrderStatus.completed
                    ? Icons.check_circle
                    : (i == idx ? Icons.radio_button_checked : Icons.radio_button_unchecked),
                color: i <= idx || o.status == OrderStatus.resultReady || o.status == OrderStatus.completed ? Theme.of(context).colorScheme.primary : null,
              ),
              title: Text(flow[i].label),
            ),
          if (o.status == OrderStatus.cancelled) const EmptyNote('الطلب ملغي.'),
          if (canAdvance) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 52,
              child: FilledButton(
                key: const Key('advance-order'),
                onPressed: () => runGuarded(context, () => store.advanceOrder(o.id)),
                child: Text('الانتقال إلى: ${flow[idx + 1].label}'),
              ),
            ),
            TextButton(onPressed: () => runGuarded(context, () => store.cancelOrder(o.id), success: 'تم إلغاء الطلب'), child: const Text('إلغاء الطلب')),
          ],
          if (canResult) ...[
            SectionTitle(isLab ? 'إدخال النتيجة' : 'كتابة التقرير'),
            TextField(
              key: const Key('result-field'),
              controller: _result,
              minLines: 4,
              maxLines: 10,
              decoration: InputDecoration(
                hintText: isLab ? 'مثال: الهيموجلوبين 12.5 جم/دل (طبيعي)' : 'وصف الفحص والنتيجة والانطباع',
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isLab ? 'رفع ملف PDF للنتيجة متاح في تطبيق الموبايل في المرحلة القادمة.' : 'إرفاق صور الأشعة (DICOM أو صور) في المرحلة القادمة.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 52,
              child: FilledButton.icon(
                key: const Key('submit-result'),
                icon: const Icon(Icons.send),
                label: const Text('إرسال النتيجة للمريض والطبيب'),
                onPressed: () => runGuarded(context, () => store.submitResult(o.id, _result.text), success: 'وصلت النتيجة للمريض والطبيب'),
              ),
            ),
          ],
          if (o.resultText != null) ...[
            const SectionTitle('النتيجة المرسلة'),
            Card(child: Padding(padding: const EdgeInsets.all(16), child: Text(o.resultText!, style: const TextStyle(height: 1.7)))),
          ],
        ],
      ),
    );
  }
}
