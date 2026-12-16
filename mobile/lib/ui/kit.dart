import 'package:flutter/material.dart';

import '../clinic/models.dart';
import '../clinic/store.dart';
import 'common.dart';

/// Gives every screen access to the clinical data.
class ClinicScope extends InheritedNotifier<ClinicStore> {
  const ClinicScope({super.key, required ClinicStore store, required super.child}) : super(notifier: store);

  static ClinicStore of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ClinicScope>()!.notifier!;
}

/// The logged-in account's entry in the clinical data.
Account currentAccount(BuildContext context) {
  final phone = SessionScope.of(context).me!.phone;
  return ClinicScope.of(context).accountByPhone(phone)!;
}

/// The patient record the app is showing: the account's own, or a family member's.
String activePatientId(BuildContext context) {
  final acc = currentAccount(context);
  return acc.activePatientId ?? acc.patientId!;
}

/// One to five stars, read-only or tappable.
class Stars extends StatelessWidget {
  const Stars(this.value, {super.key, this.size = 18, this.onTap});
  final double value;
  final double size;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFE0A100);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          InkWell(
            key: onTap == null ? null : Key('star-$i'),
            onTap: onTap == null ? null : () => onTap!(i),
            child: Padding(
              padding: EdgeInsets.all(onTap == null ? 0 : 4),
              child: Icon(
                value >= i ? Icons.star_rounded : (value >= i - 0.5 ? Icons.star_half_rounded : Icons.star_outline_rounded),
                color: gold,
                size: size,
              ),
            ),
          ),
      ],
    );
  }
}

const _weekdays = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
const _months = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];

String fmtTime(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'ص' : 'م'}';
}

String fmtDay(DateTime t) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final d = DateTime(t.year, t.month, t.day);
  final diff = d.difference(today).inDays;
  if (diff == 0) return 'اليوم';
  if (diff == 1) return 'بكرة';
  if (diff == -1) return 'امبارح';
  return '${_weekdays[t.weekday - 1]} ${t.day} ${_months[t.month - 1]}';
}

String fmtDate(DateTime t) => '${t.day} ${_months[t.month - 1]} ${t.year}';

String fmtDayTime(DateTime t) => '${fmtDay(t)} · ${fmtTime(t)}';

/// App-bar menu on every home screen: switch account, reset demo data, log out.
class AccountMenu extends StatelessWidget {
  const AccountMenu({super.key});

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    return PopupMenuButton<String>(
      key: const Key('menu'),
      icon: const Icon(Icons.account_circle_outlined),
      onSelected: (v) {
        if (v == 'logout') session.logout();
        if (v == 'reset') {
          ClinicScope.of(context).reset();
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('رجعت البيانات التجريبية لأولها')));
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          enabled: false,
          child: Text(session.me?.displayName ?? '', style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
        const PopupMenuItem(value: 'logout', child: Text('تسجيل الخروج')),
        if (session.isDemo) const PopupMenuItem(value: 'reset', child: Text('إعادة البيانات التجريبية')),
      ],
    );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.label, {super.key, this.tone = Tone.neutral});
  final String label;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      Tone.good => (const Color(0xFFDDF3E4), const Color(0xFF1B6B3A)),
      Tone.warn => (const Color(0xFFFFF0CF), const Color(0xFF7A5300)),
      Tone.bad => (const Color(0xFFFCE1DE), const Color(0xFF9B2C20)),
      Tone.info => (const Color(0xFFDDEFF1), const Color(0xFF0B5D64)),
      Tone.neutral => (const Color(0xFFEDEFF0), const Color(0xFF444B4C)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: TextStyle(color: fg, fontSize: 13, fontWeight: FontWeight.w600)),
    );
  }
}

enum Tone { good, warn, bad, info, neutral }

Tone rxTone(RxStatus s) => switch (s) {
      RxStatus.fresh => Tone.info,
      RxStatus.opened => Tone.info,
      RxStatus.partial => Tone.warn,
      RxStatus.dispensed => Tone.good,
      RxStatus.expired => Tone.neutral,
      RxStatus.cancelled => Tone.bad,
    };

Tone orderTone(OrderStatus s) => switch (s) {
      OrderStatus.resultReady || OrderStatus.completed => Tone.good,
      OrderStatus.cancelled => Tone.bad,
      OrderStatus.fresh => Tone.info,
      _ => Tone.warn,
    };

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Row(
        children: [
          Expanded(child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ),
    );
  }
}

/// Shows a store rule's refusal (StateError) as a message instead of crashing.
void runGuarded(BuildContext context, void Function() action, {String? success}) {
  try {
    action();
    if (success != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(success)));
  } on StateError catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message), backgroundColor: Theme.of(context).colorScheme.error));
  }
}

/// A plain dialog that asks for one line or a few lines of text.
Future<String?> askText(BuildContext context, {required String title, String hint = '', int lines = 1}) {
  final c = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(controller: c, autofocus: true, minLines: lines, maxLines: lines == 1 ? 1 : lines + 4, decoration: InputDecoration(hintText: hint)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('حفظ')),
      ],
    ),
  );
}

class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 110, child: Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
