import 'package:flutter/material.dart';

import '../../clinic/catalog.dart';
import '../../clinic/models.dart';
import '../kit.dart';
import '../patient/health.dart';
import '../patient/patient_records.dart';

/// A visit: the patient's file (opened through the appointment), diagnosis,
/// the prescription and any lab or radiology orders, saved together.
class VisitScreen extends StatefulWidget {
  const VisitScreen({super.key, required this.patientId, this.appointmentId});
  final String patientId;
  final String? appointmentId;

  @override
  State<VisitScreen> createState() => _VisitScreenState();
}

class _VisitScreenState extends State<VisitScreen> {
  bool _logged = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_logged) return;
    _logged = true;
    // The patient sees every opening of their record under «الخصوصية».
    final store = ClinicScope.of(context);
    final doctorId = currentAccount(context).doctorId;
    if (doctorId != null) store.logAccess(widget.patientId, store.doctor(doctorId).name, 'فتح الملف للكشف');
  }

  final _complaint = TextEditingController();
  final _diagnosis = TextEditingController();
  final _rxNotes = TextEditingController();
  final _items = <RxItem>[];
  final _labs = <String>{};
  final _rads = <String>{};
  String? _labId;
  String? _radId;

  @override
  void dispose() {
    _complaint.dispose();
    _diagnosis.dispose();
    _rxNotes.dispose();
    super.dispose();
  }

  Future<void> _addDrug() async {
    final item = await showModalBottomSheet<RxItem>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ClinicScope(store: ClinicScope.of(context), child: const DrugEditor()),
    );
    if (item == null || !mounted) return;
    final p = ClinicScope.of(context).patient(widget.patientId);
    final clash = allergyClash(p.allergies, item);
    if (clash != null) {
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 36),
          title: const Text('تنبيه حساسية'),
          content: Text('المريض عنده حساسية من $clash، و${item.name} ممكن يسبب نفس الحساسية.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء الدواء')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إضافته رغم التنبيه')),
          ],
        ),
      );
      if (go != true) return;
    }
    setState(() => _items.add(item));
  }

  void _finish() {
    final store = ClinicScope.of(context);
    if (_diagnosis.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اكتب التشخيص أولاً')));
      return;
    }
    final doctorId = currentAccount(context).doctorId!;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    runGuarded(context, () {
      final e = store.finishVisit(
        doctorId: doctorId,
        patientId: widget.patientId,
        appointmentId: widget.appointmentId,
        complaint: _complaint.text.trim(),
        diagnosis: _diagnosis.text.trim(),
        rxItems: List.of(_items),
        rxNotes: _rxNotes.text.trim(),
        labTests: _labs.toList(),
        labId: _labId ?? store.facilitiesOf(FacilityType.lab).first.id,
        radiologyTests: _rads.toList(),
        radiologyId: _radId ?? store.facilitiesOf(FacilityType.radiology).first.id,
      );
      final rx = store.prescriptionById(e.rxId);
      navigator.pop();
      messenger.showSnackBar(SnackBar(
        content: Text(rx == null ? 'تم حفظ الزيارة' : 'تم حفظ الزيارة والروشتة ${rx.code}، ووصلت للمريض'),
      ));
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final doctorId = currentAccount(context).doctorId!;
    final p = store.patient(widget.patientId);

    if (!store.doctorMayOpen(doctorId, p.id)) {
      return Scaffold(
        appBar: AppBar(),
        body: const Padding(padding: EdgeInsets.all(16), child: EmptyNote('لا يوجد موعد أو موافقة من المريض تسمح بفتح ملفه.')),
      );
    }

    final labs = store.facilitiesOf(FacilityType.lab);
    final rads = store.facilitiesOf(FacilityType.radiology);
    return Scaffold(
      appBar: AppBar(title: Text(p.fullName)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('مسموح بفتح الملف لأن المريض حاجز عندك. كل اطلاع يُسجَّل.', style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 8),
          if (p.allergies.isNotEmpty)
            Card(
              color: const Color(0xFFFCE1DE),
              child: ListTile(
                leading: const Icon(Icons.warning_amber_rounded, color: Color(0xFF9B2C20)),
                title: Text('حساسية: ${p.allergies.join('، ')}', style: const TextStyle(color: Color(0xFF9B2C20), fontWeight: FontWeight.w700)),
              ),
            ),
          PatientSummaryCard(patient: p),
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                icon: const Icon(Icons.history),
                label: const Text('السجل الطبي السابق'),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => MedicalRecordScreen(patientId: p.id))),
              ),
              if (store.vitals.any((v) => v.patientId == p.id))
                TextButton.icon(
                  key: const Key('patient-vitals'),
                  icon: const Icon(Icons.monitor_heart_outlined),
                  label: const Text('قياسات المريض في البيت'),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => VitalsScreen(patientId: p.id))),
                ),
            ],
          ),
          const SectionTitle('الكشف'),
          TextField(key: const Key('complaint'), controller: _complaint, decoration: const InputDecoration(labelText: 'الشكوى')),
          const SizedBox(height: 12),
          TextField(key: const Key('diagnosis'), controller: _diagnosis, decoration: const InputDecoration(labelText: 'التشخيص')),
          SectionTitle(
            'الروشتة',
            trailing: TextButton.icon(key: const Key('add-drug'), onPressed: _addDrug, icon: const Icon(Icons.add), label: const Text('إضافة دواء')),
          ),
          if (_items.isEmpty) const EmptyNote('لم تضف أدوية. اضغط "إضافة دواء".'),
          for (var i = 0; i < _items.length; i++)
            Card(
              child: ListTile(
                title: Text(_items[i].name, textDirection: TextDirection.ltr, textAlign: TextAlign.right),
                subtitle: Text(
                  '${_items[i].dose} · ${_items[i].frequency} · ${_items[i].duration}'
                  '${_items[i].substitutionAllowed ? '' : ' · بدون بديل'}${_items[i].manual ? ' · يدوي' : ''}',
                ),
                trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => _items.removeAt(i))),
              ),
            ),
          if (_items.isNotEmpty) ...[
            const SizedBox(height: 8),
            TextField(controller: _rxNotes, decoration: const InputDecoration(labelText: 'ملاحظات للصيدلي أو المريض (اختياري)')),
          ],
          const SectionTitle('طلب تحاليل'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in labTests)
                FilterChip(label: Text(t), selected: _labs.contains(t), onSelected: (v) => setState(() => v ? _labs.add(t) : _labs.remove(t))),
            ],
          ),
          if (_labs.isNotEmpty) _facilityPicker('المعمل', labs, _labId ?? labs.first.id, (v) => setState(() => _labId = v)),
          const SectionTitle('طلب أشعة'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in radiologyTests)
                FilterChip(label: Text(t), selected: _rads.contains(t), onSelected: (v) => setState(() => v ? _rads.add(t) : _rads.remove(t))),
            ],
          ),
          if (_rads.isNotEmpty) _facilityPicker('مركز الأشعة', rads, _radId ?? rads.first.id, (v) => setState(() => _radId = v)),
          const SizedBox(height: 28),
          SizedBox(
            height: 56,
            child: FilledButton.icon(key: const Key('finish-visit'), onPressed: _finish, icon: const Icon(Icons.check), label: const Text('حفظ الزيارة وإرسال الروشتة')),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _facilityPicker(String label, List<Facility> list, String value, ValueChanged<String?> onChanged) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: DropdownButtonFormField<String>(
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [for (final f in list) DropdownMenuItem(value: f.id, child: Text('${f.name} (${f.city})'))],
        onChanged: onChanged,
      ),
    );
  }
}

/// Simple demo safety check: a penicillin allergy against penicillin-family drugs.
String? allergyClash(List<String> allergies, RxItem item) {
  final ing = item.ingredient.toLowerCase();
  for (final a in allergies) {
    if (a.contains('بنسلين') && (ing.contains('amoxicillin') || ing.contains('ampicillin') || ing.contains('penicillin'))) return a;
    if (ing.isNotEmpty && a.toLowerCase().contains(ing)) return a;
  }
  return null;
}

/// Bottom sheet: find a drug by trade name or active ingredient, or write one by hand.
class DrugEditor extends StatefulWidget {
  const DrugEditor({super.key});

  @override
  State<DrugEditor> createState() => _DrugEditorState();
}

class _DrugEditorState extends State<DrugEditor> {
  final _search = TextEditingController();
  final _dose = TextEditingController(text: 'قرص');
  final _instructions = TextEditingController();
  final _manualName = TextEditingController();
  final _manualIngredient = TextEditingController();
  final _manualStrength = TextEditingController();
  Drug? _drug;
  bool _manual = false;
  String _frequency = frequencies[1];
  String _duration = durations[2];
  bool _substitution = true;
  int _qty = 1;
  String? _error;

  @override
  void dispose() {
    for (final c in [_search, _dose, _instructions, _manualName, _manualIngredient, _manualStrength]) {
      c.dispose();
    }
    super.dispose();
  }

  void _add() {
    if (!_manual && _drug == null) {
      setState(() => _error = 'اختر دواء من القائمة أو اكتبه يدوياً');
      return;
    }
    if (_manual && _manualName.text.trim().isEmpty) {
      setState(() => _error = 'اكتب اسم الدواء');
      return;
    }
    if (_drug?.controlled ?? false) {
      setState(() => _error = 'الأدوية المخدرة والمؤثرات العقلية لا تُكتب إلكترونياً في هذه المرحلة');
      return;
    }
    final d = _drug;
    Navigator.of(context).pop(RxItem(
      drugId: _manual ? null : d!.id,
      name: _manual ? _manualName.text.trim() : d!.title,
      ingredient: _manual ? _manualIngredient.text.trim() : d!.ingredient,
      strength: _manual ? _manualStrength.text.trim() : d!.strength,
      form: _manual ? '' : d!.form,
      dose: _dose.text.trim().isEmpty ? 'حسب الإرشادات' : _dose.text.trim(),
      frequency: _frequency,
      duration: _duration,
      instructions: _instructions.text.trim(),
      substitutionAllowed: _substitution,
      manual: _manual,
      quantity: _qty,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final results = _manual || _drug != null ? const <Drug>[] : store.searchDrugs(_search.text);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(20),
        children: [
          Text('إضافة دواء', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          if (!_manual && _drug == null) ...[
            TextField(
              key: const Key('drug-search'),
              controller: _search,
              autofocus: true,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(hintText: 'اكتب أول حروف الاسم التجاري أو المادة الفعالة', prefixIcon: Icon(Icons.search)),
              onChanged: (_) => setState(() {}),
            ),
            for (final d in results)
              ListTile(
                key: Key('drug-${d.id}'),
                title: Text(d.title, textDirection: TextDirection.ltr, textAlign: TextAlign.right),
                subtitle: Text('${d.ingredient} · ${d.form}${d.controlled ? ' · مخدر/مؤثر عقلي' : ''}', textDirection: TextDirection.ltr, textAlign: TextAlign.right),
                onTap: () => setState(() {
                  _drug = d;
                  _error = null;
                  if (d.form == 'شراب') _dose.text = '5 مل';
                  if (d.form == 'كبسول') _dose.text = 'كبسولة';
                  if (d.form == 'بخاخ') _dose.text = 'بخة';
                }),
              ),
            if (_search.text.isNotEmpty && results.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('مش لاقي الدواء في القاعدة.')),
            TextButton.icon(
              key: const Key('manual-drug'),
              onPressed: () => setState(() => _manual = true),
              icon: const Icon(Icons.edit_note),
              label: const Text('اكتب الدواء يدوياً'),
            ),
          ],
          if (_drug != null)
            Card(
              child: ListTile(
                title: Text(_drug!.title, textDirection: TextDirection.ltr, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${_drug!.ingredient} · ${_drug!.form}', textDirection: TextDirection.ltr, textAlign: TextAlign.right),
                trailing: TextButton(onPressed: () => setState(() => _drug = null), child: const Text('تغيير')),
              ),
            ),
          if (_manual) ...[
            const Text('الدواء هيظهر للصيدلية إنه مكتوب يدوياً وغير موثق في قاعدة الأدوية.'),
            const SizedBox(height: 8),
            TextField(key: const Key('manual-name'), controller: _manualName, decoration: const InputDecoration(labelText: 'اسم الدواء')),
            const SizedBox(height: 8),
            TextField(controller: _manualIngredient, decoration: const InputDecoration(labelText: 'المادة الفعالة (لو معروفة)')),
            const SizedBox(height: 8),
            TextField(controller: _manualStrength, decoration: const InputDecoration(labelText: 'التركيز')),
          ],
          if (_manual || _drug != null) ...[
            const SizedBox(height: 12),
            TextField(controller: _dose, decoration: const InputDecoration(labelText: 'الجرعة')),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _frequency,
              decoration: const InputDecoration(labelText: 'عدد المرات'),
              items: [for (final f in frequencies) DropdownMenuItem(value: f, child: Text(f))],
              onChanged: (v) => setState(() => _frequency = v ?? _frequency),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _duration,
              decoration: const InputDecoration(labelText: 'المدة'),
              items: [for (final d in durations) DropdownMenuItem(value: d, child: Text(d))],
              onChanged: (v) => setState(() => _duration = v ?? _duration),
            ),
            const SizedBox(height: 12),
            TextField(controller: _instructions, decoration: const InputDecoration(labelText: 'تعليمات (مثلاً: بعد الأكل)')),
            const SizedBox(height: 8),
            Row(
              children: [
                const Expanded(child: Text('الكمية (علب)')),
                IconButton(onPressed: _qty > 1 ? () => setState(() => _qty--) : null, icon: const Icon(Icons.remove_circle_outline)),
                Text('$_qty', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                IconButton(onPressed: _qty < 12 ? () => setState(() => _qty++) : null, icon: const Icon(Icons.add_circle_outline)),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _substitution,
              title: const Text('مسموح بالبديل'),
              subtitle: Text(_substitution ? 'الصيدلي يقدر يصرف بديل بنفس المادة والتركيز' : 'الصيدلي يصرف هذا الدواء بالاسم فقط'),
              onChanged: (v) => setState(() => _substitution = v),
            ),
          ],
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          if (_manual || _drug != null) ...[
            const SizedBox(height: 12),
            SizedBox(height: 52, child: FilledButton(key: const Key('add-drug-confirm'), onPressed: _add, child: const Text('إضافة للروشتة'))),
          ],
        ],
      ),
    );
  }
}
