import 'package:flutter/material.dart';

import '../../clinic/models.dart';
import '../kit.dart';
import 'more.dart';
import 'service_booking.dart';

class FindDoctorScreen extends StatefulWidget {
  const FindDoctorScreen({super.key, this.initialQuery});
  final String? initialQuery;

  @override
  State<FindDoctorScreen> createState() => _FindDoctorScreenState();
}

class _FindDoctorScreenState extends State<FindDoctorScreen> {
  final _q = TextEditingController();
  SearchIntent? _intent;
  String? _specialty;
  String? _city;
  String _sort = 'rating';
  bool _favOnly = false;

  /// null: doctors; otherwise labs or radiology centers.
  OrderType? _service;

  @override
  void initState() {
    super.initState();
    if (widget.initialQuery != null) {
      _q.text = widget.initialQuery!;
      WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
    }
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _ask() {
    final i = ClinicScope.of(context).understand(_q.text);
    setState(() {
      _intent = i;
      _service = i.service;
      _specialty = i.specialty;
      _city = i.city;
      _sort = i.sort;
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final theme = Theme.of(context);
    final intent = SearchIntent(
      specialty: _specialty,
      city: _city,
      sort: _sort,
      type: _intent?.type ?? VisitType.clinic,
      gender: _intent?.gender,
    );
    final favs = currentAccount(context).favoriteDoctors;
    final doctors = store.searchByIntent(intent).where((d) => !_favOnly || favs.contains(d.id)).toList();
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(title: const Text('حجز موعد')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<int>(
            key: const Key('book-kind'),
            segments: const [
              ButtonSegment(value: 0, label: Text('دكاترة'), icon: Icon(Icons.medical_services_outlined)),
              ButtonSegment(value: 1, label: Text('تحاليل'), icon: Icon(Icons.science_outlined)),
              ButtonSegment(value: 2, label: Text('أشعة'), icon: Icon(Icons.monitor_heart_outlined)),
            ],
            selected: {_service == null ? 0 : (_service == OrderType.lab ? 1 : 2)},
            onSelectionChanged: (v) => setState(() => _service = switch (v.first) { 1 => OrderType.lab, 2 => OrderType.radiology, _ => null }),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('smart-search'),
            controller: _q,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _ask(),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.auto_awesome),
              hintText: 'اكتب اللي محتاجه: دكتور باطنة أقرب موعد',
              suffixIcon: IconButton(key: const Key('smart-go'), icon: const Icon(Icons.search), onPressed: _ask),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final ex in const ['دكتور باطنة أقرب موعد', 'ابني عنده سخونية', 'تحليل سكر من البيت', 'سونار في طنطا'])
                ActionChip(
                  label: Text(ex, style: const TextStyle(fontSize: 12)),
                  onPressed: () {
                    _q.text = ex;
                    _ask();
                  },
                ),
            ],
          ),
          if (_intent != null) ...[
            const SizedBox(height: 12),
            Card(
              key: const Key('understood'),
              color: theme.colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('فهمت إنك عايز:', style: theme.textTheme.titleSmall),
                    const SizedBox(height: 4),
                    Wrap(spacing: 6, runSpacing: 6, children: [for (final u in _intent!.understood) StatusChip(u, tone: Tone.info)]),
                    if (_intent!.specialty == null && _intent!.service == null)
                      const Padding(padding: EdgeInsets.only(top: 6), child: Text('ما عرفتش التخصص. اختاره من تحت.')),
                    if (_intent!.fromSymptom)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text('ده اقتراح للتخصص المناسب بناءً على كلامك، مش تشخيص. الطبيب هو اللي يحدد.', style: theme.textTheme.bodySmall),
                      ),
                    if (_intent!.service != null) ...[
                      const SizedBox(height: 8),
                      Builder(builder: (context) {
                        final svc = _intent!.service!;
                        final all = store.facilitiesOf(svc == OrderType.lab ? FacilityType.lab : FacilityType.radiology);
                        final home = _intent!.type == VisitType.home && svc == OrderType.lab;
                        final pick = all.where((f) => (_intent!.city == null || f.city == _intent!.city) && (!home || f.homeCollection)).toList();
                        if (pick.isEmpty) return const Text('مفيش مكان بالمواصفات دي. شوف القائمة تحت.');
                        return FilledButton.icon(
                          key: const Key('book-best-center'),
                          icon: const Icon(Icons.bolt),
                          label: Text('احجز في ${pick.first.name}${home ? ' (سحب من البيت)' : ''}'),
                          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                            builder: (_) => BookFacilityScreen(initialType: svc, initialFacilityId: pick.first.id, initialHome: home),
                          )),
                        );
                      }),
                    ],
                    if (_intent!.service == null && doctors.isNotEmpty && store.nextFree(doctors.first.id, now) != null && _intent!.type == VisitType.clinic) ...[
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        key: const Key('book-best'),
                        icon: const Icon(Icons.bolt),
                        label: Text('احجز ${doctors.first.name} ${fmtDayTime(store.nextFree(doctors.first.id, now)!)}'),
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                          builder: (_) => DoctorBookingScreen(doctorId: doctors.first.id, preselect: store.nextFree(doctors.first.id, now)),
                        )),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
          if (_service != null) ..._facilities(context, _service!),
          if (_service == null) ...[
          const SectionTitle('التخصص'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilterChip(
                key: const Key('fav-only'),
                avatar: const Icon(Icons.favorite, size: 16),
                label: const Text('المفضلين'),
                selected: _favOnly,
                onSelected: (v) => setState(() => _favOnly = v),
              ),
              ChoiceChip(label: const Text('الكل'), selected: _specialty == null, onSelected: (_) => setState(() => _specialty = null)),
              for (final x in store.specialties)
                ChoiceChip(label: Text(x), selected: _specialty == x, onSelected: (_) => setState(() => _specialty = x)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String?>(
                  initialValue: _city,
                  key: ValueKey('city-$_city'),
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'المدينة', isDense: true),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('كل المدن')),
                    for (final c in store.cities) DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (v) => setState(() => _city = v),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _sort,
                  key: ValueKey('sort-$_sort'),
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'الترتيب', isDense: true),
                  items: const [
                    DropdownMenuItem(value: 'rating', child: Text('الأعلى تقييماً')),
                    DropdownMenuItem(value: 'soonest', child: Text('أقرب موعد')),
                    DropdownMenuItem(value: 'fee', child: Text('الأرخص')),
                  ],
                  onChanged: (v) => setState(() => _sort = v ?? 'rating'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (doctors.isEmpty) const EmptyNote('مفيش دكاترة بالمواصفات دي. جرّب تشيل فلتر.'),
          for (final d in doctors) _DoctorCard(doctor: d),
          ],
          const SizedBox(height: 8),
          Text('الأطباء والعيادات هنا وهمية للتجربة.', style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// Labs or radiology centers, as the patient chooses one to book.
List<Widget> _facilities(BuildContext context, OrderType type) {
  final store = ClinicScope.of(context);
  final list = store.facilitiesOf(type == OrderType.lab ? FacilityType.lab : FacilityType.radiology);
  return [
    SectionTitle(type == OrderType.lab ? 'معامل التحاليل' : 'مراكز الأشعة'),
    if (type == OrderType.lab)
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text('معاك طلب تحاليل من الدكتور؟ هتلاقيه في «التحاليل والأشعة» وتقدر تحجزله موعد من هناك.', style: Theme.of(context).textTheme.bodySmall),
      ),
    for (final f in list)
      Builder(builder: (context) {
        final next = store.facilityNextFree(f.id);
        final from = f.prices.isEmpty ? null : f.prices.values.reduce((a, b) => a < b ? a : b);
        return Card(
          child: InkWell(
            key: Key('center-${f.id}'),
            borderRadius: BorderRadius.circular(12),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => BookFacilityScreen(initialType: type, initialFacilityId: f.id),
            )),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(radius: 24, child: Icon(type == OrderType.lab ? Icons.science_outlined : Icons.monitor_heart_outlined)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(f.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        Text('${f.city} · ${f.address}', style: const TextStyle(fontSize: 13)),
                        Text('من ${fmtTime(DateTime(2000, 1, 1, f.openHour))} لـ ${fmtTime(DateTime(2000, 1, 1, f.closeHour))}${from == null ? '' : ' · الأسعار من $from ج'}',
                            style: const TextStyle(fontSize: 13)),
                        const SizedBox(height: 4),
                        Wrap(spacing: 6, runSpacing: 4, children: [
                          if (next != null) StatusChip('أقرب موعد ${fmtDayTime(next)}', tone: Tone.good),
                          if (f.homeCollection) const StatusChip('سحب من البيت'),
                          if (f.packages.isNotEmpty) StatusChip('${f.packages.length} باقات'),
                        ]),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_left),
                ],
              ),
            ),
          ),
        );
      }),
    const SizedBox(height: 8),
    Text('الدفع في المكان، والتطبيق لا يأخذ أي فلوس.', style: Theme.of(context).textTheme.bodySmall),
  ];
}

class _DoctorCard extends StatelessWidget {
  const _DoctorCard({required this.doctor});
  final Doctor doctor;

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final d = doctor;
    final r = store.ratingOf(d.id);
    final next = store.nextFree(d.id, DateTime.now());
    return Card(
      child: InkWell(
        key: Key('doctor-${d.id}'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DoctorBookingScreen(doctorId: d.id))),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: const Color(0xFFD5EEF0),
                child: Icon(d.gender == 'female' ? Icons.face_3_outlined : Icons.face_outlined, color: const Color(0xFF0B6E77)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(d.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    Text(d.specialty),
                    Row(children: [
                      Stars(r.avg, size: 16),
                      const SizedBox(width: 4),
                      Flexible(child: Text(r.count == 0 ? 'لا توجد تقييمات' : '${r.avg.toStringAsFixed(1)} (${r.count} تقييم)', style: const TextStyle(fontSize: 12))),
                    ]),
                    Text('${d.city} · ${d.clinic} · الكشف ${d.fee} جنيه', style: const TextStyle(fontSize: 13)),
                    Wrap(spacing: 6, runSpacing: 4, children: [
                      if (next != null) StatusChip('أقرب موعد ${fmtDayTime(next)}', tone: Tone.good),
                      if (d.homeFee != null) const StatusChip('كشف منزلي'),
                      if (d.phoneFee != null) const StatusChip('استشارة تليفونية'),
                    ]),
                  ],
                ),
              ),
              IconButton(
                key: Key('fav-${d.id}'),
                tooltip: 'المفضلة',
                icon: Icon(currentAccount(context).favoriteDoctors.contains(d.id) ? Icons.favorite : Icons.favorite_border, color: const Color(0xFFC0392B)),
                onPressed: () => store.toggleFavorite(currentAccount(context).phone, d.id),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DoctorBookingScreen extends StatefulWidget {
  const DoctorBookingScreen({super.key, required this.doctorId, this.preselect, this.type, this.rescheduleId});
  final String doctorId;

  /// When set, confirming moves this appointment to the new slot.
  final String? rescheduleId;
  final DateTime? preselect;
  final VisitType? type;

  @override
  State<DoctorBookingScreen> createState() => _DoctorBookingScreenState();
}

class _DoctorBookingScreenState extends State<DoctorBookingScreen> {
  late DateTime? _slot = widget.preselect;
  late DateTime? _day = widget.preselect == null ? null : DateTime(widget.preselect!.year, widget.preselect!.month, widget.preselect!.day);
  late VisitType _type = widget.type ?? VisitType.clinic;
  final _address = TextEditingController();

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  List<DateTime> _days() {
    final n = DateTime.now();
    return List.generate(14, (i) => DateTime(n.year, n.month, n.day + i));
  }

  DateTime _dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

  void _confirm(DateTime at) {
    final store = ClinicScope.of(context);
    final d = store.doctor(widget.doctorId);
    final patientId = activePatientId(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      if (widget.rescheduleId != null) {
        store.reschedule(widget.rescheduleId!, at);
      } else {
        store.book(patientId, d.id, at, type: _type, address: _address.text);
      }
      navigator.popUntil((r) => r.isFirst);
      messenger.showSnackBar(SnackBar(content: Text('${widget.rescheduleId != null ? 'اتغيّر موعدك إلى' : 'تم حجز ${_type.label}'} ${fmtDayTime(at)} مع ${d.name}')));
    } on StateError catch (e) {
      if (!e.message.contains('اتحجز')) {
        messenger.showSnackBar(SnackBar(content: Text(e.message), backgroundColor: Theme.of(context).colorScheme.error));
        return;
      }
      final next = store.nextFree(d.id, at);
      setState(() => _slot = null);
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('الموعد اتحجز'),
          content: Text(next == null ? '${e.message}\nلا توجد مواعيد متاحة قريباً.' : '${e.message}\nأقرب موعد متاح: ${fmtDayTime(next)}'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('اختار موعد تاني')),
            if (next != null)
              FilledButton(
                key: const Key('book-suggested'),
                onPressed: () {
                  Navigator.pop(ctx);
                  _confirm(next);
                },
                child: const Text('احجزه'),
              ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final d = store.doctor(widget.doctorId);
    final days = _days();
    final day = _day ?? days.firstWhere((x) => store.freeSlots(d.id, x).isNotEmpty, orElse: () => days.first);
    final view = store.slotsView(d.id, day);
    final working = d.workDays.contains(day.weekday);
    final freeCount = view.where((v) => v.free).length;
    final next = (!working || freeCount == 0) ? store.nextFree(d.id, DateTime(day.year, day.month, day.day + 1)) : null;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(widget.rescheduleId != null ? 'تغيير الموعد' : d.name)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InfoRow('التخصص', d.specialty),
                  InfoRow('العيادة', d.clinic),
                  InfoRow('العنوان', '${d.address} (${d.governorate})'),
                  InfoRow('سعر الكشف', '${d.fee} جنيه، يُدفع في العيادة'),
                  if (d.bio.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(d.bio)),
                  const SizedBox(height: 8),
                  Row(children: [
                    Stars(store.ratingOf(d.id).avg),
                    const SizedBox(width: 6),
                    Expanded(child: Text(store.ratingOf(d.id).count == 0 ? 'لا توجد تقييمات بعد' : '${store.ratingOf(d.id).avg.toStringAsFixed(1)} من 5 · ${store.ratingOf(d.id).count} تقييم')),
                  ]),
                ],
              ),
            ),
          ),
          if (d.homeFee != null || d.phoneFee != null) ...[
            const SectionTitle('نوع الكشف'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in VisitType.values)
                  if (t == VisitType.clinic || (t == VisitType.home && d.homeFee != null) || (t == VisitType.phone && d.phoneFee != null))
                    ChoiceChip(
                      key: Key('type-${t.name}'),
                      label: Text('${t.label} · ${d.feeFor(t)} ج'),
                      selected: _type == t,
                      onSelected: (_) => setState(() => _type = t),
                    ),
              ],
            ),
            if (_type == VisitType.home)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextField(key: const Key('visit-address'), controller: _address, decoration: const InputDecoration(labelText: 'عنوان الكشف المنزلي')),
              ),
            if (_type == VisitType.phone)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('الطبيب هيتصل بيك على رقمك في الموعد. مكالمات الفيديو في مرحلة لاحقة.', style: theme.textTheme.bodySmall),
              ),
          ],
          const SectionTitle('اختر اليوم'),
          SizedBox(
            height: 64,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final x in days)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      label: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(fmtDay(x)),
                          Text(
                            !d.workDays.contains(x.weekday)
                                ? 'مغلق'
                                : store.freeSlots(d.id, x).isEmpty
                                    ? 'كامل العدد'
                                    : '${store.freeSlots(d.id, x).length} متاح',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ],
                      ),
                      selected: x == day,
                      onSelected: (_) => setState(() {
                        _day = x;
                        _slot = null;
                      }),
                    ),
                  ),
              ],
            ),
          ),
          SectionTitle('المواعيد – ${fmtDay(day)}'),
          if (!working)
            const EmptyNote('العيادة مغلقة في هذا اليوم.')
          else if (view.isEmpty)
            const EmptyNote('انتهت مواعيد هذا اليوم.')
          else if (freeCount == 0)
            const EmptyNote('كل مواعيد هذا اليوم محجوزة.'),
          if (next != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: FilledButton.tonal(
                key: const Key('nearest-slot'),
                onPressed: () => setState(() {
                  _day = _dayOf(next);
                  _slot = next;
                }),
                child: Text('أقرب موعد متاح: ${fmtDayTime(next)}'),
              ),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final v in view)
                ChoiceChip(
                  key: Key('slot-${v.at.hour}-${v.at.minute}'),
                  label: Text(
                    v.free ? fmtTime(v.at) : '${fmtTime(v.at)} · محجوز',
                    style: v.free ? null : TextStyle(decoration: TextDecoration.lineThrough, color: theme.disabledColor),
                  ),
                  selected: v.at == _slot,
                  onSelected: v.free ? (_) => setState(() => _slot = v.at) : null,
                ),
            ],
          ),
          if (view.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('المواعيد المشطوبة محجوزة لمرضى آخرين.', style: theme.textTheme.bodySmall)),
          const SizedBox(height: 24),
          SizedBox(
            height: 56,
            child: FilledButton(
              key: const Key('confirm-booking'),
              onPressed: _slot == null ? null : () => _confirm(_slot!),
              child: Text(_slot == null ? 'اختر موعداً' : 'تأكيد الحجز ${fmtDayTime(_slot!)}'),
            ),
          ),
          if (!store.onWaitlist(activePatientId(context), d.id))
            TextButton.icon(
              key: const Key('waitlist'),
              icon: const Icon(Icons.notifications_active_outlined),
              label: const Text('المواعيد بعيدة؟ بلّغني لو فضي موعد أقرب'),
              onPressed: () => runGuarded(context, () {
                final soonest = store.nextFree(d.id, DateTime.now()) ?? DateTime.now().add(const Duration(days: 14));
                store.joinWaitlist(activePatientId(context), d.id, _slot ?? soonest);
              }, success: 'هنبلغك أول ما يفضى موعد أقرب'),
            )
          else
            const Padding(padding: EdgeInsets.all(8), child: Text('إنت في قائمة الانتظار وهنبلغك لو فضي موعد أقرب.')),
          if (store.reviewsOf(d.id).isNotEmpty) ...[
            const SectionTitle('آراء المرضى'),
            for (final r in store.reviewsOf(d.id).take(5))
              ListTile(
                dense: true,
                title: Stars(r.stars.toDouble(), size: 14),
                subtitle: Text(r.text.isEmpty ? 'بدون تعليق' : r.text),
              ),
            Text('التقييمات من مرضى زاروا الطبيب فعلاً عن طريق المنصة.', style: theme.textTheme.bodySmall),
          ],
          if (_slot != null)
            TextButton(
              key: const Key('simulate-taken'),
              onPressed: () {
                final other = store.patients.values.firstWhere((p) => p.id != activePatientId(context));
                store.book(other.id, d.id, _slot!);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('محاكاة: مريض تاني حجز الموعد ده. اضغط تأكيد الحجز وشوف اللي هيحصل')));
              },
              child: const Text('للتجربة: خلّي مريض تاني يحجز الموعد ده قبلك'),
            ),
        ],
      ),
    );
  }
}

class MyAppointmentsScreen extends StatelessWidget {
  const MyAppointmentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final patientId = activePatientId(context);
    final all = store.appointmentsOfPatient(patientId).reversed.toList();
    return Scaffold(
      appBar: AppBar(title: const Text('مواعيدي')),
      body: all.isEmpty
          ? const Padding(padding: EdgeInsets.all(16), child: EmptyNote('لا توجد مواعيد بعد.'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final a in all)
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          title: Text(store.doctor(a.doctorId).name),
                          subtitle: Text('${a.type.label} · ${fmtDayTime(a.start)}\n${a.type == VisitType.home ? a.address : store.doctor(a.doctorId).clinic}'),
                          isThreeLine: true,
                          trailing: switch (a.status) {
                            ApptStatus.done => const StatusChip('تمت', tone: Tone.good),
                            ApptStatus.cancelled => const StatusChip('ملغي', tone: Tone.bad),
                            ApptStatus.booked => TextButton(
                                onPressed: () => runGuarded(context, () => store.cancelAppointment(a.id), success: 'تم إلغاء الموعد'),
                                child: const Text('إلغاء'),
                              ),
                          },
                        ),
                        if (store.queueOf(a.id) != null) QueueBanner(appointmentId: a.id),
                        if (a.status == ApptStatus.booked)
                          OverflowBar(
                            alignment: MainAxisAlignment.end,
                            children: [
                              TextButton.icon(
                                key: Key('reschedule-${a.id}'),
                                icon: const Icon(Icons.edit_calendar_outlined),
                                label: const Text('تغيير الموعد'),
                                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                                  builder: (_) => DoctorBookingScreen(doctorId: a.doctorId, type: a.type, rescheduleId: a.id),
                                )),
                              ),
                            ],
                          ),
                        if (a.status == ApptStatus.done && store.mayMessageDoctor(a.patientId, a.doctorId))
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: TextButton.icon(
                              key: Key('ask-${a.id}'),
                              icon: const Icon(Icons.chat_outlined),
                              label: const Text('اسأل الدكتور'),
                              onPressed: () => openChat(context, patientId: a.patientId, doctorId: a.doctorId),
                            ),
                          ),
                        if (a.status != ApptStatus.booked)
                          OverflowBar(
                            alignment: MainAxisAlignment.end,
                            children: [
                              if (a.status == ApptStatus.done && !store.reviewed(a.id))
                                TextButton.icon(
                                  key: Key('rate-${a.id}'),
                                  icon: const Icon(Icons.star_outline),
                                  label: const Text('قيّم الزيارة'),
                                  onPressed: () => showDialog<void>(context: context, builder: (_) => ReviewDialog(appointmentId: a.id)),
                                ),
                              TextButton.icon(
                                key: Key('rebook-${a.id}'),
                                icon: const Icon(Icons.replay),
                                label: const Text('احجز تاني'),
                                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DoctorBookingScreen(doctorId: a.doctorId, type: a.type))),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

/// Live place in today's clinic queue, so the patient leaves home on time.
class QueueBanner extends StatelessWidget {
  const QueueBanner({super.key, required this.appointmentId});
  final String appointmentId;

  @override
  Widget build(BuildContext context) {
    final q = ClinicScope.of(context).queueOf(appointmentId);
    if (q == null) return const SizedBox.shrink();
    final text = q.ahead == 0
        ? 'إنت الدور الجاي. اتفضل على العيادة.'
        : 'قدامك ${q.ahead} ${q.ahead == 1 ? 'مريض' : 'مرضى'} · الانتظار حوالي ${q.waitMinutes} دقيقة';
    return Container(
      key: const Key('queue-banner'),
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0xFFDDEFF1), borderRadius: BorderRadius.circular(10)),
      child: Row(children: [
        const Icon(Icons.groups_2_outlined, color: Color(0xFF0B5D64)),
        const SizedBox(width: 8),
        Expanded(child: Text('دورك النهارده: $text${q.started ? '' : ' (العيادة لسه ما بدأتش)'}')),
      ]),
    );
  }
}

class ReviewDialog extends StatefulWidget {
  const ReviewDialog({super.key, required this.appointmentId});
  final String appointmentId;

  @override
  State<ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<ReviewDialog> {
  int _stars = 0;
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    return AlertDialog(
      title: const Text('قيّم زيارتك'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stars(_stars.toDouble(), size: 34, onTap: (v) => setState(() => _stars = v)),
          const SizedBox(height: 12),
          TextField(key: const Key('review-text'), controller: _text, maxLines: 3, decoration: const InputDecoration(hintText: 'رأيك في الزيارة (اختياري)')),
          const SizedBox(height: 8),
          Text('تقييمك بيظهر من غير اسمك.', style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
        FilledButton(
          key: const Key('send-review'),
          onPressed: _stars == 0
              ? null
              : () => runGuarded(context, () {
                    store.addReview(widget.appointmentId, activePatientId(context), _stars, _text.text);
                    Navigator.pop(context);
                  }, success: 'شكراً على تقييمك'),
          child: const Text('إرسال'),
        ),
      ],
    );
  }
}
