import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../clinic/models.dart';
import '../common.dart';
import '../kit.dart';

/// Picks a photo from the camera or the gallery, made small enough to send.
Future<Uint8List?> pickPhoto(BuildContext context) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Wrap(children: [
        ListTile(leading: const Icon(Icons.photo_camera_outlined), title: const Text('صوّر بالكاميرا'), onTap: () => Navigator.pop(ctx, ImageSource.camera)),
        ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('اختار من الصور'), onTap: () => Navigator.pop(ctx, ImageSource.gallery)),
      ]),
    ),
  );
  if (source == null) return null;
  try {
    final f = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 80);
    return f == null ? null : await f.readAsBytes();
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('مقدرناش نفتح الكاميرا أو الصور. جرّب تاني.')));
    }
    return null;
  }
}

// -------------------------------------------------------------- messages

class MessagesScreen extends StatelessWidget {
  const MessagesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final list = store.threadsOfPatient(activePatientId(context));
    return Scaffold(
      appBar: AppBar(title: const Text('رسائلي')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('تقدر تسأل الدكتور لحد 14 يوم بعد الكشف، وتكلم الصيدلية عن طلبك. للطوارئ اتصل 123.', style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 8),
          if (list.isEmpty) const EmptyNote('مفيش رسائل. من «مواعيدي» دوس «اسأل الدكتور» بعد الكشف.'),
          for (final t in list)
            Card(
              child: ListTile(
                key: Key('thread-${t.id}'),
                leading: Icon(t.doctorId != null ? Icons.medical_services_outlined : Icons.local_pharmacy_outlined),
                title: Text(t.doctorId != null ? store.doctor(t.doctorId!).name : store.facility(t.facilityId!).name),
                subtitle: Text(t.messages.last.text, maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: Text(fmtDay(t.lastAt), style: Theme.of(context).textTheme.bodySmall),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ChatScreen(threadId: t.id, asPatient: true))),
              ),
            ),
        ],
      ),
    );
  }
}

/// One conversation. The same screen serves the patient and the doctor or pharmacist.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.threadId, required this.asPatient});
  final String threadId;
  final bool asPatient;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final t = store.threads.firstWhere((x) => x.id == widget.threadId);
    final other = widget.asPatient
        ? (t.doctorId != null ? store.doctor(t.doctorId!).name : store.facility(t.facilityId!).name)
        : store.patient(t.patientId).fullName;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(other)),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                if (t.messages.isEmpty) const EmptyNote('اكتب سؤالك. الرد بيوصلك إشعار.'),
                for (final m in t.messages)
                  Align(
                    alignment: m.fromPatient == widget.asPatient ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 300),
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: m.fromPatient == widget.asPatient ? scheme.primaryContainer : scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(m.text),
                          const SizedBox(height: 4),
                          Text(fmtDayTime(m.at), style: Theme.of(context).textTheme.bodySmall),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('chat-field'),
                      controller: _text,
                      minLines: 1,
                      maxLines: 4,
                      decoration: const InputDecoration(hintText: 'اكتب رسالتك'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    key: const Key('chat-send'),
                    icon: const Icon(Icons.send),
                    onPressed: () => runGuarded(context, () {
                      store.sendMessage(t.id, _text.text, fromPatient: widget.asPatient);
                      _text.clear();
                    }),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Opens (or starts) the conversation and shows it.
void openChat(BuildContext context, {required String patientId, String? doctorId, String? facilityId, bool asPatient = true}) {
  final store = ClinicScope.of(context);
  final t = store.threadWith(patientId, doctorId: doctorId, facilityId: facilityId);
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ChatScreen(threadId: t.id, asPatient: asPatient)));
}

// ------------------------------------------------- photo of a paper prescription

class PhotoToPharmacyScreen extends StatefulWidget {
  const PhotoToPharmacyScreen({super.key});

  @override
  State<PhotoToPharmacyScreen> createState() => _PhotoToPharmacyScreenState();
}

class _PhotoToPharmacyScreenState extends State<PhotoToPharmacyScreen> {
  Uint8List? _photo;
  String? _pharmacy;
  bool _delivery = false;
  final _address = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    _address.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final pid = activePatientId(context);
    final mine = store.pharmacyOrdersOfPatient(pid);
    return Scaffold(
      appBar: AppBar(title: const Text('روشتة ورقية؟ ابعت صورتها')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('الصيدلية تجهّز الطلب وتراجعه مع أصل الروشتة عند الاستلام. الدفع للصيدلية.', style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 12),
          if (_photo != null)
            ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(_photo!, height: 220, fit: BoxFit.cover)),
          OutlinedButton.icon(
            key: const Key('pick-photo'),
            icon: const Icon(Icons.add_a_photo_outlined),
            label: Text(_photo == null ? 'صوّر الروشتة' : 'غيّر الصورة'),
            onPressed: () async {
              final p = await pickPhoto(context);
              if (p != null) setState(() => _photo = p);
            },
          ),
          const SectionTitle('الصيدلية'),
          for (final f in store.facilitiesOf(FacilityType.pharmacy))
            Card(
              child: RadioListTile<String>(
                value: f.id,
                groupValue: _pharmacy,
                onChanged: (v) => setState(() => _pharmacy = v),
                title: Text(f.name),
                subtitle: Text('${f.city} · ${f.address}'),
              ),
            ),
          SwitchListTile(value: _delivery, onChanged: (v) => setState(() => _delivery = v), title: const Text('توصيل للبيت')),
          if (_delivery) TextField(controller: _address, decoration: const InputDecoration(labelText: 'العنوان')),
          const SizedBox(height: 8),
          TextField(controller: _note, decoration: const InputDecoration(labelText: 'ملاحظة للصيدلي (اختياري)')),
          const SizedBox(height: 16),
          BusyButton(
            label: 'ابعت للصيدلية',
            busy: false,
            onPressed: _photo == null || _pharmacy == null
                ? null
                : () => runGuarded(context, () {
                      store.sendPhotoToPharmacy(pid, _pharmacy!, _photo!, delivery: _delivery, address: _address.text, note: _note.text);
                      setState(() => _photo = null);
                    }, success: 'وصلت الصورة للصيدلية'),
          ),
          if (mine.isNotEmpty) ...[
            const SectionTitle('طلباتي من الصيدليات'),
            for (final o in mine)
              Card(
                child: ListTile(
                  leading: Icon(o.photo != null ? Icons.image_outlined : Icons.receipt_long_outlined),
                  title: Text(store.facility(o.pharmacyId).name),
                  subtitle: Text('${o.photo != null ? 'صورة روشتة' : 'روشتة إلكترونية'} · ${fmtDayTime(o.at)}'),
                  trailing: StatusChip(o.status.label, tone: o.status == PharmacyOrderStatus.unavailable ? Tone.bad : Tone.info),
                  onTap: () => openChat(context, patientId: pid, facilityId: o.pharmacyId),
                ),
              ),
            Text('دوس على الطلب علشان تكلم الصيدلية.', style: Theme.of(context).textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ share code

class ShareCodeScreen extends StatefulWidget {
  const ShareCodeScreen({super.key});

  @override
  State<ShareCodeScreen> createState() => _ShareCodeScreenState();
}

class _ShareCodeScreenState extends State<ShareCodeScreen> {
  ShareCode? _code;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('افتح ملفك لدكتور')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('رايح لدكتور مش على المنصة أو من غير حجز؟ اديله الكود ده. يقدر يفتح ملفك مرة واحدة، لمدة يوم.', style: theme.textTheme.bodyMedium),
          const SizedBox(height: 16),
          if (_code != null)
            Card(
              color: theme.colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(children: [
                  Text(_code!.code, key: const Key('share-code'), textDirection: TextDirection.ltr, style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 8)),
                  const SizedBox(height: 8),
                  Text('صالح لحد ${fmtDayTime(_code!.expiresAt)}'),
                ]),
              ),
            ),
          const SizedBox(height: 12),
          BusyButton(
            label: _code == null ? 'اعمل كود' : 'اعمل كود جديد',
            busy: false,
            onPressed: () => setState(() => _code = ClinicScope.of(context).createShareCode(activePatientId(context))),
          ),
          const SizedBox(height: 8),
          Text('هتشوف في «الخصوصية» مين فتح ملفك بالكود.', style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------- vaccinations

class VaccinationsScreen extends StatelessWidget {
  const VaccinationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final pid = activePatientId(context);
    final list = store.vaccinationsOf(pid);
    return Scaffold(
      appBar: AppBar(title: const Text('سجل التطعيمات')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add-vaccine'),
        icon: const Icon(Icons.vaccines_outlined),
        label: const Text('أضف تطعيم'),
        onPressed: () => showDialog<void>(context: context, builder: (_) => _AddVaccineDialog(patientId: pid)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          Text('سجّل التطعيمات اللي خدتها أو خدها أولادك، علشان تبقى معاك ومع الدكتور. مواعيد التطعيمات الإجبارية بتحددها وحدة الصحة.',
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 8),
          if (list.isEmpty) const EmptyNote('مفيش تطعيمات متسجلة.'),
          for (final v in list)
            Card(child: ListTile(leading: const Icon(Icons.vaccines_outlined), title: Text(v.name), subtitle: Text('${fmtDate(v.date)}${v.place.isEmpty ? '' : ' · ${v.place}'}'))),
        ],
      ),
    );
  }
}

class _AddVaccineDialog extends StatefulWidget {
  const _AddVaccineDialog({required this.patientId});
  final String patientId;

  @override
  State<_AddVaccineDialog> createState() => _AddVaccineDialogState();
}

class _AddVaccineDialogState extends State<_AddVaccineDialog> {
  final _name = TextEditingController();
  final _place = TextEditingController();
  DateTime _date = DateTime.now();

  @override
  void dispose() {
    _name.dispose();
    _place.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('تطعيم'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(key: const Key('vaccine-name'), controller: _name, decoration: const InputDecoration(labelText: 'اسم التطعيم')),
          TextField(controller: _place, decoration: const InputDecoration(labelText: 'المكان (اختياري)')),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () async {
              final d = await showDatePicker(context: context, firstDate: DateTime(1950), lastDate: DateTime.now(), initialDate: _date);
              if (d != null) setState(() => _date = d);
            },
            child: Text('التاريخ: ${fmtDate(_date)}'),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
        FilledButton(
          key: const Key('save-vaccine'),
          onPressed: () => runGuarded(context, () {
            ClinicScope.of(context).addVaccination(widget.patientId, _name.text, _date, place: _place.text);
            Navigator.pop(context);
          }),
          child: const Text('حفظ'),
        ),
      ],
    );
  }
}

// --------------------------------------------------------------- support

class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  String _about = 'حجز أو موعد';
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = ClinicScope.of(context);
    final pid = activePatientId(context);
    final mine = store.tickets.where((t) => t.patientId == pid).toList().reversed;
    return Scaffold(
      appBar: AppBar(title: const Text('المساعدة والشكاوى')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final a in const ['حجز أو موعد', 'صيدلية', 'معمل أو أشعة', 'طبيب', 'التطبيق', 'بياناتي وخصوصيتي'])
                ChoiceChip(label: Text(a), selected: _about == a, onSelected: (_) => setState(() => _about = a)),
            ],
          ),
          const SizedBox(height: 12),
          TextField(key: const Key('ticket-text'), controller: _text, minLines: 4, maxLines: 8, decoration: const InputDecoration(hintText: 'احكيلنا حصل إيه')),
          const SizedBox(height: 12),
          BusyButton(
            label: 'إرسال',
            busy: false,
            onPressed: () => runGuarded(context, () {
              store.openTicket(pid, _about, _text.text);
              _text.clear();
            }, success: 'وصلت رسالتك لفريق المنصة'),
          ),
          if (mine.isNotEmpty) const SectionTitle('رسائلك السابقة'),
          for (final t in mine) ListTile(title: Text(t.about), subtitle: Text(t.text, maxLines: 2), trailing: StatusChip(t.status)),
        ],
      ),
    );
  }
}
