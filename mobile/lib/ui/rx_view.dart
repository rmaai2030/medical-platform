import 'package:flutter/material.dart';

import '../clinic/models.dart';
import 'kit.dart';

/// One prescription's lines, as the patient, the doctor and the pharmacy see them.
class RxItemsView extends StatelessWidget {
  const RxItemsView({super.key, required this.rx, this.showDispensing = true});
  final Prescription rx;
  final bool showDispensing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in rx.items)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(item.name, textDirection: TextDirection.ltr, textAlign: TextAlign.right, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                      ),
                      if (item.manual) const StatusChip('مكتوب يدوياً', tone: Tone.warn),
                    ],
                  ),
                  if (item.ingredient.isNotEmpty)
                    Text('${item.ingredient} · ${item.form}', textDirection: TextDirection.ltr, textAlign: TextAlign.right, style: theme.textTheme.bodySmall),
                  const SizedBox(height: 6),
                  Text('${item.dose} · ${item.frequency} · لمدة ${item.duration}'),
                  if (item.instructions.isNotEmpty) Text(item.instructions, style: theme.textTheme.bodySmall),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      StatusChip(item.substitutionAllowed ? 'مسموح بالبديل' : 'بدون بديل', tone: item.substitutionAllowed ? Tone.neutral : Tone.warn),
                      StatusChip('الكمية: ${item.quantity}'),
                      if (showDispensing && item.dispensedQty > 0)
                        StatusChip('صُرف ${item.dispensedQty}${item.dispensedAs != null ? ' (${item.dispensedAs})' : ''}', tone: Tone.good),
                      if (showDispensing && item.unavailable && item.remaining > 0) const StatusChip('غير متوفر في الصيدلية', tone: Tone.bad),
                    ],
                  ),
                ],
              ),
            ),
          ),
        if (rx.notes.isNotEmpty)
          Card(
            child: ListTile(leading: const Icon(Icons.sticky_note_2_outlined), title: const Text('ملاحظات الطبيب'), subtitle: Text(rx.notes)),
          ),
      ],
    );
  }
}
