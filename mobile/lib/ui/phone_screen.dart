import 'package:flutter/material.dart';

import '../clinic/models.dart';
import '../core/phone.dart';
import '../data/models.dart';
import 'common.dart';
import 'kit.dart';
import 'otp_screen.dart';

class PhoneScreen extends StatefulWidget {
  const PhoneScreen({super.key});

  @override
  State<PhoneScreen> createState() => _PhoneScreenState();
}

class _PhoneScreenState extends State<PhoneScreen> {
  final _controller = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final phone = normalizeEgyptianMobile(_controller.text);
    if (phone == null) {
      setState(() => _error = 'اكتب رقم موبايل مصري صحيح من 11 رقماً، مثل 01012345678');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final session = SessionScope.of(context);
    try {
      final sent = await session.api.requestOtp(phone);
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OtpScreen(phone: phone, sent: sent)));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 32),
            Icon(Icons.health_and_safety_outlined, size: 72, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text('أهلاً بك', textAlign: TextAlign.center, style: theme.textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text(
              'ملفك الطبي ومواعيدك وروشتاتك في مكان واحد',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 40),
            Text('رقم الموبايل', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            TextField(
              key: const Key('phone-field'),
              controller: _controller,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              style: const TextStyle(fontSize: 20, letterSpacing: 1.2),
              autofillHints: const [AutofillHints.telephoneNumber],
              decoration: const InputDecoration(hintText: '01012345678', prefixIcon: Icon(Icons.phone_android)),
              onSubmitted: (_) => _submit(),
            ),
            ErrorText(_error),
            const SizedBox(height: 12),
            Text(
              'هنبعتلك رسالة فيها رمز من 6 أرقام',
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 24),
            BusyButton(key: const Key('send-otp'), label: 'إرسال الرمز', busy: _busy, onPressed: _submit),
            if (SessionScope.of(context).isDemo) const _DemoAccounts(),
          ],
        ),
      ),
    );
  }
}


/// Demo only: ready-made accounts for every role, opened in one tap.
class _DemoAccounts extends StatelessWidget {
  const _DemoAccounts();

  IconData _icon(Role r) => switch (r) {
        Role.patient => Icons.person_outline,
        Role.doctor => Icons.medical_services_outlined,
        Role.pharmacy => Icons.local_pharmacy_outlined,
        Role.lab => Icons.science_outlined,
        Role.radiology => Icons.monitor_heart_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final accounts = ClinicScope.of(context).accounts.where((a) => a.phone.startsWith('+2010000000')).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 32),
        Row(children: [
          const Expanded(child: Divider()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text('أو جرّب بحساب جاهز', style: Theme.of(context).textTheme.titleSmall),
          ),
          const Expanded(child: Divider()),
        ]),
        const SizedBox(height: 4),
        Text(
          'كل الحسابات والبيانات وهمية. ادخل بحساب، وبعدين بدّل من القائمة أعلى الشاشة لتجرب الدورة كاملة.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        for (final a in accounts)
          Card(
            child: ListTile(
              key: Key('demo-${a.phone}'),
              leading: Icon(_icon(a.role), color: Theme.of(context).colorScheme.primary),
              title: Text(a.displayName),
              subtitle: Text(a.role.label),
              trailing: const Icon(Icons.login),
              onTap: () => session.quickLogin(a.phone),
            ),
          ),
      ],
    );
  }
}
