import 'package:flutter/material.dart';

import '../../clinic/catalog.dart';
import '../../clinic/models.dart';
import '../kit.dart';

/// The patient books a lab test or a scan at a time: at the branch, or (for
/// labs that offer it) a sample taken at home. With [orderId], a doctor's
/// order that has no time yet gets one.
class BookFacilityScreen extends StatefulWidget {
  const BookFacilityScreen({super.key, this.orderId, this.initialType = OrderType.lab, this.initialFacilityId, this.initialHome = false});
  final String? orderId;
  final OrderType initialType;
  final String? initialFacilityId;
  final bool initialHome;

  @override
  State<BookFacilityScreen> createState() => _BookFacilityScreenState();
}

class _BookFacilityScreenState extends State<BookFacilityScreen> {
  late OrderType _type = widget.initialType;
  final _tests = <String>{};
  late String? _facilityId = widget.initialFacilityId;
  DateTime? _day;
  DateTime? _slot;
  late bool _home = widget.initialHome;
  final _address = TextEditingController();

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  /// A package's price when the tests are exactly a package, else the sum of test prices.
  int _estimate(Facility f, List<String> tests) {
    for (final p in f.packages) {
      if (p.tests.length == tests.length && p.tests.every(tests.contains)) return p.price;
    }
    return tests.fold(0, (s, t) => s + (f.prices[t] ?? 0));
  }

  List<DateTime> _days() {
    final n = DateTime.now();
    return List.generate(10, (i) => DateTime(n.year, n.month, n.day + i));
  }

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final theme = Theme.of(context);
    final order = widget.orderId == null ? null : store.orders.firstWhere((o) => o.id == widget.orderId);
    final type = order?.type ?? _type;
    final facilities = order != null
        ? [store.facility(order.facilityId)]
        : store.facilitiesOf(type == OrderType.lab ? FacilityType.lab : FacilityType.radiology);
    final f = _facilityId == null ? (facilities.length == 1 ? facilities.first : null) : store.facility(_facilityId!);
    final days = _days();
    final day = _day ?? (f == null ? days.first : days.firstWhere((d) => store.facilitySlots(f.id, d).any((s) => s.free), orElse: () => days.first));
    final slots = f == null ? const <({DateTime at, bool free})>[] : store.facilitySlots(f.id, day);
    final tests = order?.tests ?? _tests.toList();
    final ready = f != null && _slot != null && tests.isNotEmpty && (!_home || _address.text.trim().isNotEmpty);

    return Scaffold(
      appBar: AppBar(title: Text(order == null ? 'احجز تحليل أو أشعة' : 'حدد موعد ${order.code}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (order == null) ...[
            SegmentedButton<OrderType>(
              segments: const [
                ButtonSegment(value: OrderType.lab, label: Text('تحاليل'), icon: Icon(Icons.science_outlined)),
                ButtonSegment(value: OrderType.radiology, label: Text('أشعة'), icon: Icon(Icons.monitor_heart_outlined)),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() {
                _type = s.first;
                _tests.clear();
                _facilityId = null;
                _slot = null;
                _home = false;
              }),
            ),
            const SectionTitle('المطلوب'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in _type == OrderType.lab ? labTests : radiologyTests)
                  FilterChip(
                    label: Text(t),
                    selected: _tests.contains(t),
                    onSelected: (v) => setState(() => v ? _tests.add(t) : _tests.remove(t)),
                  ),
              ],
            ),
          ] else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InfoRow('المطلوب', order.tests.join('، ')),
                    if (order.doctorId != null) InfoRow('طلبه', store.doctor(order.doctorId!).name),
                  ],
                ),
              ),
            ),
          if (f != null && order == null && f.packages.isNotEmpty) ...[
            const SectionTitle('باقات المعمل'),
            for (final p in f.packages)
              Card(
                child: ListTile(
                  key: Key('package-${p.name}'),
                  leading: const Icon(Icons.inventory_2_outlined),
                  title: Text(p.name),
                  subtitle: Text(p.tests.join('، ')),
                  trailing: Text('${p.price} ج', style: const TextStyle(fontWeight: FontWeight.w700)),
                  onTap: () => setState(() => _tests
                    ..clear()
                    ..addAll(p.tests)),
                ),
              ),
          ],
          if (f != null && tests.isNotEmpty && tests.every(f.prices.containsKey))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'التكلفة التقريبية: ${_estimate(f, tests)} جنيه، تُدفع في ${type == OrderType.lab ? 'المعمل' : 'المركز'}',
                key: const Key('price-estimate'),
                style: theme.textTheme.titleSmall,
              ),
            ),
          SectionTitle(type == OrderType.lab ? 'المعمل' : 'مركز الأشعة'),
          for (final x in facilities)
            Card(
              shape: f?.id == x.id
                  ? RoundedRectangleBorder(side: BorderSide(color: theme.colorScheme.primary, width: 2), borderRadius: BorderRadius.circular(12))
                  : null,
              child: ListTile(
                key: Key('facility-${x.id}'),
                title: Text(x.name),
                subtitle: Text('${x.city} · ${x.address}${_tests.isNotEmpty && _tests.every(x.prices.containsKey) ? ' · ${_estimate(x, _tests.toList())} ج' : ''}\nمن ${fmtTime(DateTime(2000, 1, 1, x.openHour))} إلى ${fmtTime(DateTime(2000, 1, 1, x.closeHour))}'
                    '${x.homeCollection ? ' · سحب من المنزل' : ''}'),
                isThreeLine: true,
                trailing: f?.id == x.id ? Icon(Icons.check_circle, color: theme.colorScheme.primary) : null,
                onTap: () => setState(() {
                  _facilityId = x.id;
                  _slot = null;
                  _home = false;
                }),
              ),
            ),
          if (f != null && f.homeCollection) ...[
            const SectionTitle('مكان سحب العينة'),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('في الفرع'), icon: Icon(Icons.store_outlined)),
                ButtonSegment(value: true, label: Text('في البيت'), icon: Icon(Icons.home_outlined)),
              ],
              selected: {_home},
              onSelectionChanged: (s) => setState(() => _home = s.first),
            ),
            if (_home) ...[
              const SizedBox(height: 8),
              TextField(
                key: const Key('home-address'),
                controller: _address,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: 'العنوان بالتفصيل', hintText: 'الشارع، رقم العمارة، الدور'),
              ),
            ],
          ],
          if (f != null) ...[
            const SectionTitle('اليوم'),
            SizedBox(
              height: 64,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final x in days)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: Builder(builder: (context) {
                        final s = store.facilitySlots(f.id, x);
                        final free = s.where((v) => v.free).length;
                        return ChoiceChip(
                          label: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(fmtDay(x)),
                              Text(x.weekday == DateTime.friday ? 'مغلق' : (free == 0 ? 'كامل' : '$free متاح'), style: const TextStyle(fontSize: 11)),
                            ],
                          ),
                          selected: x == day,
                          onSelected: (_) => setState(() {
                            _day = x;
                            _slot = null;
                          }),
                        );
                      }),
                    ),
                ],
              ),
            ),
            SectionTitle('المواعيد – ${fmtDay(day)}'),
            if (slots.isEmpty) const EmptyNote('لا توجد مواعيد في هذا اليوم.'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final v in slots)
                  ChoiceChip(
                    key: Key('fslot-${v.at.hour}-${v.at.minute}'),
                    label: Text(
                      v.free || _home ? fmtTime(v.at) : '${fmtTime(v.at)} · كامل',
                      style: v.free || _home ? null : TextStyle(decoration: TextDecoration.lineThrough, color: theme.disabledColor),
                    ),
                    selected: v.at == _slot,
                    onSelected: v.free || _home ? (_) => setState(() => _slot = v.at) : null,
                  ),
              ],
            ),
            if (slots.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _home ? 'المندوب يوصل في حدود نص ساعة من الموعد.' : 'المشطوب اكتمل عدده. الفرع يستقبل ${f.perSlot} في كل موعد.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
          ],
          const SizedBox(height: 20),
          Text('التكلفة تُدفع في ${type == OrderType.lab ? 'المعمل' : 'المركز'} أو للمندوب. التطبيق لا يأخذ أي فلوس.', style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          SizedBox(
            height: 56,
            child: FilledButton(
              key: const Key('confirm-facility'),
              onPressed: !ready
                  ? null
                  : () {
                      final messenger = ScaffoldMessenger.of(context);
                      final navigator = Navigator.of(context);
                      try {
                        store.bookFacility(
                          patientId: activePatientId(context),
                          facilityId: f.id,
                          at: _slot!,
                          tests: tests,
                          orderId: order?.id,
                          home: _home,
                          address: _address.text,
                        );
                        navigator.pop();
                        messenger.showSnackBar(SnackBar(content: Text('تم الحجز في ${f.name} ${fmtDayTime(_slot!)}')));
                      } on StateError catch (e) {
                        setState(() => _slot = null);
                        messenger.showSnackBar(SnackBar(content: Text(e.message), backgroundColor: theme.colorScheme.error));
                      }
                    },
              child: Text(_slot == null ? 'اختر موعداً' : 'تأكيد الحجز ${fmtDayTime(_slot!)}'),
            ),
          ),
        ],
      ),
    );
  }
}
