import 'package:flutter/material.dart';

import '../core/phone.dart';
import '../data/models.dart';
import 'common.dart';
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
          ],
        ),
      ),
    );
  }
}
