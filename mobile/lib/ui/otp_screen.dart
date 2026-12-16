import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/phone.dart';
import '../data/models.dart';
import 'common.dart';

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key, required this.phone, required this.sent});
  final String phone;
  final OtpSent sent;

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _controller = TextEditingController();
  late OtpSent _sent = widget.sent;
  Timer? _timer;
  int _resendIn = 0;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _startCountdown(_sent.resendAfterSeconds);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _startCountdown(int seconds) {
    _timer?.cancel();
    setState(() => _resendIn = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _resendIn = _resendIn > 0 ? _resendIn - 1 : 0);
      if (_resendIn == 0) t.cancel();
    });
  }

  Future<void> _verify() async {
    final code = _controller.text.trim();
    if (code.length != 6) {
      setState(() => _error = 'الرمز 6 أرقام');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final session = SessionScope.of(context);
    final navigator = Navigator.of(context);
    try {
      await session.verify(widget.phone, code);
      // The root screen now follows the session; drop the login screens.
      navigator.popUntil((route) => route.isFirst);
    } on ApiException catch (e) {
      if (!mounted) return;
      final left = e.details['attemptsLeft'];
      setState(() {
        _error = left is int && left > 0 ? '${e.message}. باقي $left محاولات' : e.message;
        _controller.clear();
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    setState(() => _error = null);
    try {
      final sent = await SessionScope.of(context).api.requestOtp(widget.phone);
      if (!mounted) return;
      setState(() => _sent = sent);
      _startCountdown(sent.resendAfterSeconds);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('أرسلنا رمزاً جديداً')));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
      final retry = e.details['retryAfterSeconds'];
      if (retry is int) _startCountdown(retry);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('رمز التحقق')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text('اكتب الرمز اللي وصلك في رسالة على', textAlign: TextAlign.center, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 4),
            Text(
              formatLocalPhone(widget.phone),
              textAlign: TextAlign.center,
              textDirection: TextDirection.ltr,
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            if (_sent.demoCode != null) ...[
              const SizedBox(height: 16),
              Card(
                color: const Color(0xFFFFF4D6),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    'الرمز التجريبي: ${_sent.demoCode}',
                    key: const Key('demo-code'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
            TextField(
              key: const Key('otp-field'),
              controller: _controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              textDirection: TextDirection.ltr,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              autofillHints: const [AutofillHints.oneTimeCode],
              style: const TextStyle(fontSize: 28, letterSpacing: 12, fontWeight: FontWeight.w600),
              decoration: const InputDecoration(counterText: '', hintText: '------'),
              onChanged: (v) {
                if (v.length == 6 && !_busy) _verify();
              },
            ),
            ErrorText(_error),
            const SizedBox(height: 24),
            BusyButton(key: const Key('verify-otp'), label: 'تأكيد', busy: _busy, onPressed: _verify),
            const SizedBox(height: 12),
            TextButton(
              key: const Key('resend-otp'),
              onPressed: _resendIn == 0 ? _resend : null,
              child: Text(_resendIn == 0 ? 'إعادة إرسال الرمز' : 'إعادة الإرسال بعد $_resendIn ثانية'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('تغيير رقم الموبايل'),
            ),
          ],
        ),
      ),
    );
  }
}
