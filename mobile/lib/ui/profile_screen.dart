import 'package:flutter/material.dart';

import '../data/models.dart';
import 'common.dart';

/// First step after signing up: the patient's own medical profile.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _name = TextEditingController();
  DateTime? _birthDate;
  String? _gender;
  int? _governorateId;
  List<Governorate> _governorates = const [];
  bool _busy = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_governorates.isEmpty) _loadGovernorates();
  }

  Future<void> _loadGovernorates() async {
    try {
      final list = await SessionScope.of(context).api.governorates();
      if (mounted) setState(() => _governorates = list);
    } on ApiException {
      // The governorate is optional; the form still works without the list.
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  static String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(now.year - 30),
      firstDate: DateTime(now.year - 120),
      lastDate: now,
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      helpText: 'تاريخ الميلاد',
    );
    if (picked != null) setState(() => _birthDate = picked);
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    String? problem;
    if (name.split(RegExp(r'\s+')).length < 2 || name.length < 5) {
      problem = 'اكتب الاسم كاملاً (اسمين على الأقل)';
    } else if (_birthDate == null) {
      problem = 'اختر تاريخ الميلاد';
    } else if (_gender == null) {
      problem = 'اختر النوع';
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await SessionScope.of(context).createProfile(
        NewProfile(fullName: name, birthDate: _iso(_birthDate!), gender: _gender!, governorateId: _governorateId),
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = SessionScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('ملفك الطبي'),
        actions: [
          IconButton(tooltip: 'تسجيل الخروج', icon: const Icon(Icons.logout), onPressed: session.logout),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'خطوة واحدة: بياناتك الأساسية. هتاخد رقم طبي ثابت يفضل معاك في أي مكان.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 24),
            TextField(
              key: const Key('name-field'),
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'الاسم كاملاً', prefixIcon: Icon(Icons.person_outline)),
            ),
            const SizedBox(height: 16),
            InkWell(
              key: const Key('birth-date'),
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(12),
              child: InputDecorator(
                decoration: const InputDecoration(labelText: 'تاريخ الميلاد', prefixIcon: Icon(Icons.cake_outlined)),
                child: Text(
                  _birthDate == null ? 'اضغط للاختيار' : '${_birthDate!.day}/${_birthDate!.month}/${_birthDate!.year}',
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('النوع', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              key: const Key('gender'),
              emptySelectionAllowed: true,
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'male', label: Text('ذكر'), icon: Icon(Icons.male)),
                ButtonSegment(value: 'female', label: Text('أنثى'), icon: Icon(Icons.female)),
              ],
              selected: {if (_gender != null) _gender!},
              onSelectionChanged: (s) => setState(() => _gender = s.isEmpty ? null : s.first),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              key: const Key('governorate'),
              initialValue: _governorateId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'المحافظة (اختياري)', prefixIcon: Icon(Icons.place_outlined)),
              items: [for (final g in _governorates) DropdownMenuItem(value: g.id, child: Text(g.nameAr))],
              onChanged: (v) => setState(() => _governorateId = v),
            ),
            ErrorText(_error),
            const SizedBox(height: 28),
            BusyButton(key: const Key('save-profile'), label: 'حفظ', busy: _busy, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}
