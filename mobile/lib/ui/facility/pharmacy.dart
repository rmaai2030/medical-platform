import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../clinic/models.dart';
import '../kit.dart';
import '../patient/more.dart';
import '../rx_view.dart';

class PharmacyHome extends StatefulWidget {
  const PharmacyHome({super.key});

  @override
  State<PharmacyHome> createState() => _PharmacyHomeState();
}

class _PharmacyHomeState extends State<PharmacyHome> {
  final _code = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _open([String? code]) {
    final store = ClinicScope.of(context);
    final pharmacyId = currentAccount(context).facilityId!;
    final rx = store.openByCode(code ?? _code.text, pharmacyId);
    if (rx == null) {
      setState(() => _error = 'لا توجد روشتة بهذا الرقم. راجع الرقم مع المريض.');
      return;
    }
    setState(() => _error = null);
    _code.clear();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DispenseScreen(rxId: rx.id)));
  }

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final acc = currentAccount(context);
    final f = store.facility(acc.facilityId!);
    final history = store.prescriptionsSeenBy(f.id);
    final openForDemo = store.prescriptions.where((r) => !r.closed).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('الصيدلية'), actions: const [AccountMenu()]),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(f.name, style: Theme.of(context).textTheme.headlineSmall),
          Text('${f.city} · ${f.address}'),
          ..._incoming(context, f.id),
          if (store.threadsOfFacility(f.id).isNotEmpty) ...[
            const SectionTitle('رسائل المرضى'),
            for (final t in store.threadsOfFacility(f.id))
              Card(
                child: ListTile(
                  leading: const Icon(Icons.chat_outlined),
                  title: Text(store.patient(t.patientId).fullName),
                  subtitle: Text(t.messages.last.text, maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ChatScreen(threadId: t.id, asPatient: false))),
                ),
              ),
          ],
          const SectionTitle('صرف روشتة'),
          TextField(
            key: const Key('rx-code-field'),
            controller: _code,
            textDirection: TextDirection.ltr,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(hintText: 'RX-XXXX-XXXX', labelText: 'رقم الروشتة', prefixIcon: Icon(Icons.qr_code_2)),
            onSubmitted: (_) => _open(),
          ),
          const SizedBox(height: 8),
          Text('مسح الـ QR بالكاميرا متاح في تطبيق الموبايل. هنا اكتب الرقم المكتوب تحت الرمز.', style: Theme.of(context).textTheme.bodySmall),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          const SizedBox(height: 12),
          SizedBox(height: 52, child: FilledButton(key: const Key('open-rx'), onPressed: _open, child: const Text('فتح الروشتة'))),
          if (openForDemo.isNotEmpty) ...[
            const SectionTitle('للتجربة: روشتات مفتوحة'),
            Text('في الواقع الصيدلية لا ترى هذه القائمة؛ المريض يعرض الرمز. موجودة هنا لتسهيل التجربة.', style: Theme.of(context).textTheme.bodySmall),
            for (final rx in openForDemo)
              Card(
                child: ListTile(
                  key: Key('demo-rx-${rx.id}'),
                  title: Text(rx.code, textDirection: TextDirection.ltr, textAlign: TextAlign.right),
                  subtitle: Text('${store.patient(rx.patientId).fullName} · ${rx.status.label}'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => _open(rx.code),
                ),
              ),
          ],
          const SectionTitle('سجل الصيدلية'),
          if (history.isEmpty) const EmptyNote('لم تتعامل مع روشتات بعد.'),
          for (final rx in history)
            Card(
              child: ListTile(
                title: Text(rx.code, textDirection: TextDirection.ltr, textAlign: TextAlign.right),
                subtitle: Text(rx.events.where((e) => e.pharmacyId == f.id).last.summary),
                trailing: StatusChip(rx.status.label, tone: rxTone(rx.status)),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DispenseScreen(rxId: rx.id))),
              ),
            ),
        ],
      ),
    );
  }
}

List<Widget> _incoming(BuildContext context, String pharmacyId) {
  final store = ClinicScope.of(context);
  final list = store.pharmacyOrdersOf(pharmacyId).where((o) => o.status != PharmacyOrderStatus.done && o.status != PharmacyOrderStatus.unavailable).toList();
  if (list.isEmpty) return const [];
  return [
    SectionTitle('روشتات وصلت من المرضى (${list.length})'),
    for (final o in list)
      Builder(builder: (context) {
        final rx = store.prescriptionById(o.rxId);
        final next = switch (o.status) {
          PharmacyOrderStatus.sent => PharmacyOrderStatus.preparing,
          PharmacyOrderStatus.preparing => o.delivery ? PharmacyOrderStatus.outForDelivery : PharmacyOrderStatus.ready,
          _ => PharmacyOrderStatus.done,
        };
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(child: Text(store.patient(o.patientId).fullName, style: const TextStyle(fontWeight: FontWeight.w700))),
                  StatusChip(o.status.label, tone: Tone.info),
                ]),
                if (rx != null) Text('${rx.code} · ${rx.items.map((i) => i.name).join('، ')}'),
                if (o.photo != null) ...[
                  const Text('صورة روشتة ورقية: راجع الأصل عند التسليم'),
                  const SizedBox(height: 4),
                  ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.memory(Uint8List.fromList(o.photo!), height: 160, fit: BoxFit.cover)),
                ],
                if (o.note.isNotEmpty) Text('ملاحظة: ${o.note}'),
                Text(o.delivery ? 'توصيل: ${o.address}' : 'استلام من الصيدلية'),
                OverflowBar(
                  alignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      icon: const Icon(Icons.chat_outlined),
                      label: const Text('كلّم المريض'),
                      onPressed: () => openChat(context, patientId: o.patientId, facilityId: pharmacyId, asPatient: false),
                    ),
                    if (o.status == PharmacyOrderStatus.sent)
                      TextButton(onPressed: () => store.setPharmacyOrder(o.id, PharmacyOrderStatus.unavailable), child: const Text('غير متوفرة')),
                    FilledButton(
                      key: Key('po-next-${o.id}'),
                      onPressed: () => store.setPharmacyOrder(o.id, next),
                      child: Text(next.label),
                    ),
                  ],
                ),
                Text('الصرف الفعلي يتسجل من «فتح الروشتة» عند التسليم.', style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        );
      }),
  ];
}

/// The pharmacist records what was given for each line: all, part, a permitted
/// substitute, or "not available". Already-dispensed quantities cannot be given again.
class DispenseScreen extends StatefulWidget {
  const DispenseScreen({super.key, required this.rxId});
  final String rxId;

  @override
  State<DispenseScreen> createState() => _DispenseScreenState();
}

class _DispenseScreenState extends State<DispenseScreen> {
  final _qty = <int, int>{};
  final _sub = <int, String?>{};
  final _unavailable = <int>{};

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final rx = store.prescriptionById(widget.rxId)!;
    final p = store.patient(rx.patientId);
    final d = store.doctor(rx.doctorId);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(rx.code)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InfoRow('المريض', '${p.fullName} (${p.age} سنة)'),
                  if (p.allergies.isNotEmpty) InfoRow('حساسية', p.allergies.join('، ')),
                  InfoRow('الطبيب', '${d.name} · ${d.specialty}'),
                  InfoRow('التاريخ', fmtDate(rx.issuedAt)),
                  InfoRow('صالحة حتى', fmtDate(rx.expiresAt)),
                  const SizedBox(height: 6),
                  StatusChip(rx.status.label, tone: rxTone(rx.status)),
                ],
              ),
            ),
          ),
          Text('الصيدلية ترى بيانات الروشتة فقط، وليس الملف الطبي للمريض.', style: theme.textTheme.bodySmall),
          if (rx.closed) ...[
            const SectionTitle('الأدوية'),
            RxItemsView(rx: rx),
          ] else ...[
            const SectionTitle('الصرف'),
            for (var i = 0; i < rx.items.length; i++) _line(context, rx, i),
            if (rx.notes.isNotEmpty) Card(child: ListTile(leading: const Icon(Icons.sticky_note_2_outlined), title: const Text('ملاحظات الطبيب'), subtitle: Text(rx.notes))),
            const SizedBox(height: 16),
            SizedBox(
              height: 56,
              child: FilledButton.icon(
                key: const Key('confirm-dispense'),
                icon: const Icon(Icons.check),
                label: const Text('تسجيل الصرف'),
                onPressed: () {
                  final actions = <int, DispenseAction>{};
                  for (var i = 0; i < rx.items.length; i++) {
                    final q = _qty[i] ?? 0;
                    if (q > 0 || _unavailable.contains(i)) {
                      actions[i] = DispenseAction(qty: q, substituteName: _sub[i], unavailable: _unavailable.contains(i));
                    }
                  }
                  runGuarded(context, () {
                    store.dispense(rx.id, currentAccount(context).facilityId!, actions);
                    setState(() {
                      _qty.clear();
                      _sub.clear();
                      _unavailable.clear();
                    });
                  }, success: 'تم تسجيل الصرف');
                },
              ),
            ),
          ],
          if (rx.events.isNotEmpty) ...[
            const SectionTitle('سجل الروشتة'),
            for (final e in rx.events.reversed)
              ListTile(dense: true, title: Text(e.summary), subtitle: Text('${store.facility(e.pharmacyId).name} · ${fmtDayTime(e.at)}')),
          ],
        ],
      ),
    );
  }

  Widget _line(BuildContext context, Prescription rx, int i) {
    final store = ClinicScope.of(context);
    final item = rx.items[i];
    final alts = item.substitutionAllowed ? store.alternativesFor(item) : const <Drug>[];
    final q = _qty[i] ?? 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(item.name, textDirection: TextDirection.ltr, textAlign: TextAlign.right, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
                if (item.manual) const StatusChip('يدوي – راجعه', tone: Tone.warn),
              ],
            ),
            Text('${item.dose} · ${item.frequency} · ${item.duration}'),
            if (item.instructions.isNotEmpty) Text(item.instructions, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              StatusChip('المطلوب ${item.quantity}'),
              if (item.dispensedQty > 0) StatusChip('صُرف ${item.dispensedQty}${item.dispensedAs != null ? ' (${item.dispensedAs})' : ''}', tone: Tone.good),
              StatusChip(item.substitutionAllowed ? 'مسموح بالبديل' : 'بدون بديل', tone: item.substitutionAllowed ? Tone.neutral : Tone.warn),
            ]),
            if (item.remaining == 0)
              const Padding(padding: EdgeInsets.only(top: 8), child: Text('تم صرف هذا الدواء بالكامل.'))
            else ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Expanded(child: Text('الكمية المصروفة الآن')),
                  IconButton(onPressed: q > 0 ? () => setState(() => _qty[i] = q - 1) : null, icon: const Icon(Icons.remove_circle_outline)),
                  Text('$q', key: Key('qty-$i'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  IconButton(
                    key: Key('qty-plus-$i'),
                    onPressed: q < item.remaining
                        ? () => setState(() {
                              _qty[i] = q + 1;
                              _unavailable.remove(i);
                            })
                        : null,
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
              if (alts.isNotEmpty)
                DropdownButtonFormField<String?>(
                  initialValue: _sub[i],
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'صرف بديل (اختياري)'),
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('نفس الدواء')),
                    for (final a in alts) DropdownMenuItem<String?>(value: a.title, child: Text('${a.title} (${a.ingredient})', textDirection: TextDirection.ltr)),
                  ],
                  onChanged: (v) => setState(() => _sub[i] = v),
                ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _unavailable.contains(i),
                title: const Text('غير متوفر حالياً'),
                onChanged: (v) => setState(() {
                  if (v == true) {
                    _unavailable.add(i);
                    _qty[i] = 0;
                  } else {
                    _unavailable.remove(i);
                  }
                }),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
