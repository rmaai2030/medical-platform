import 'package:flutter/material.dart';

import '../../clinic/catalog.dart';
import '../../clinic/models.dart';
import '../common.dart';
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
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('walk-in'),
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const WalkInScreen())),
        icon: const Icon(Icons.person_search),
        label: const Text('مريض في الفرع'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          Text(f.name, style: Theme.of(context).textTheme.headlineSmall),
          Text('${f.city} · ${f.address}'),
          ..._homeVisits(context, f.id),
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
                subtitle: Text('${o.tests.join('، ')}\n${o.doctorId == null ? (o.notes.isNotEmpty ? o.notes : 'حجز مباشر من المريض') : store.doctor(o.doctorId!).name}'
                    ' · ${o.scheduledAt != null ? 'موعد ${fmtDayTime(o.scheduledAt!)}' : fmtDay(o.createdAt)}${o.homeCollection ? ' · سحب من البيت' : ''}'),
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

/// Today's home sample collections, in time order, for the lab's driver.
List<Widget> _homeVisits(BuildContext context, String facilityId) {
  final store = ClinicScope.of(context);
  final now = DateTime.now();
  final list = store.ordersOfFacility(facilityId).where((o) =>
      o.homeCollection && o.scheduledAt != null && o.scheduledAt!.year == now.year && o.scheduledAt!.month == now.month &&
      o.scheduledAt!.day == now.day && o.status == OrderStatus.scheduled).toList()
    ..sort((a, b) => a.scheduledAt!.compareTo(b.scheduledAt!));
  if (list.isEmpty) return const [];
  return [
    SectionTitle('زيارات سحب من البيوت النهارده (${list.length})'),
    for (final o in list)
      Card(
        child: ListTile(
          leading: const Icon(Icons.directions_car_outlined),
          title: Text('${fmtTime(o.scheduledAt!)} · ${store.patient(o.patientId).fullName}'),
          subtitle: Text('${o.address}\n${o.tests.join('، ')}'),
          isThreeLine: true,
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ProcessOrderScreen(orderId: o.id))),
        ),
      ),
  ];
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
                  if (o.homeCollection) InfoRow('سحب من البيت', o.address),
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

/// A patient walks in without booking. Look them up by phone or Patient ID;
/// if they are not on the platform, open a record with the minimum data and
/// an SMS tells them how to see their result on the app.
class WalkInScreen extends StatefulWidget {
  const WalkInScreen({super.key});

  @override
  State<WalkInScreen> createState() => _WalkInScreenState();
}

class _WalkInScreenState extends State<WalkInScreen> {
  final _q = TextEditingController();
  final _name = TextEditingController();
  bool _searched = false;
  PatientRec? _found;
  DateTime? _birth;
  String _gender = 'male';
  final _tests = <String>{};

  @override
  void dispose() {
    _q.dispose();
    _name.dispose();
    super.dispose();
  }

  void _search() {
    setState(() {
      _found = ClinicScope.of(context).findPatient(_q.text);
      _searched = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final f = store.facility(currentAccount(context).facilityId!);
    final theme = Theme.of(context);
    final p = _found;
    final onApp = p != null && store.hasAccount(p.phone);

    return Scaffold(
      appBar: AppBar(title: const Text('مريض في الفرع')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('اسأل المريض: مسجل على التطبيق؟ دوّر برقم موبايله أو رقمه الطبي.', style: theme.textTheme.bodyMedium),
          const SizedBox(height: 12),
          TextField(
            key: const Key('walkin-query'),
            controller: _q,
            keyboardType: TextInputType.text,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _search(),
            decoration: InputDecoration(
              labelText: 'رقم الموبايل أو الرقم الطبي',
              hintText: '01000000001 أو EG-XXXX-XXXX',
              suffixIcon: IconButton(key: const Key('walkin-search'), icon: const Icon(Icons.search), onPressed: _search),
            ),
          ),
          if (_searched && p != null) ...[
            const SizedBox(height: 12),
            Card(
              key: const Key('walkin-found'),
              color: onApp ? const Color(0xFFDDF3E4) : const Color(0xFFFFF0CF),
              child: ListTile(
                leading: Icon(onApp ? Icons.verified_user : Icons.person_outline),
                title: Text(p.fullName),
                subtitle: Text('${p.code} · ${p.age} سنة\n${onApp ? 'مسجل على التطبيق: النتيجة هتوصله على التطبيق' : 'له ملف بس لسه ما دخلش التطبيق: هيشوف النتيجة أول ما يدخل برقمه'}'),
                isThreeLine: true,
              ),
            ),
          ],
          if (_searched && p == null) ...[
            const SizedBox(height: 12),
            Card(
              color: const Color(0xFFDDEFF1),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('مش مسجل. افتح له ملف دلوقتي:', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    TextField(key: const Key('walkin-name'), controller: _name, decoration: const InputDecoration(labelText: 'الاسم بالكامل')),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      key: const Key('walkin-birth'),
                      icon: const Icon(Icons.cake_outlined),
                      label: Text(_birth == null ? 'تاريخ الميلاد' : fmtDate(_birth!)),
                      onPressed: () async {
                        final d = await showDatePicker(context: context, firstDate: DateTime(1920), lastDate: DateTime.now(), initialDate: DateTime(1985));
                        if (d != null) setState(() => _birth = d);
                      },
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<String>(
                      segments: const [ButtonSegment(value: 'male', label: Text('ذكر')), ButtonSegment(value: 'female', label: Text('أنثى'))],
                      selected: {_gender},
                      onSelectionChanged: (s) => setState(() => _gender = s.first),
                    ),
                    const SizedBox(height: 8),
                    Text('هيوصله SMS فيه رقمه الطبي ورابط التطبيق. لما يدخل برقم موبايله هيلاقي الملف والنتيجة.', style: theme.textTheme.bodySmall),
                    const SizedBox(height: 8),
                    BusyButton(
                      label: 'افتح الملف وابعت SMS',
                      busy: false,
                      onPressed: () => runGuarded(context, () {
                        if (_birth == null) throw StateError('اختر تاريخ الميلاد');
                        final rec = store.registerWalkIn(f.id, phone: _q.text, fullName: _name.text, birthDate: _birth!, gender: _gender);
                        setState(() => _found = rec);
                      }, success: 'اتفتح الملف واتبعتت رسالة للمريض'),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (p != null) ...[
            SectionTitle(f.type == FacilityType.lab ? 'التحاليل المطلوبة' : 'الفحص المطلوب'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in f.type == FacilityType.lab ? labTests : radiologyTests)
                  FilterChip(label: Text(t), selected: _tests.contains(t), onSelected: (v) => setState(() => v ? _tests.add(t) : _tests.remove(t))),
              ],
            ),
            const SizedBox(height: 16),
            BusyButton(
              label: 'افتح الطلب وابدأ',
              busy: false,
              onPressed: _tests.isEmpty
                  ? null
                  : () {
                      final navigator = Navigator.of(context);
                      try {
                        final o = store.walkInOrder(f.id, p.id, _tests.toList());
                        navigator.pushReplacement(MaterialPageRoute<void>(builder: (_) => ProcessOrderScreen(orderId: o.id)));
                      } on StateError catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
                      }
                    },
            ),
          ],
          if (store.smsOutbox.isNotEmpty) ...[
            const SectionTitle('رسائل SMS (محاكاة)'),
            for (final m in store.smsOutbox.reversed.take(3))
              ListTile(dense: true, leading: const Icon(Icons.sms_outlined), title: Text(m.phone, textDirection: TextDirection.ltr, textAlign: TextAlign.right), subtitle: Text(m.text)),
          ],
        ],
      ),
    );
  }
}
