import type { Drug, State } from './types';

/** DEMO catalog: a small sample for trying the screens, not a verified drug database. */
export const DRUGS: Drug[] = [
  { id: 'd1', trade: 'Panadol', ingredient: 'Paracetamol', strength: '500mg', form: 'أقراص' },
  { id: 'd2', trade: 'Abimol', ingredient: 'Paracetamol', strength: '500mg', form: 'أقراص' },
  { id: 'd3', trade: 'Paramol', ingredient: 'Paracetamol', strength: '500mg', form: 'أقراص' },
  { id: 'd4', trade: 'Augmentin', ingredient: 'Amoxicillin + Clavulanic acid', strength: '1g', form: 'أقراص' },
  { id: 'd5', trade: 'Hibiotic', ingredient: 'Amoxicillin + Clavulanic acid', strength: '1g', form: 'أقراص' },
  { id: 'd6', trade: 'Megamox', ingredient: 'Amoxicillin + Clavulanic acid', strength: '1g', form: 'أقراص' },
  { id: 'd7', trade: 'Brufen', ingredient: 'Ibuprofen', strength: '400mg', form: 'أقراص' },
  { id: 'd8', trade: 'Cataflam', ingredient: 'Diclofenac potassium', strength: '50mg', form: 'أقراص' },
  { id: 'd9', trade: 'Rapidus', ingredient: 'Diclofenac potassium', strength: '50mg', form: 'أقراص' },
  { id: 'd10', trade: 'Glucophage', ingredient: 'Metformin', strength: '500mg', form: 'أقراص' },
  { id: 'd11', trade: 'Cidophage', ingredient: 'Metformin', strength: '500mg', form: 'أقراص' },
  { id: 'd12', trade: 'Concor', ingredient: 'Bisoprolol', strength: '5mg', form: 'أقراص' },
  { id: 'd13', trade: 'Nexium', ingredient: 'Esomeprazole', strength: '40mg', form: 'أقراص' },
  { id: 'd14', trade: 'Zithromax', ingredient: 'Azithromycin', strength: '500mg', form: 'أقراص' },
  { id: 'd15', trade: 'Antinal', ingredient: 'Nifuroxazide', strength: '200mg', form: 'كبسول' },
  { id: 'd16', trade: 'Telfast', ingredient: 'Fexofenadine', strength: '180mg', form: 'أقراص' },
  { id: 'd17', trade: 'Ventolin', ingredient: 'Salbutamol', strength: '100mcg', form: 'بخاخ' },
  { id: 'd18', trade: 'Lipitor', ingredient: 'Atorvastatin', strength: '20mg', form: 'أقراص' },
  { id: 'd19', trade: 'Panadol', ingredient: 'Paracetamol', strength: '120mg/5ml', form: 'شراب' },
  { id: 'd20', trade: 'Xanax', ingredient: 'Alprazolam', strength: '0.5mg', form: 'أقراص', controlled: true },
];

export const LAB_TESTS = [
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

/** Demo prices for scans; each center can change its own. */
export const RAD_PRICES: Record<string, number> = {
  'أشعة عادية على الصدر': 150,
  'سونار على البطن والحوض': 300,
  'أشعة مقطعية على المخ': 900,
  'رنين مغناطيسي على الركبة': 1500,
  'إيكو على القلب': 500,
};

export const LAB_PRICES: Record<string, number> = {
  'صورة دم كاملة CBC': 120,
  'سكر صائم': 40,
  'سكر تراكمي HbA1c': 180,
  'وظائف كلى': 200,
  'وظائف كبد': 220,
  'دهون ثلاثية وكوليسترول': 250,
  'تحليل بول كامل': 60,
  'هرمون الغدة الدرقية TSH': 230,
  'فيتامين د': 450,
};

export const RADIOLOGY_TESTS = [
  'أشعة عادية على الصدر',
  'سونار على البطن والحوض',
  'أشعة مقطعية على المخ',
  'رنين مغناطيسي على الركبة',
  'إيكو على القلب',
];

export const FREQUENCIES = ['مرة يومياً', 'مرتين يومياً', '3 مرات يومياً', 'كل 8 ساعات', 'عند اللزوم', 'قبل النوم'];
export const DURATIONS = ['3 أيام', '5 أيام', '7 أيام', '10 أيام', '14 يوم', 'شهر', 'مستمر'];

const DAY = 86_400_000;

/** Invented people and places only. Demo phone numbers are in the 0100000xxxx range. */
export function seedState(now = Date.now(), code: (prefix: string) => string): State {
  const t0 = new Date(now);
  const today = new Date(t0.getFullYear(), t0.getMonth(), t0.getDate()).getTime();
  const at = (days: number, hour = 0, minute = 0) => today + days * DAY + hour * 3_600_000 + minute * 60_000;

  const s: State = {
    version: 6,
    seq: 100,
    accounts: [
      { id: 'acc-doc1', phone: '+201000000010', role: 'doctor', name: 'د. سامح عبد الرحمن', doctorId: 'doc-1' },
      { id: 'acc-asst1', phone: '+201000000012', role: 'assistant', name: 'نهى إبراهيم (مساعدة د. سامح)', doctorId: 'doc-1' },
      { id: 'acc-doc2', phone: '+201000000011', role: 'doctor', name: 'د. هالة فوزي', doctorId: 'doc-2' },
      { id: 'acc-ph1', phone: '+201000000020', role: 'pharmacy', name: 'صيدلية الشفاء', facilityId: 'ph-1' },
      { id: 'acc-lab1', phone: '+201000000030', role: 'lab', name: 'معمل النور للتحاليل', facilityId: 'lab-1' },
      { id: 'acc-rad1', phone: '+201000000040', role: 'radiology', name: 'مركز الدلتا للأشعة', facilityId: 'rad-1' },
      { id: 'acc-admin', phone: '+201000000090', role: 'admin', name: 'إدارة المنصة' },
      { id: 'acc-pat1', phone: '+201000000001', role: 'patient', name: 'أحمد محمود عبد الله', patientId: 'pat-1' },
    ],
    patients: [
      {
        id: 'pat-1', code: code('EG'), name: 'أحمد محمود عبد الله', birth: '1978-04-09', gender: 'male', phone: '+201000000001',
        governorate: 'الدقهلية', allergies: ['بنسلين'], chronic: ['ضغط مرتفع', 'سكر النوع الثاني'],
        surgeries: ['استئصال الزائدة الدودية (2009)'], meds: ['Concor 5mg', 'Glucophage 500mg'],
      },
      {
        id: 'pat-2', code: code('EG'), name: 'منى السيد إبراهيم', birth: '1991-11-02', gender: 'female', phone: '+201000000002',
        governorate: 'الدقهلية', allergies: [], chronic: [], surgeries: [], meds: [],
      },
      {
        id: 'pat-3', code: code('EG'), name: 'سعيد عبد الفتاح منصور', birth: '1956-01-20', gender: 'male', phone: '+201000000003',
        governorate: 'الدقهلية', allergies: ['سلفا'], chronic: ['سكر النوع الثاني', 'قصور بالشريان التاجي'],
        surgeries: ['قسطرة قلبية (2021)'], meds: ['Glucophage 500mg', 'Lipitor 20mg'],
      },
      {
        id: 'pat-4', code: code('EG'), name: 'ياسمين حسن الشربيني', birth: '2019-06-15', gender: 'female', phone: '+201000000004',
        governorate: 'الدقهلية', allergies: [], chronic: ['ربو شعبي'], surgeries: [], meds: ['Ventolin 100mcg'],
      },
      {
        id: 'pat-5', code: code('EG'), name: 'محمود رضا عيسى', birth: '1985-09-30', gender: 'male', phone: '+201000000005',
        governorate: 'الغربية', allergies: [], chronic: [], surgeries: [], meds: [],
      },
    ],
    doctors: [
      { id: 'doc-1', name: 'د. سامح عبد الرحمن', specialty: 'باطنة', governorate: 'الدقهلية', city: 'المنصورة', clinic: 'عيادة النيل الطبية', address: 'شارع الجمهورية', fee: 300, slotMinutes: 20, startHour: 17, endHour: 21, offDays: [5], daysOff: [] },
      { id: 'doc-2', name: 'د. هالة فوزي', specialty: 'أطفال وحديثي الولادة', governorate: 'الدقهلية', city: 'المنصورة', clinic: 'عيادة براعم', address: 'شارع الترعة', fee: 250, slotMinutes: 20, startHour: 16, endHour: 20, offDays: [5], daysOff: [] },
      { id: 'doc-3', name: 'د. كريم الشناوي', specialty: 'قلب وأوعية دموية', governorate: 'الغربية', city: 'طنطا', clinic: 'مركز القلب', address: 'شارع البحر', fee: 400, slotMinutes: 30, startHour: 18, endHour: 22, offDays: [5], daysOff: [] },
    ],
    facilities: [
      { id: 'ph-1', name: 'صيدلية الشفاء', type: 'pharmacy', governorate: 'الدقهلية', city: 'المنصورة', address: 'شارع الجيش' },
      { id: 'ph-2', name: 'صيدلية الرحمة', type: 'pharmacy', governorate: 'الدقهلية', city: 'طلخا', address: 'شارع المحطة' },
      { id: 'lab-1', name: 'معمل النور للتحاليل', type: 'lab', governorate: 'الدقهلية', city: 'المنصورة', address: 'شارع قناة السويس' },
      { id: 'rad-1', name: 'مركز الدلتا للأشعة', type: 'radiology', governorate: 'الدقهلية', city: 'المنصورة', address: 'شارع الجلاء' },
    ],
    appointments: [
      { id: 'apt-0', patientId: 'pat-1', doctorId: 'doc-1', start: at(-21, 18, 0), status: 'done' },
      { id: 'apt-1', patientId: 'pat-3', doctorId: 'doc-1', start: at(0, 17, 0), status: 'done' },
      { id: 'apt-2', patientId: 'pat-1', doctorId: 'doc-1', start: at(0, 17, 20), status: 'arrived' },
      { id: 'apt-3', patientId: 'pat-2', doctorId: 'doc-1', start: at(0, 17, 40), status: 'booked' },
      { id: 'apt-4', patientId: 'pat-5', doctorId: 'doc-1', start: at(0, 18, 0), status: 'booked' },
      { id: 'apt-5', patientId: 'pat-4', doctorId: 'doc-2', start: at(0, 16, 20), status: 'booked' },
      { id: 'apt-6', patientId: 'pat-3', doctorId: 'doc-1', start: at(7, 17, 0), status: 'booked' },
    ],
    consents: [],
    encounters: [],
    prescriptions: [],
    orders: [],
    stock: { 'ph-1': { d5: false, d17: false }, 'ph-2': {} },
    applications: [
      { id: 'app-1', kind: 'doctor', name: 'د. عمرو الدسوقي', detail: 'عظام', governorate: 'الدقهلية', city: 'ميت غمر', licenseNo: 'نقابة 245781', documents: ['كارنيه النقابة', 'ترخيص مزاولة المهنة', 'بطاقة الرقم القومي'], submittedAt: at(-1, 11), status: 'pending' },
      { id: 'app-2', kind: 'pharmacy', name: 'صيدلية د. ريهام', detail: 'صيدلية', governorate: 'الدقهلية', city: 'السنبلاوين', licenseNo: 'ترخيص 99/2018', documents: ['ترخيص الصيدلية', 'السجل التجاري', 'كارنيه نقابة الصيادلة'], submittedAt: at(-2, 14), status: 'pending' },
      { id: 'app-3', kind: 'lab', name: 'معمل الحياة', detail: 'معمل تحاليل', governorate: 'الغربية', city: 'المحلة الكبرى', licenseNo: 'ترخيص 3321', documents: ['ترخيص المعمل', 'السجل التجاري'], submittedAt: at(-3, 10), status: 'pending' },
      { id: 'app-4', kind: 'radiology', name: 'مركز الشفاء للأشعة', detail: 'مركز أشعة', governorate: 'الدقهلية', city: 'المنصورة', licenseNo: 'ترخيص 1207', documents: ['ترخيص المركز', 'ترخيص الأجهزة الإشعاعية'], submittedAt: at(-9, 12), status: 'approved', decidedAt: at(-8, 10) },
      { id: 'app-5', kind: 'doctor', name: 'أ. حسام نبيل', detail: 'تغذية', governorate: 'الشرقية', city: 'الزقازيق', licenseNo: '—', documents: ['شهادة دورة تدريبية'], submittedAt: at(-6, 9), status: 'rejected', decidedAt: at(-5, 13), reason: 'لا يوجد ترخيص مزاولة مهنة طبية' },
    ],
    plans: [
      { id: 'pl-doc', forKind: 'doctor', name: 'طبيب', monthly: 400, yearly: 4000, trialDays: 30 },
      { id: 'pl-clinic', forKind: 'clinic', name: 'عيادة', monthly: 1000, yearly: 10000, trialDays: 30 },
      { id: 'pl-ph', forKind: 'pharmacy', name: 'صيدلية', monthly: 650, yearly: 6500, trialDays: 30 },
      { id: 'pl-lab', forKind: 'lab', name: 'معمل تحاليل', monthly: 2200, yearly: 22000, trialDays: 30 },
      { id: 'pl-rad', forKind: 'radiology', name: 'مركز أشعة', monthly: 2500, yearly: 25000, trialDays: 30 },
    ],
    subscriptions: [
      { id: 'sub-1', subscriber: 'د. سامح عبد الرحمن', kind: 'doctor', planId: 'pl-doc', status: 'active', since: at(-60), renewsAt: at(30) },
      { id: 'sub-2', subscriber: 'د. هالة فوزي', kind: 'doctor', planId: 'pl-doc', status: 'trial', since: at(-12), renewsAt: at(18) },
      { id: 'sub-3', subscriber: 'د. كريم الشناوي', kind: 'doctor', planId: 'pl-doc', status: 'active', since: at(-40), renewsAt: at(20) },
      { id: 'sub-4', subscriber: 'صيدلية الشفاء', kind: 'pharmacy', planId: 'pl-ph', status: 'active', since: at(-50), renewsAt: at(10) },
      { id: 'sub-5', subscriber: 'صيدلية الرحمة', kind: 'pharmacy', planId: 'pl-ph', status: 'overdue', since: at(-35), renewsAt: at(-5) },
      { id: 'sub-6', subscriber: 'معمل النور للتحاليل', kind: 'lab', planId: 'pl-lab', status: 'active', since: at(-45), renewsAt: at(15) },
      { id: 'sub-7', subscriber: 'مركز الدلتا للأشعة', kind: 'radiology', planId: 'pl-rad', status: 'trial', since: at(-20), renewsAt: at(10) },
    ],
    complaints: [
      { id: 'cmp-1', from: 'منى السيد إبراهيم', about: 'صيدلية الرحمة', text: 'الصيدلية قالت إن الروشتة مش ظاهرة عندهم رغم إن الرمز شغال.', at: at(-1, 20), status: 'open' },
      { id: 'cmp-2', from: 'د. هالة فوزي', about: 'التطبيق', text: 'محتاجة أقدر أكتب الجرعة بالمللي حسب وزن الطفل.', at: at(-3, 21), status: 'in_progress' },
    ],
    audit: [],
    ads: [
      { id: 'ad-1', owner: 'acc-lab1', ownerName: 'معمل النور للتحاليل', title: 'باقة متابعة السكر', body: 'سكر صائم + سكر تراكمي + وظائف كلى، مع سحب العينة من البيت.', governorate: 'الدقهلية', status: 'approved', submittedAt: at(-6, 12) },
      { id: 'ad-2', owner: 'acc-rad1', ownerName: 'مركز الدلتا للأشعة', title: 'مواعيد مسائية للأشعة', body: 'نستقبل حتى العاشرة مساءً طوال الأسبوع ما عدا الجمعة.', governorate: 'الدقهلية', status: 'approved', submittedAt: at(-4, 12) },
      { id: 'ad-3', owner: 'acc-ph1', ownerName: 'صيدلية الشفاء', title: 'توصيل مجاني داخل المنصورة', body: 'ابعت روشتتك من التطبيق والتوصيل علينا للطلبات فوق 200 جنيه.', governorate: 'الدقهلية', status: 'pending', submittedAt: at(-1, 15) },
    ],
    reviews: [
      { id: 'rv-1', appointmentId: 'seed-1', doctorId: 'doc-1', stars: 5, text: 'شرح الحالة كويس جداً والانتظار كان قليل', at: at(-10) },
      { id: 'rv-2', appointmentId: 'seed-2', doctorId: 'doc-1', stars: 4, text: 'دكتور ممتاز، العيادة زحمة شوية', at: at(-8) },
      { id: 'rv-3', appointmentId: 'seed-3', doctorId: 'doc-2', stars: 5, text: 'هادية جداً مع الأطفال', at: at(-5) },
      { id: 'rv-4', appointmentId: 'seed-4', doctorId: 'doc-3', stars: 4, text: 'دقيق في الفحص', at: at(-3) },
    ],
    sms: [],
    templates: [
      {
        id: 'tpl-1', doctorId: 'doc-1', name: 'نزلة معوية – بالغين', items: [
          { drugId: 'd1', name: 'Panadol 500mg', ingredient: 'Paracetamol', strength: '500mg', form: 'أقراص', dose: 'قرص', frequency: 'كل 8 ساعات', duration: '3 أيام', instructions: 'بعد الأكل', substitution: true, manual: false, qty: 1, dispensed: 0 },
          { drugId: 'd15', name: 'Antinal 200mg', ingredient: 'Nifuroxazide', strength: '200mg', form: 'كبسول', dose: 'كبسولة', frequency: '3 مرات يومياً', duration: '5 أيام', instructions: '', substitution: true, manual: false, qty: 1, dispensed: 0 },
        ],
      },
    ],
    threads: [
      { id: 'th-1', patientId: 'pat-2', doctorId: 'doc-1', messages: [{ fromPatient: true, text: 'السخونية نزلت بس لسه فيه مغص خفيف، أكمّل العلاج؟', at: at(0, 9, 30) }] },
      { id: 'th-2', patientId: 'pat-2', facilityId: 'ph-1', messages: [{ fromPatient: true, text: 'محلول الجفاف عندكم بطعم البرتقال؟', at: at(0, 10, 5) }] },
    ],
    pharmacyOrders: [
      { id: 'po-1', patientId: 'pat-2', facilityId: 'ph-1', rxId: 'rx-2', delivery: true, address: 'شارع الترعة 12، المنصورة', at: at(0, 10), status: 'sent' },
      { id: 'po-2', patientId: 'pat-5', facilityId: 'ph-1', photoNote: 'صورة روشتة ورقية من مستشفى المنصورة العام: Augmentin 1g + Brufen 400', delivery: false, address: '', at: at(0, 11), status: 'sent' },
    ],
    alerts: [],
    packages: [
      { id: 'pk-1', facilityId: 'lab-1', name: 'باقة متابعة السكر', tests: ['سكر صائم', 'سكر تراكمي HbA1c', 'وظائف كلى'], price: 380 },
      { id: 'pk-2', facilityId: 'lab-1', name: 'الفحص الشامل', tests: ['صورة دم كاملة CBC', 'سكر صائم', 'وظائف كلى', 'وظائف كبد', 'دهون ثلاثية وكوليسترول'], price: 700 },
    ],
    shareCodes: [{ code: '482913', patientId: 'pat-4', expiresAt: at(1), used: false }],
  };

  // History: Ahmed's visit three weeks ago, its dispensed prescription and completed labs.
  const past = at(-21, 18);
  s.prescriptions.push({
    id: 'rx-1', code: code('RX'), patientId: 'pat-1', doctorId: 'doc-1', issuedAt: past, expiresAt: past + 7 * DAY,
    items: [{ drugId: 'd12', name: 'Concor 5mg', ingredient: 'Bisoprolol', strength: '5mg', form: 'أقراص', dose: 'قرص', frequency: 'مرة يومياً', duration: 'شهر', instructions: 'صباحاً', substitution: true, manual: false, qty: 1, dispensed: 1 }],
    notes: '', status: 'dispensed', events: [{ at: past + 7_200_000, facilityId: 'ph-1', by: 'صيدلية الشفاء', summary: 'Concor 5mg × 1' }],
  });
  s.orders.push({
    id: 'ord-1', code: code('LB'), type: 'lab', patientId: 'pat-1', doctorId: 'doc-1', facilityId: 'lab-1', tests: ['صورة دم كاملة CBC', 'سكر تراكمي HbA1c'],
    createdAt: past, status: 'ready', resultAt: past + DAY, images: [], demoImages: true, reviewedBy: 'معمل النور للتحاليل',
    rows: [
      { test: 'Hemoglobin', value: '13.9', unit: 'g/dL', range: '13.5 – 17.5', flag: 'normal' },
      { test: 'WBC', value: '7.2', unit: '10³/µL', range: '4.0 – 11.0', flag: 'normal' },
      { test: 'Platelets', value: '245', unit: '10³/µL', range: '150 – 400', flag: 'normal' },
      { test: 'HbA1c', value: '7.4', unit: '%', range: '< 7.0 (مستهدف)', flag: 'high' },
    ],
  });
  s.orders.push({
    id: 'ord-0', code: code('LB'), type: 'lab', patientId: 'pat-1', doctorId: 'doc-1', facilityId: 'lab-1', tests: ['سكر تراكمي HbA1c'],
    createdAt: at(-110, 18), status: 'ready', resultAt: at(-109, 12), images: [], reviewedBy: 'معمل النور للتحاليل',
    rows: [{ test: 'HbA1c', value: '8.3', unit: '%', range: '< 7.0 (مستهدف)', flag: 'high' }],
  });
  s.orders.push({
    id: 'ord-home', code: code('LB'), type: 'lab', patientId: 'pat-3', facilityId: 'lab-1', tests: ['سكر صائم', 'وظائف كلى'],
    createdAt: at(-1, 20), status: 'scheduled', scheduledAt: at(0, 9, 30), homeAddress: 'شارع المشاية 40، الدور الثالث، المنصورة', images: [],
  });
  s.encounters.push({ id: 'enc-1', patientId: 'pat-1', doctorId: 'doc-1', at: past, complaint: 'صداع ودوخة صباحاً', diagnosis: 'ارتفاع ضغط الدم – متابعة، سكر النوع الثاني', notes: '', rxId: 'rx-1', orderIds: ['ord-1'] });

  // Yesterday: Mona's visit; her prescription waits at the pharmacy, her labs at the lab.
  const y = at(-1, 18);
  s.prescriptions.push({
    id: 'rx-2', code: code('RX'), patientId: 'pat-2', doctorId: 'doc-1', issuedAt: y, expiresAt: y + 7 * DAY,
    items: [
      { drugId: 'd1', name: 'Panadol 500mg', ingredient: 'Paracetamol', strength: '500mg', form: 'أقراص', dose: 'قرص', frequency: 'كل 8 ساعات', duration: '3 أيام', instructions: 'بعد الأكل', substitution: true, manual: false, qty: 1, dispensed: 0 },
      { drugId: 'd15', name: 'Antinal 200mg', ingredient: 'Nifuroxazide', strength: '200mg', form: 'كبسول', dose: 'كبسولة', frequency: '3 مرات يومياً', duration: '5 أيام', instructions: '', substitution: false, manual: false, qty: 1, dispensed: 0 },
      { name: 'محلول معالجة الجفاف', ingredient: '', strength: '', form: '', dose: 'كيس على كوب ماء', frequency: 'بعد كل مرة إسهال', duration: '3 أيام', instructions: '', substitution: true, manual: true, qty: 3, dispensed: 0 },
    ],
    notes: 'لو الحرارة زادت عن 39 ترجع العيادة', status: 'fresh', events: [],
  });
  s.orders.push({ id: 'ord-2', code: code('LB'), type: 'lab', patientId: 'pat-2', doctorId: 'doc-1', facilityId: 'lab-1', tests: ['صورة دم كاملة CBC', 'تحليل بول كامل'], createdAt: y, status: 'fresh', images: [] });
  s.encounters.push({ id: 'enc-2', patientId: 'pat-2', doctorId: 'doc-1', at: y, complaint: 'إسهال وارتفاع حرارة منذ يومين', diagnosis: 'نزلة معوية حادة', notes: '', rxId: 'rx-2', orderIds: ['ord-2'] });

  // Today: Saeed was seen; his labs are being processed and his prescription was partly dispensed.
  const t = at(0, 17, 10);
  s.prescriptions.push({
    id: 'rx-3', code: code('RX'), patientId: 'pat-3', doctorId: 'doc-1', issuedAt: t, expiresAt: t + 7 * DAY,
    items: [
      { drugId: 'd10', name: 'Glucophage 500mg', ingredient: 'Metformin', strength: '500mg', form: 'أقراص', dose: 'قرص', frequency: 'مرتين يومياً', duration: 'مستمر', instructions: 'مع الأكل', substitution: true, manual: false, qty: 2, dispensed: 1, dispensedAs: 'Cidophage 500mg' },
      { drugId: 'd18', name: 'Lipitor 20mg', ingredient: 'Atorvastatin', strength: '20mg', form: 'أقراص', dose: 'قرص', frequency: 'قبل النوم', duration: 'مستمر', instructions: '', substitution: false, manual: false, qty: 1, dispensed: 0, unavailable: true },
    ],
    notes: '', status: 'partial', events: [{ at: t + 1_800_000, facilityId: 'ph-1', by: 'صيدلية الشفاء', summary: 'Cidophage 500mg × 1، Lipitor 20mg: غير متوفر' }],
  });
  s.orders.push({ id: 'ord-3', code: code('LB'), type: 'lab', patientId: 'pat-3', doctorId: 'doc-1', facilityId: 'lab-1', tests: ['سكر صائم', 'سكر تراكمي HbA1c', 'وظائف كلى'], createdAt: t, status: 'processing', scheduledAt: t + 3_600_000, images: [] });
  s.encounters.push({ id: 'enc-3', patientId: 'pat-3', doctorId: 'doc-1', at: t, complaint: 'متابعة السكر', diagnosis: 'سكر النوع الثاني غير منتظم', notes: 'تعديل الجرعة بعد التحاليل', rxId: 'rx-3', orderIds: ['ord-3'] });

  // Radiology: a chest X-ray for Ahmed waiting, and one scheduled scan booked directly by a patient.
  s.orders.push({ id: 'ord-4', code: code('RD'), type: 'radiology', patientId: 'pat-1', doctorId: 'doc-1', facilityId: 'rad-1', tests: ['أشعة عادية على الصدر'], createdAt: at(-2, 19), status: 'fresh', images: [] });
  const us = at(-20, 11);
  s.orders.push({
    id: 'ord-6', code: code('RD'), type: 'radiology', patientId: 'pat-1', doctorId: 'doc-1', facilityId: 'rad-1', tests: ['سونار على البطن والحوض'],
    createdAt: past, status: 'ready', scheduledAt: us, resultAt: us + 3_600_000, images: [], demoImages: true, reviewedBy: 'مركز الدلتا للأشعة',
    report: 'الكبد: حجم طبيعي مع زيادة بسيطة في الصدى (دهون درجة أولى).\nالمرارة: لا حصوات.\nالكليتان: حجم طبيعي، لا حصوات ولا ارتجاع.\nالطحال والبنكرياس: طبيعيان.\nالانطباع: كبد دهني درجة أولى. يُنصح بالمتابعة مع الطبيب المعالج.',
  });
  s.encounters[0].orderIds.push('ord-6');
  s.orders.push({ id: 'ord-5', code: code('RD'), type: 'radiology', patientId: 'pat-5', facilityId: 'rad-1', tests: ['سونار على البطن والحوض'], createdAt: at(-1, 10), status: 'scheduled', scheduledAt: at(0, 12), images: [] });

  s.audit.push(
    { at: past, actor: 'د. سامح عبد الرحمن', action: 'فتح الملف الطبي عبر موعد', patientId: 'pat-1' },
    { at: y, actor: 'د. سامح عبد الرحمن', action: 'حفظ زيارة وإصدار روشتة', patientId: 'pat-2' },
    { at: t + 1_800_000, actor: 'صيدلية الشفاء', action: 'صرف جزئي لروشتة', patientId: 'pat-3' },
  );
  return s;
}
