import 'models.dart';
import 'store.dart';

/// DEMO catalog: a small sample of common products for trying the screens.
/// It is not a verified drug database and must not be used for real prescribing.
const demoDrugs = <Drug>[
  Drug(id: 'd1', trade: 'Panadol', ingredient: 'Paracetamol', strength: '500mg', form: 'أقراص'),
  Drug(id: 'd2', trade: 'Abimol', ingredient: 'Paracetamol', strength: '500mg', form: 'أقراص'),
  Drug(id: 'd3', trade: 'Paramol', ingredient: 'Paracetamol', strength: '500mg', form: 'أقراص'),
  Drug(id: 'd4', trade: 'Augmentin', ingredient: 'Amoxicillin + Clavulanic acid', strength: '1g', form: 'أقراص'),
  Drug(id: 'd5', trade: 'Hibiotic', ingredient: 'Amoxicillin + Clavulanic acid', strength: '1g', form: 'أقراص'),
  Drug(id: 'd6', trade: 'Megamox', ingredient: 'Amoxicillin + Clavulanic acid', strength: '1g', form: 'أقراص'),
  Drug(id: 'd7', trade: 'Brufen', ingredient: 'Ibuprofen', strength: '400mg', form: 'أقراص'),
  Drug(id: 'd8', trade: 'Cataflam', ingredient: 'Diclofenac potassium', strength: '50mg', form: 'أقراص'),
  Drug(id: 'd9', trade: 'Rapidus', ingredient: 'Diclofenac potassium', strength: '50mg', form: 'أقراص'),
  Drug(id: 'd10', trade: 'Glucophage', ingredient: 'Metformin', strength: '500mg', form: 'أقراص'),
  Drug(id: 'd11', trade: 'Cidophage', ingredient: 'Metformin', strength: '500mg', form: 'أقراص'),
  Drug(id: 'd12', trade: 'Concor', ingredient: 'Bisoprolol', strength: '5mg', form: 'أقراص'),
  Drug(id: 'd13', trade: 'Nexium', ingredient: 'Esomeprazole', strength: '40mg', form: 'أقراص'),
  Drug(id: 'd14', trade: 'Zithromax', ingredient: 'Azithromycin', strength: '500mg', form: 'أقراص'),
  Drug(id: 'd15', trade: 'Antinal', ingredient: 'Nifuroxazide', strength: '200mg', form: 'كبسول'),
  Drug(id: 'd16', trade: 'Telfast', ingredient: 'Fexofenadine', strength: '180mg', form: 'أقراص'),
  Drug(id: 'd17', trade: 'Ventolin', ingredient: 'Salbutamol', strength: '100mcg', form: 'بخاخ'),
  Drug(id: 'd18', trade: 'Lipitor', ingredient: 'Atorvastatin', strength: '20mg', form: 'أقراص'),
  Drug(id: 'd19', trade: 'Panadol', ingredient: 'Paracetamol', strength: '120mg/5ml', form: 'شراب'),
  Drug(id: 'd20', trade: 'Xanax', ingredient: 'Alprazolam', strength: '0.5mg', form: 'أقراص', controlled: true),
];

const labTests = [
  'صورة دم كاملة CBC',
  'سكر صائم',
  'سكر تراكمي HbA1c',
  'وظائف كلى',
  'وظائف كبد',
  'دهون ثلاثية وكوليسترول',
  'تحليل بول كامل',
  'هرمون الغدة الدرقية TSH',
  'فيتامين د',
];

const radiologyTests = [
  'أشعة عادية على الصدر',
  'سونار على البطن والحوض',
  'أشعة مقطعية على المخ',
  'رنين مغناطيسي على الركبة',
  'إيكو على القلب',
];

const frequencies = ['مرة يومياً', 'مرتين يومياً', '3 مرات يومياً', 'كل 8 ساعات', 'عند اللزوم', 'قبل النوم'];
const durations = ['3 أيام', '5 أيام', '7 أيام', '10 أيام', '14 يوم', 'شهر', 'مستمر'];

/// Invented people and places only. Phone numbers are in the 0100000xxxx demo range.
void seedDemo(ClinicStore s) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);

  s.doctors['doc-1'] = const Doctor(
    id: 'doc-1', name: 'د. سامح عبد الرحمن', specialty: 'باطنة', governorate: 'الدقهلية', city: 'المنصورة',
    clinic: 'عيادة النيل الطبية', address: 'شارع الجمهورية، المنصورة', fee: 300, homeFee: 600, phoneFee: 150,
    bio: 'استشاري الباطنة والسكر. ماجستير الباطنة العامة، 15 سنة خبرة في متابعة الضغط والسكر.',
  );
  s.doctors['doc-2'] = const Doctor(
    id: 'doc-2', name: 'د. هالة فوزي', specialty: 'أطفال وحديثي الولادة', governorate: 'الدقهلية', city: 'المنصورة',
    gender: 'female', clinic: 'عيادة براعم', address: 'شارع الترعة، المنصورة', fee: 250, startHour: 16, endHour: 20, phoneFee: 120,
    bio: 'أخصائي طب الأطفال وحديثي الولادة. متابعة النمو والتطعيمات.',
  );
  s.doctors['doc-3'] = const Doctor(
    id: 'doc-3', name: 'د. كريم الشناوي', specialty: 'قلب وأوعية دموية', governorate: 'الغربية', city: 'طنطا',
    clinic: 'مركز القلب', address: 'شارع البحر، طنطا', fee: 400, slotMinutes: 30, startHour: 18, endHour: 22,
    bio: 'استشاري القلب والأوعية الدموية. رسم قلب وإيكو بالعيادة.',
  );
  s.doctors['doc-4'] = const Doctor(
    id: 'doc-4', name: 'د. نهى عبد الحميد', specialty: 'جلدية', governorate: 'الدقهلية', city: 'طلخا',
    gender: 'female', clinic: 'عيادة البشرة', address: 'ميدان المحطة، طلخا', fee: 250, phoneFee: 100,
    bio: 'أخصائية الأمراض الجلدية والتجميل.',
  );

  s.facilities['ph-1'] = const Facility(id: 'ph-1', name: 'صيدلية الشفاء', type: FacilityType.pharmacy, city: 'المنصورة', address: 'شارع الجيش', phone: '0501111111',
      stock: ['Panadol', 'Concor', 'Glucophage', 'محلول']);
  s.facilities['ph-2'] = const Facility(id: 'ph-2', name: 'صيدلية الرحمة', type: FacilityType.pharmacy, city: 'طلخا', address: 'شارع المحطة', phone: '0502222222',
      stock: ['Panadol', 'Antinal']);
  s.facilities['lab-1'] = const Facility(id: 'lab-1', name: 'معمل النور للتحاليل', type: FacilityType.lab, city: 'المنصورة', address: 'شارع قناة السويس', phone: '0503333333',
      openHour: 8, closeHour: 22, slotMinutes: 15, perSlot: 3, homeCollection: true,
      prices: {'صورة دم كاملة CBC': 120, 'سكر صائم': 40, 'سكر تراكمي HbA1c': 180, 'وظائف كلى': 220, 'وظائف كبد': 250,
        'دهون ثلاثية وكوليسترول': 200, 'تحليل بول كامل': 60, 'هرمون الغدة الدرقية TSH': 200, 'فيتامين د': 450},
      packages: [
        LabPackage(name: 'باقة متابعة السكر', tests: ['سكر صائم', 'سكر تراكمي HbA1c', 'وظائف كلى'], price: 380),
        LabPackage(name: 'الفحص الشامل', tests: ['صورة دم كاملة CBC', 'سكر صائم', 'وظائف كلى', 'وظائف كبد', 'دهون ثلاثية وكوليسترول'], price: 700),
      ]);
  s.facilities['lab-2'] = const Facility(id: 'lab-2', name: 'معمل الحياة للتحاليل', type: FacilityType.lab, city: 'طلخا', address: 'ميدان المحطة', phone: '0505555555',
      openHour: 9, closeHour: 21, slotMinutes: 20, perSlot: 2,
      prices: {'صورة دم كاملة CBC': 100, 'سكر صائم': 35, 'سكر تراكمي HbA1c': 170, 'وظائف كلى': 200, 'وظائف كبد': 230,
        'دهون ثلاثية وكوليسترول': 190, 'تحليل بول كامل': 50, 'هرمون الغدة الدرقية TSH': 210, 'فيتامين د': 420});
  s.facilities['rad-2'] = const Facility(id: 'rad-2', name: 'مركز النيل للأشعة', type: FacilityType.radiology, city: 'طنطا', address: 'شارع الجيش', phone: '0506666666',
      openHour: 9, closeHour: 21, slotMinutes: 20, perSlot: 1,
      prices: {'أشعة عادية على الصدر': 140, 'سونار على البطن والحوض': 280, 'أشعة مقطعية على المخ': 950, 'رنين مغناطيسي على الركبة': 1400, 'إيكو على القلب': 450});
  s.facilities['rad-1'] = const Facility(id: 'rad-1', name: 'مركز الدلتا للأشعة', type: FacilityType.radiology, city: 'المنصورة', address: 'شارع الجلاء', phone: '0504444444',
      openHour: 10, closeHour: 22, slotMinutes: 30, perSlot: 1,
      prices: {'أشعة عادية على الصدر': 150, 'سونار على البطن والحوض': 300, 'أشعة مقطعية على المخ': 900, 'رنين مغناطيسي على الركبة': 1500, 'إيكو على القلب': 500});

  final p1 = PatientRec(
    id: 'pat-1', code: s.newPatientCode(), fullName: 'أحمد محمود عبد الله', birthDate: DateTime(1978, 4, 9), gender: 'male',
    phone: '+201000000001', governorate: 'الدقهلية',
    allergies: ['بنسلين'], chronic: ['ضغط مرتفع', 'سكر النوع الثاني'], surgeries: ['استئصال الزائدة الدودية (2009)'],
    currentMeds: ['Concor 5mg', 'Glucophage 500mg'],
  );
  final p2 = PatientRec(
    id: 'pat-2', code: s.newPatientCode(), fullName: 'منى السيد إبراهيم', birthDate: DateTime(1991, 11, 2), gender: 'female',
    phone: '+201000000002', governorate: 'الدقهلية',
  );
  // Registered by the lab when he walked in; he has no account yet.
  final p3 = PatientRec(
    id: 'pat-3', code: s.newPatientCode(), fullName: 'سعيد عبد العزيز فرج', birthDate: DateTime(1965, 2, 14), gender: 'male',
    phone: '+201000000003', governorate: 'الدقهلية',
  );
  s.patients[p1.id] = p1;
  s.patients[p2.id] = p2;
  s.patients[p3.id] = p3;
  p1
    ..bloodType = 'A+'
    ..emergencyName = 'سلوى (الزوجة)'
    ..emergencyPhone = '01000000009';

  s.accounts.addAll([
    Account(phone: '+201000000001', role: Role.patient, displayName: p1.fullName, patientId: p1.id),
    Account(phone: '+201000000002', role: Role.patient, displayName: p2.fullName, patientId: p2.id),
    Account(phone: '+201000000010', role: Role.doctor, displayName: 'د. سامح عبد الرحمن (باطنة)', doctorId: 'doc-1'),
    Account(phone: '+201000000011', role: Role.doctor, displayName: 'د. هالة فوزي (أطفال)', doctorId: 'doc-2'),
    Account(phone: '+201000000020', role: Role.pharmacy, displayName: 'صيدلية الشفاء', facilityId: 'ph-1'),
    Account(phone: '+201000000030', role: Role.lab, displayName: 'معمل النور للتحاليل', facilityId: 'lab-1'),
    Account(phone: '+201000000040', role: Role.radiology, displayName: 'مركز الدلتا للأشعة', facilityId: 'rad-1'),
  ]);

  // History: a visit three weeks ago, its prescription (dispensed) and lab results.
  final past = now.subtract(const Duration(days: 21));
  final rxOld = s.seedPrescription(p1.id, 'doc-1', past, [
    RxItem(drugId: 'd12', name: 'Concor 5mg', ingredient: 'Bisoprolol', strength: '5mg', form: 'أقراص', dose: 'قرص', frequency: 'مرة يومياً', duration: 'شهر', instructions: 'صباحاً'),
  ], status: RxStatus.dispensed);
  rxOld.items.first.dispensedQty = 1;
  rxOld.events.add(DispenseEvent(at: past.add(const Duration(hours: 2)), pharmacyId: 'ph-1', summary: 'Concor 5mg × 1'));
  final labOld = s.seedOrder(OrderType.lab, p1.id, 'lab-1', ['صورة دم كاملة CBC', 'سكر تراكمي HbA1c'], past, doctorId: 'doc-1');
  labOld
    ..status = OrderStatus.completed
    ..resultAt = past.add(const Duration(days: 1))
    ..resultText = 'الهيموجلوبين 13.9 جم/دل (طبيعي)\nكرات الدم البيضاء 7,200 (طبيعي)\nالسكر التراكمي 7.4% (أعلى من المستهدف 7%)';
  s.seedEncounter(Encounter(
    id: s.nextId('enc'), patientId: p1.id, doctorId: 'doc-1', at: past,
    complaint: 'صداع ودوخة صباحاً', diagnosis: 'ارتفاع ضغط الدم – متابعة، سكر النوع الثاني',
    rxId: rxOld.id, orderIds: [labOld.id],
  ));

  // Yesterday: Mona saw Dr. Sameh; her prescription waits at the pharmacy and her lab order at the lab.
  final yesterday = now.subtract(const Duration(days: 1));
  final rxNew = s.seedPrescription(p2.id, 'doc-1', yesterday, [
    RxItem(drugId: 'd1', name: 'Panadol 500mg', ingredient: 'Paracetamol', strength: '500mg', form: 'أقراص', dose: 'قرص', frequency: 'كل 8 ساعات', duration: '3 أيام', instructions: 'بعد الأكل', quantity: 1),
    RxItem(drugId: 'd15', name: 'Antinal 200mg', ingredient: 'Nifuroxazide', strength: '200mg', form: 'كبسول', dose: 'كبسولة', frequency: '3 مرات يومياً', duration: '5 أيام', substitutionAllowed: false, quantity: 1),
    RxItem(name: 'محلول معالجة الجفاف', dose: 'كيس على كوب ماء', frequency: 'بعد كل مرة إسهال', duration: '3 أيام', manual: true, quantity: 3),
  ]);
  final labNew = s.seedOrder(OrderType.lab, p2.id, 'lab-1', ['صورة دم كاملة CBC', 'تحليل بول كامل'], yesterday, doctorId: 'doc-1');
  s.seedEncounter(Encounter(
    id: s.nextId('enc'), patientId: p2.id, doctorId: 'doc-1', at: yesterday,
    complaint: 'إسهال وارتفاع حرارة منذ يومين', diagnosis: 'نزلة معوية حادة', rxId: rxNew.id, orderIds: [labNew.id],
  ));

  // Two days ago: a chest X-ray requested for Ahmed, waiting at the radiology center.
  s.seedOrder(OrderType.radiology, p1.id, 'rad-1', ['أشعة عادية على الصدر'], now.subtract(const Duration(days: 2)), doctorId: 'doc-1');

  // A past visit by Mona that she can rate, and ratings left by earlier (invented) visits.
  final done = Appointment(id: s.nextId('apt'), patientId: p2.id, doctorId: 'doc-1', start: yesterday, status: ApptStatus.done);
  s.appointments.add(done);
  for (final (doc, stars, text) in [
    ('doc-1', 5, 'شرح الحالة كويس جداً والانتظار كان قليل'),
    ('doc-1', 4, 'دكتور ممتاز، العيادة زحمة شوية'),
    ('doc-2', 5, 'هادية جداً مع الأطفال'),
    ('doc-3', 4, 'دقيق في الفحص'),
    ('doc-4', 3, 'كويسة بس التأخير كان كبير'),
  ]) {
    s.reviews.add(Review(appointmentId: 'seed-$doc-$stars', patientId: 'seed', doctorId: doc, stars: stars, text: text, at: now.subtract(const Duration(days: 10))));
  }

  // Ahmed measures his pressure and sugar at home.
  for (var i = 6; i >= 0; i--) {
    final at = today.subtract(Duration(days: i)).add(const Duration(hours: 8));
    s.vitals.add(Vital(patientId: p1.id, kind: VitalKind.bloodPressure, value: 150 - (6 - i) * 3.0, value2: 95 - (6 - i) * 1.5, at: at));
    s.vitals.add(Vital(patientId: p1.id, kind: VitalKind.sugar, value: 180 - (6 - i) * 7.0, at: at));
  }
  // Mona asked Dr. Sameh a question after yesterday's visit.
  final th = s.threadWith(p2.id, doctorId: 'doc-1', subject: 'بعد كشف امبارح');
  th.messages.add(ChatMessage(fromPatient: true, text: 'السخونية نزلت بس لسه فيه مغص خفيف، أكمّل العلاج؟', at: now.subtract(const Duration(hours: 3))));
  s.vaccinations.add(Vaccination(patientId: p1.id, name: 'الإنفلونزا الموسمية', date: DateTime(now.year - 1, 10, 20), place: 'وحدة صحة المنصورة'));

  s.reminders.add(MedReminder(id: s.nextId('rem'), patientId: p1.id, name: 'Concor 5mg', times: [8], note: 'بعد الفطار'));
  s.reminders.add(MedReminder(id: s.nextId('rem'), patientId: p1.id, name: 'Glucophage 500mg', times: [9, 21], note: 'مع الأكل'));

  s.ads.addAll([
    Ad(id: 'ad-1', ownerName: 'معمل النور للتحاليل', facilityId: 'lab-1', governorate: 'الدقهلية', status: AdStatus.approved,
        title: 'باقة متابعة السكر', body: 'سكر صائم + سكر تراكمي + وظائف كلى، مع إمكانية سحب العينة من البيت. السعر يُدفع في المعمل.'),
    Ad(id: 'ad-2', ownerName: 'مركز الدلتا للأشعة', facilityId: 'rad-1', governorate: 'الدقهلية', status: AdStatus.approved,
        title: 'مواعيد مسائية للأشعة', body: 'المركز يستقبل حتى العاشرة مساءً طوال الأسبوع ما عدا الجمعة.'),
    Ad(id: 'ad-3', ownerName: 'صيدلية الرحمة', facilityId: 'ph-2', governorate: 'الدقهلية',
        title: 'توصيل مجاني داخل طلخا', body: 'ابعت روشتتك من التطبيق والتوصيل علينا.'),
  ]);

  // Today: two patients booked with Dr. Sameh, so the doctor can start a visit at once.
  s.appointments.addAll([
    Appointment(id: s.nextId('apt'), patientId: p1.id, doctorId: 'doc-1', start: today.add(const Duration(hours: 17))),
    Appointment(id: s.nextId('apt'), patientId: p2.id, doctorId: 'doc-1', start: today.add(const Duration(hours: 17, minutes: 20))),
  ]);
}
