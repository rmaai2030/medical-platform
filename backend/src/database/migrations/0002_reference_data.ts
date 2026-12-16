import { Kysely } from 'kysely';

/**
 * Reference lists every environment needs (not demo data):
 * Egypt's 27 governorates and the medical specialties offered at launch.
 * Admins will manage these from the dashboard later.
 */
export const GOVERNORATES: Array<[number, string, string]> = [
  [1, 'القاهرة', 'Cairo'],
  [2, 'الجيزة', 'Giza'],
  [3, 'الإسكندرية', 'Alexandria'],
  [4, 'القليوبية', 'Qalyubia'],
  [5, 'الدقهلية', 'Dakahlia'],
  [6, 'الشرقية', 'Sharqia'],
  [7, 'الغربية', 'Gharbia'],
  [8, 'المنوفية', 'Monufia'],
  [9, 'البحيرة', 'Beheira'],
  [10, 'كفر الشيخ', 'Kafr El Sheikh'],
  [11, 'دمياط', 'Damietta'],
  [12, 'بورسعيد', 'Port Said'],
  [13, 'الإسماعيلية', 'Ismailia'],
  [14, 'السويس', 'Suez'],
  [15, 'الفيوم', 'Faiyum'],
  [16, 'بني سويف', 'Beni Suef'],
  [17, 'المنيا', 'Minya'],
  [18, 'أسيوط', 'Asyut'],
  [19, 'سوهاج', 'Sohag'],
  [20, 'قنا', 'Qena'],
  [21, 'الأقصر', 'Luxor'],
  [22, 'أسوان', 'Aswan'],
  [23, 'البحر الأحمر', 'Red Sea'],
  [24, 'الوادي الجديد', 'New Valley'],
  [25, 'مطروح', 'Matrouh'],
  [26, 'شمال سيناء', 'North Sinai'],
  [27, 'جنوب سيناء', 'South Sinai'],
];

export const SPECIALTIES: Array<[string, string]> = [
  ['باطنة', 'Internal Medicine'],
  ['أطفال وحديثي الولادة', 'Pediatrics'],
  ['نساء وتوليد', 'Obstetrics and Gynecology'],
  ['جراحة عامة', 'General Surgery'],
  ['عظام', 'Orthopedics'],
  ['قلب وأوعية دموية', 'Cardiology'],
  ['جلدية', 'Dermatology'],
  ['أنف وأذن وحنجرة', 'Ear, Nose and Throat'],
  ['رمد', 'Ophthalmology'],
  ['مخ وأعصاب', 'Neurology'],
  ['نفسية', 'Psychiatry'],
  ['مسالك بولية', 'Urology'],
  ['كلى', 'Nephrology'],
  ['جهاز هضمي وكبد', 'Gastroenterology and Hepatology'],
  ['صدر', 'Pulmonology'],
  ['غدد صماء وسكر', 'Endocrinology and Diabetes'],
  ['أسنان', 'Dentistry'],
  ['روماتيزم', 'Rheumatology'],
  ['أورام', 'Oncology'],
  ['طب الأسرة', 'Family Medicine'],
  ['علاج طبيعي', 'Physical Therapy'],
  ['تغذية علاجية', 'Clinical Nutrition'],
];

export async function up(db: Kysely<any>): Promise<void> {
  await db
    .insertInto('governorates')
    .values(GOVERNORATES.map(([id, name_ar, name_en]) => ({ id, name_ar, name_en })))
    .execute();
  await db
    .insertInto('specialties')
    .values(SPECIALTIES.map(([name_ar, name_en]) => ({ name_ar, name_en })))
    .execute();
}

export async function down(db: Kysely<any>): Promise<void> {
  await db.deleteFrom('specialties').execute();
  await db.deleteFrom('governorates').execute();
}
