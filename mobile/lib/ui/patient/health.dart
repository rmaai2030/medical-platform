import 'package:flutter/material.dart';

import '../../clinic/models.dart';
import '../../clinic/store.dart';
import '../common.dart';
import '../kit.dart';
import 'more.dart';

// ------------------------------------------------------------- reminders

/// Medicine times for today, with a tick for each dose taken.
class RemindersScreen extends StatelessWidget {
  const RemindersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final pid = activePatientId(context);
    final list = store.remindersOf(pid);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final doses = [
      for (final r in list)
        for (final h in r.times) (r: r, h: h),
    ]..sort((a, b) => a.h.compareTo(b.h));
    final taken = doses.where((d) => d.r.taken.contains(ClinicStore.doseKey(today, d.h))).length;

    return Scaffold(
      appBar: AppBar(title: const Text('أدويتي ومواعيدها')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add-reminder'),
        onPressed: () => showDialog<void>(context: context, builder: (_) => _AddReminderDialog(patientId: pid)),
        icon: const Icon(Icons.add_alarm),
        label: const Text('أضف دواء'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          if (doses.isNotEmpty)
            Card(
              color: Theme.of(context).colorScheme.primaryContainer,
              child: ListTile(
                leading: const Icon(Icons.medication_outlined),
                title: Text('النهارده: أخدت $taken من ${doses.length} جرعة'),
                subtitle: LinearProgressIndicator(value: doses.isEmpty ? 0 : taken / doses.length),
              ),
            ),
          const SectionTitle('جرعات اليوم'),
          if (doses.isEmpty) const EmptyNote('مفيش أدوية متسجلة. أضف دواء علشان نفكرك بمواعيده.'),
          for (final d in doses)
            Card(
              child: CheckboxListTile(
                key: Key('dose-${d.r.id}-${d.h}'),
                value: d.r.taken.contains(ClinicStore.doseKey(today, d.h)),
                onChanged: (_) => store.toggleTaken(d.r.id, today, d.h),
                title: Text(d.r.name),
                subtitle: Text('${fmtTime(DateTime(2000, 1, 1, d.h))}${d.r.note.isEmpty ? '' : ' · ${d.r.note}'}'),
                secondary: Icon(
                  d.h < now.hour && !d.r.taken.contains(ClinicStore.doseKey(today, d.h)) ? Icons.alarm_off : Icons.alarm,
                  color: d.h < now.hour && !d.r.taken.contains(ClinicStore.doseKey(today, d.h)) ? Theme.of(context).colorScheme.error : null,
                ),
              ),
            ),
          if (list.isNotEmpty) const SectionTitle('الأدوية'),
          for (final r in list)
            ListTile(
              title: Text(r.name),
              subtitle: Text(r.times.map((h) => fmtTime(DateTime(2000, 1, 1, h))).join(' · ')),
              trailing: IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'حذف', onPressed: () => store.removeReminder(r.id)),
            ),
          const SizedBox(height: 8),
          Text('في النسخة الكاملة يوصلك إشعار على الموبايل في كل ميعاد.', style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _AddReminderDialog extends StatefulWidget {
  const _AddReminderDialog({required this.patientId});
  final String patientId;

  @override
  State<_AddReminderDialog> createState() => _AddReminderDialogState();
}

class _AddReminderDialogState extends State<_AddReminderDialog> {
  final _name = TextEditingController();
  final _note = TextEditingController();
  final _hours = <int>{9};

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    return AlertDialog(
      title: const Text('دواء جديد'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(key: const Key('reminder-name'), controller: _name, decoration: const InputDecoration(labelText: 'اسم الدواء')),
            const SizedBox(height: 8),
            TextField(controller: _note, decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)', hintText: 'بعد الأكل')),
            const SizedBox(height: 12),
            const Text('المواعيد'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final h in const [7, 8, 9, 12, 14, 15, 18, 20, 21, 22])
                  FilterChip(
                    label: Text(fmtTime(DateTime(2000, 1, 1, h))),
                    selected: _hours.contains(h),
                    onSelected: (v) => setState(() => v ? _hours.add(h) : _hours.remove(h)),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
        FilledButton(
          key: const Key('save-reminder'),
          onPressed: () => runGuarded(context, () {
            store.addReminder(widget.patientId, _name.text, _hours.toList(), note: _note.text);
            Navigator.pop(context);
          }),
          child: const Text('حفظ'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- vitals

/// Home readings of blood pressure, sugar and weight, with a chart the doctor also sees.
class VitalsScreen extends StatefulWidget {
  const VitalsScreen({super.key, this.patientId});
  final String? patientId;

  @override
  State<VitalsScreen> createState() => _VitalsScreenState();
}

class _VitalsScreenState extends State<VitalsScreen> {
  VitalKind _kind = VitalKind.bloodPressure;

  String _fmt(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final pid = widget.patientId ?? activePatientId(context);
    final list = store.vitalsOf(pid, _kind);
    final own = widget.patientId == null;
    return Scaffold(
      appBar: AppBar(title: const Text('القياسات')),
      floatingActionButton: own
          ? FloatingActionButton.extended(
              key: const Key('add-vital'),
              onPressed: () => showDialog<void>(context: context, builder: (_) => _AddVitalDialog(patientId: pid, kind: _kind)),
              icon: const Icon(Icons.add),
              label: Text('سجّل ${_kind.label}'),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          SegmentedButton<VitalKind>(
            segments: [for (final k in VitalKind.values) ButtonSegment(value: k, label: Text(k.label))],
            selected: {_kind},
            onSelectionChanged: (s) => setState(() => _kind = s.first),
          ),
          const SizedBox(height: 12),
          if (list.isEmpty)
            const EmptyNote('مفيش قياسات لسه.')
          else ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('آخر قياس: ${_fmt(list.last.value)}${list.last.value2 == null ? '' : '/${_fmt(list.last.value2!)}'} ${_kind.unit}',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 12),
                    SizedBox(height: 180, child: _Chart(values: list, kind: _kind)),
                    const SizedBox(height: 4),
                    Text(_hint(_kind), style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ),
            const SectionTitle('السجل'),
            for (final v in list.reversed)
              ListTile(
                dense: true,
                title: Text('${_fmt(v.value)}${v.value2 == null ? '' : '/${_fmt(v.value2!)}'} ${_kind.unit}', textDirection: TextDirection.rtl),
                subtitle: Text(fmtDayTime(v.at)),
              ),
          ],
          const SizedBox(height: 8),
          Text('القياسات للمتابعة فقط ولا تغني عن استشارة الطبيب.', style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }

  String _hint(VitalKind k) => switch (k) {
        VitalKind.bloodPressure => 'الخط المتقطع عند 140/90: لو قراءاتك فوقه باستمرار كلّم طبيبك.',
        VitalKind.sugar => 'الخط المتقطع عند 180 مجم/دل بعد الأكل.',
        VitalKind.weight => 'تابع وزنك في نفس الميعاد كل مرة.',
      };
}

class _Chart extends StatelessWidget {
  const _Chart({required this.values, required this.kind});
  final List<Vital> values;
  final VitalKind kind;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Directionality(
      textDirection: TextDirection.ltr, // time runs left to right on a chart
      child: CustomPaint(
        painter: _ChartPainter(values, kind, scheme.primary, const Color(0xFFB4532A), scheme.outlineVariant, scheme.onSurfaceVariant),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter(this.values, this.kind, this.c1, this.c2, this.grid, this.text);
  final List<Vital> values;
  final VitalKind kind;
  final Color c1, c2, grid, text;

  @override
  void paint(Canvas canvas, Size size) {
    final all = [for (final v in values) v.value, for (final v in values) if (v.value2 != null) v.value2!];
    final limits = switch (kind) { VitalKind.bloodPressure => [140.0, 90.0], VitalKind.sugar => [180.0], VitalKind.weight => <double>[] };
    var lo = [...all, ...limits].reduce((a, b) => a < b ? a : b);
    var hi = [...all, ...limits].reduce((a, b) => a > b ? a : b);
    final pad = (hi - lo) * 0.15 + 2;
    lo -= pad;
    hi += pad;
    const left = 34.0, bottom = 6.0;
    final w = size.width - left, h = size.height - bottom;
    double y(double v) => h - (v - lo) / (hi - lo) * h;
    double x(int i) => left + (values.length == 1 ? w / 2 : i * w / (values.length - 1));

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final v = lo + (hi - lo) * i / 3;
      canvas.drawLine(Offset(left, y(v)), Offset(size.width, y(v)), gridPaint);
      final tp = TextPainter(text: TextSpan(text: v.round().toString(), style: TextStyle(color: text, fontSize: 10)), textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, Offset(0, y(v) - tp.height / 2));
    }
    final dash = Paint()
      ..color = const Color(0xFFB8860B)
      ..strokeWidth = 1.2;
    for (final l in limits) {
      for (var px = left; px < size.width; px += 8) {
        canvas.drawLine(Offset(px, y(l)), Offset(px + 4, y(l)), dash);
      }
    }
    void series(List<double> s, Color c) {
      final p = Paint()
        ..color = c
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      final path = Path();
      for (var i = 0; i < s.length; i++) {
        i == 0 ? path.moveTo(x(i), y(s[i])) : path.lineTo(x(i), y(s[i]));
      }
      canvas.drawPath(path, p);
      final dot = Paint()..color = c;
      for (var i = 0; i < s.length; i++) {
        canvas.drawCircle(Offset(x(i), y(s[i])), 3.5, dot);
      }
    }

    series([for (final v in values) v.value], c1);
    if (kind == VitalKind.bloodPressure) series([for (final v in values) v.value2 ?? v.value], c2);
  }

  @override
  bool shouldRepaint(covariant _ChartPainter old) => old.values != values || old.kind != kind;
}

class _AddVitalDialog extends StatefulWidget {
  const _AddVitalDialog({required this.patientId, required this.kind});
  final String patientId;
  final VitalKind kind;

  @override
  State<_AddVitalDialog> createState() => _AddVitalDialogState();
}

class _AddVitalDialogState extends State<_AddVitalDialog> {
  final _a = TextEditingController();
  final _b = TextEditingController();

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bp = widget.kind == VitalKind.bloodPressure;
    return AlertDialog(
      title: Text('${widget.kind.label} (${widget.kind.unit})'),
      content: Row(
        children: [
          Expanded(
            child: TextField(
              key: const Key('vital-a'),
              controller: _a,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: bp ? 'الانقباضي (العالي)' : 'القراءة'),
            ),
          ),
          if (bp) ...[
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                key: const Key('vital-b'),
                controller: _b,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'الانبساطي (الواطي)'),
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
        FilledButton(
          key: const Key('save-vital'),
          onPressed: () => runGuarded(context, () {
            final a = double.tryParse(_a.text.trim());
            final b = double.tryParse(_b.text.trim());
            if (a == null || (bp && b == null)) throw StateError('اكتب أرقاماً فقط');
            ClinicScope.of(context).addVital(widget.patientId, widget.kind, a, value2: b);
            Navigator.pop(context);
          }),
          child: const Text('حفظ'),
        ),
      ],
    );
  }
}

// -------------------------------------------------------- emergency card

/// What a stranger or a paramedic needs in an emergency, ready to show.
class EmergencyCardScreen extends StatelessWidget {
  const EmergencyCardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final p = store.patient(activePatientId(context));
    String list(List<String> l) => l.isEmpty ? 'لا يوجد' : l.join('، ');
    return Scaffold(
      appBar: AppBar(
        title: const Text('كارت الطوارئ'),
        actions: [
          IconButton(
            key: const Key('edit-card'),
            tooltip: 'تعديل',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const HealthCardEditScreen())),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: const Color(0xFFFCE1DE),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Icon(Icons.emergency, color: Color(0xFF9B2C20), size: 32),
                    const SizedBox(width: 8),
                    Expanded(child: Text(p.fullName, style: Theme.of(context).textTheme.titleLarge)),
                  ]),
                  const SizedBox(height: 12),
                  InfoRow('السن', '${p.age} سنة'),
                  InfoRow('فصيلة الدم', p.bloodType.isEmpty ? 'غير مسجلة' : p.bloodType),
                  InfoRow('حساسية', list(p.allergies)),
                  InfoRow('أمراض مزمنة', list(p.chronic)),
                  InfoRow('أدوية حالية', list(p.currentMeds)),
                  const Divider(),
                  InfoRow('اتصل بـ', p.emergencyName.isEmpty ? 'غير مسجل' : p.emergencyName),
                  if (p.emergencyPhone.isNotEmpty) InfoRow('رقمه', p.emergencyPhone),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text('في الطوارئ اتصل بالإسعاف 123. الكارت ده بيظهر من غير ما حد يدخل ملفك الكامل.', style: Theme.of(context).textTheme.bodySmall),
          if (p.insuranceCompany.isNotEmpty) ...[
            const SectionTitle('التأمين الصحي'),
            Card(child: ListTile(leading: const Icon(Icons.health_and_safety_outlined), title: Text(p.insuranceCompany), subtitle: Text('رقم الكارت ${p.insuranceNumber}'))),
          ],
        ],
      ),
    );
  }
}

class HealthCardEditScreen extends StatefulWidget {
  const HealthCardEditScreen({super.key});

  @override
  State<HealthCardEditScreen> createState() => _HealthCardEditScreenState();
}

class _HealthCardEditScreenState extends State<HealthCardEditScreen> {
  late final TextEditingController _en, _ep, _ic, _in;
  String _blood = '';
  bool _init = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    final p = ClinicScope.of(context).patient(activePatientId(context));
    _en = TextEditingController(text: p.emergencyName);
    _ep = TextEditingController(text: p.emergencyPhone);
    _ic = TextEditingController(text: p.insuranceCompany);
    _in = TextEditingController(text: p.insuranceNumber);
    _blood = p.bloodType;
    _init = true;
  }

  @override
  void dispose() {
    for (final c in [_en, _ep, _ic, _in]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('بيانات الطوارئ والتأمين')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<String>(
            initialValue: _blood.isEmpty ? null : _blood,
            decoration: const InputDecoration(labelText: 'فصيلة الدم'),
            items: [for (final b in const ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-']) DropdownMenuItem(value: b, child: Text(b))],
            onChanged: (v) => setState(() => _blood = v ?? ''),
          ),
          const SizedBox(height: 12),
          TextField(controller: _en, decoration: const InputDecoration(labelText: 'شخص نتصل به في الطوارئ', hintText: 'الاسم وصلة القرابة')),
          const SizedBox(height: 12),
          TextField(controller: _ep, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'رقمه')),
          const SectionTitle('التأمين الصحي (اختياري)'),
          TextField(controller: _ic, decoration: const InputDecoration(labelText: 'شركة التأمين')),
          const SizedBox(height: 12),
          TextField(controller: _in, decoration: const InputDecoration(labelText: 'رقم الكارت')),
          const SizedBox(height: 24),
          BusyButton(
            label: 'حفظ',
            busy: false,
            onPressed: () {
              ClinicScope.of(context).updateHealthCard(
                activePatientId(context),
                bloodType: _blood,
                emergencyName: _en.text,
                emergencyPhone: _ep.text,
                insuranceCompany: _ic.text,
                insuranceNumber: _in.text,
              );
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- family

class FamilyScreen extends StatelessWidget {
  const FamilyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final acc = currentAccount(context);
    final active = activePatientId(context);
    final ids = [if (acc.patientId != null) acc.patientId!, ...acc.familyIds];
    return Scaffold(
      appBar: AppBar(title: const Text('ملفات الأسرة')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add-family'),
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AddFamilyScreen())),
        icon: const Icon(Icons.person_add_alt),
        label: const Text('أضف فرد'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          Text('كل فرد له ملف طبي ورقم طبي مستقل. اختار الملف اللي عايز تحجز أو تشوف له.', style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 12),
          for (final id in ids)
            Card(
              child: ListTile(
                key: Key('profile-$id'),
                leading: CircleAvatar(child: Text(store.patient(id).fullName.characters.first)),
                title: Text(store.patient(id).fullName),
                subtitle: Text('${id == acc.patientId ? 'أنا' : 'فرد من الأسرة'} · ${store.patient(id).age} سنة · ${store.patient(id).code}'),
                trailing: id == active ? const StatusChip('المعروض الآن', tone: Tone.good) : null,
                onTap: () {
                  store.switchProfile(acc.phone, id);
                  Navigator.pop(context);
                },
              ),
            ),
        ],
      ),
    );
  }
}

class AddFamilyScreen extends StatefulWidget {
  const AddFamilyScreen({super.key});

  @override
  State<AddFamilyScreen> createState() => _AddFamilyScreenState();
}

class _AddFamilyScreenState extends State<AddFamilyScreen> {
  final _name = TextEditingController();
  DateTime? _birth;
  String _gender = 'male';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('فرد جديد')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(key: const Key('family-name'), controller: _name, decoration: const InputDecoration(labelText: 'الاسم بالكامل')),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('family-birth'),
            icon: const Icon(Icons.cake_outlined),
            label: Text(_birth == null ? 'تاريخ الميلاد' : fmtDate(_birth!)),
            onPressed: () async {
              final d = await showDatePicker(context: context, firstDate: DateTime(1920), lastDate: DateTime.now(), initialDate: DateTime(2018));
              if (d != null) setState(() => _birth = d);
            },
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: const [ButtonSegment(value: 'male', label: Text('ذكر')), ButtonSegment(value: 'female', label: Text('أنثى'))],
            selected: {_gender},
            onSelectionChanged: (s) => setState(() => _gender = s.first),
          ),
          const SizedBox(height: 24),
          BusyButton(
            label: 'إضافة',
            busy: false,
            onPressed: () => runGuarded(context, () {
              if (_birth == null) throw StateError('اختر تاريخ الميلاد');
              final store = ClinicScope.of(context);
              final p = store.addFamilyMember(currentAccount(context).phone, fullName: _name.text, birthDate: _birth!, gender: _gender);
              store.switchProfile(currentAccount(context).phone, p.id);
              Navigator.of(context).popUntil((r) => r.isFirst);
            }, success: 'اتضاف الملف، وهو المعروض دلوقتي'),
          ),
        ],
      ),
    );
  }
}

// --------------------------------------------------------- notifications

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ClinicScope.of(context).markAllRead(activePatientId(context));
    });
  }

  @override
  Widget build(BuildContext context) {
    final list = ClinicScope.of(context).notificationsOf(activePatientId(context));
    return Scaffold(
      appBar: AppBar(title: const Text('الإشعارات')),
      body: list.isEmpty
          ? const Padding(padding: EdgeInsets.all(16), child: EmptyNote('مفيش إشعارات.'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final n in list)
                  Card(
                    child: ListTile(
                      leading: Icon(n.read ? Icons.notifications_none : Icons.notifications_active, color: Theme.of(context).colorScheme.primary),
                      title: Text(n.title),
                      subtitle: Text('${n.body}\n${fmtDayTime(n.at)}'),
                      isThreeLine: true,
                    ),
                  ),
              ],
            ),
    );
  }
}

// --------------------------------------------------------------- privacy

/// Who may open my record, and who opened it.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final pid = activePatientId(context);
    final consents = store.activeConsents(pid);
    final log = store.accessOf(pid);
    return Scaffold(
      appBar: AppBar(title: const Text('الخصوصية')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('الطبيب يفتح ملفك لو عندك موعد أو زيارة معاه، أو لو أنت سمحت له. تقدر تسحب السماح في أي وقت.', style: Theme.of(context).textTheme.bodyMedium),
          SectionTitle(
            'أطباء سمحت لهم',
            trailing: TextButton.icon(
              key: const Key('grant-consent'),
              icon: const Icon(Icons.add),
              label: const Text('اسمح لطبيب'),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (ctx) => SimpleDialog(
                  title: const Text('اسمح لطبيب بفتح ملفك 7 أيام'),
                  children: [
                    for (final d in store.doctors.values)
                      SimpleDialogOption(
                        onPressed: () {
                          store.grantConsent(pid, d.id);
                          Navigator.pop(ctx);
                        },
                        child: Text('${d.name} · ${d.specialty}'),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (consents.isEmpty) const EmptyNote('مفيش سماح مفتوح.'),
          for (final c in consents)
            Card(
              child: ListTile(
                title: Text(store.doctor(c.doctorId).name),
                subtitle: Text('مسموح حتى ${fmtDate(c.expiresAt)}'),
                trailing: TextButton(onPressed: () => store.revokeConsent(pid, c.doctorId), child: const Text('سحب السماح')),
              ),
            ),
          const SectionTitle('مين فتح ملفي'),
          if (log.isEmpty) const EmptyNote('محدش فتح ملفك لحد دلوقتي.'),
          for (final e in log) ListTile(dense: true, leading: const Icon(Icons.visibility_outlined), title: Text(e.who), subtitle: Text('${e.what} · ${fmtDayTime(e.at)}')),
        ],
      ),
    );
  }
}

// ------------------------------------------------------ external reports

/// An older report from before the platform, added by the patient.
class AddExternalRecordScreen extends StatefulWidget {
  const AddExternalRecordScreen({super.key});

  @override
  State<AddExternalRecordScreen> createState() => _AddExternalRecordScreenState();
}

class _AddExternalRecordScreenState extends State<AddExternalRecordScreen> {
  final _title = TextEditingController();
  final _note = TextEditingController();
  String _kind = 'تحليل';
  DateTime _date = DateTime.now();
  List<int>? _photo;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تقرير قديم')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final k in const ['تحليل', 'أشعة', 'روشتة', 'تقرير طبي', 'عملية'])
                ChoiceChip(label: Text(k), selected: _kind == k, onSelected: (_) => setState(() => _kind = k)),
            ],
          ),
          const SizedBox(height: 12),
          TextField(key: const Key('ext-title'), controller: _title, decoration: const InputDecoration(labelText: 'العنوان', hintText: 'مثال: أشعة رنين على الركبة')),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.event),
            label: Text('التاريخ: ${fmtDate(_date)}'),
            onPressed: () async {
              final d = await showDatePicker(context: context, firstDate: DateTime(1990), lastDate: DateTime.now(), initialDate: _date);
              if (d != null) setState(() => _date = d);
            },
          ),
          const SizedBox(height: 12),
          TextField(controller: _note, minLines: 3, maxLines: 8, decoration: const InputDecoration(labelText: 'النتيجة أو الملاحظات')),
          const SizedBox(height: 8),
          const SizedBox(height: 4),
          OutlinedButton.icon(
            key: const Key('ext-photo'),
            icon: Icon(_photo == null ? Icons.add_a_photo_outlined : Icons.check_circle),
            label: Text(_photo == null ? 'صوّر التقرير' : 'اتضافت الصورة، غيّرها'),
            onPressed: () async {
              final p = await pickPhoto(context);
              if (p != null) setState(() => _photo = p);
            },
          ),
          Text('التقارير اللي بتضيفها بتظهر للطبيب على إنها «أضافها المريض».', style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 24),
          BusyButton(
            label: 'حفظ في ملفي',
            busy: false,
            onPressed: () => runGuarded(context, () {
              ClinicScope.of(context).addExternalRecord(activePatientId(context), title: _title.text, kind: _kind, date: _date, note: _note.text, image: _photo);
              Navigator.pop(context);
            }, success: 'اتضاف التقرير لملفك'),
          ),
        ],
      ),
    );
  }
}
