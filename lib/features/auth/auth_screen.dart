import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/models.dart';
import '../../core/repository.dart';
import '../../core/session_controller.dart';
import '../../core/widgets.dart';

const authRedirect = 'com.prm393.holafood://auth-callback';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, this.recovery = false});
  final bool recovery;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController();
  final password = TextEditingController();
  final name = TextEditingController();
  final phone = TextEditingController();
  final confirmation = TextEditingController();
  final otp = TextEditingController();
  bool register = false,
      signupOtpSent = false,
      forgot = false,
      otpSent = false,
      busy = false,
      hidden = true;

  @override
  void dispose() {
    for (final c in [email, password, name, phone, confirmation, otp]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _sendOtp() async {
    setState(() => busy = true);
    final auth = context.read<Repository>().client.auth;
    try {
      await auth.resetPasswordForEmail(email.text.trim());
      if (!mounted) return;
      otp.clear();
      password.clear();
      confirmation.clear();
      setState(() => otpSent = true);
      message(
        context,
        'Đã gửi mã xác nhận về email. Kiểm tra hộp thư (hoặc thư rác).',
      );
    } catch (error) {
      if (mounted) message(context, readableError(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _resendSignupOtp() async {
    setState(() => busy = true);
    final auth = context.read<Repository>().client.auth;
    try {
      await auth.resend(type: OtpType.signup, email: email.text.trim());
      if (!mounted) return;
      otp.clear();
      message(
        context,
        'Đã gửi lại mã xác nhận về email.',
      );
    } catch (error) {
      if (mounted) message(context, readableError(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    if (forgot && !otpSent) {
      await _sendOtp();
      return;
    }
    setState(() => busy = true);
    final auth = context.read<Repository>().client.auth;
    try {
      if (widget.recovery) {
        final session = context.read<SessionController>();
        final messenger = ScaffoldMessenger.of(context);
        await auth.updateUser(UserAttributes(password: password.text));
        session.finishRecovery();
        await session.refresh();
        messenger.showSnackBar(
          const SnackBar(content: Text('Đã đổi mật khẩu thành công.')),
        );
        if (mounted && Navigator.of(context).canPop()) Navigator.pop(context);
      } else if (forgot && otpSent) {
        final session = context.read<SessionController>();
        final messenger = ScaffoldMessenger.of(context);
        await auth.verifyOTP(
          type: OtpType.recovery,
          email: email.text.trim(),
          token: otp.text.trim(),
        );
        session.startRecovery();
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Xác thực thành công! Hãy đặt mật khẩu mới.'),
          ),
        );
      } else if (register && signupOtpSent) {
        final session = context.read<SessionController>();
        final messenger = ScaffoldMessenger.of(context);
        await auth.verifyOTP(
          type: OtpType.signup,
          email: email.text.trim(),
          token: otp.text.trim(),
        );
        await session.refresh();
        messenger.showSnackBar(
          const SnackBar(content: Text('Xác thực tài khoản thành công!')),
        );
        if (mounted && Navigator.of(context).canPop()) Navigator.pop(context);
      } else if (register) {
        final session = context.read<SessionController>();
        final response = await auth.signUp(
          email: email.text.trim(),
          password: password.text,
          data: {'full_name': name.text.trim(), 'phone': phone.text.trim()},
        );
        if (!mounted) return;
        if (response.session != null) {
          await session.refresh();
          if (!mounted) return;
          message(context, 'Đăng ký thành công!');
          if (Navigator.of(context).canPop()) Navigator.pop(context);
        } else {
          otp.clear();
          setState(() => signupOtpSent = true);
          message(
            context,
            'Đã gửi mã xác nhận về email. Kiểm tra hộp thư (hoặc thư rác).',
          );
        }
      } else {
        await auth.signInWithPassword(
          email: email.text.trim(),
          password: password.text,
        );
        if (!mounted) return;
        await context.read<SessionController>().refresh();
        if (mounted && Navigator.of(context).canPop()) Navigator.pop(context);
      }
    } catch (error) {
      if (mounted) message(context, readableError(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final waitingOtp = (forgot && otpSent) || (register && signupOtpSent);
    final title = widget.recovery
        ? 'Đặt mật khẩu mới'
        : forgot
        ? (otpSent ? 'Nhập mã xác nhận' : 'Khôi phục mật khẩu')
        : register
        ? (signupOtpSent ? 'Xác thực email' : 'Tạo tài khoản')
        : 'Chào bạn trở lại';
    final showPasswordFields = !forgot && !waitingOtp;
    final showConfirmField = (register && !signupOtpSent) || widget.recovery;

    return Scaffold(
      appBar: AppBar(title: const Text('HolaFood')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Form(
                  key: form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: scheme.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Icon(
                            forgot || widget.recovery
                                ? Icons.lock_reset_rounded
                                : register && signupOtpSent
                                ? Icons.mark_email_read_outlined
                                : Icons.ramen_dining_rounded,
                            color: scheme.primary,
                            size: 40,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.recovery
                            ? 'Nhập mật khẩu mới cho tài khoản của bạn.'
                            : forgot && otpSent
                            ? 'Nhập mã xác nhận đã gửi tới ${email.text.trim()}.'
                            : forgot
                            ? 'Nhập email tài khoản của bạn để nhận mã khôi phục.'
                            : register && signupOtpSent
                            ? 'Nhập mã xác nhận đã gửi tới ${email.text.trim()} để hoàn tất đăng ký.'
                            : 'Khám phá hương vị Hòa Lạc cùng cộng đồng.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 22),
                      if (register && !signupOtpSent) ...[
                        TextFormField(
                          controller: name,
                          maxLength: 120,
                          decoration: const InputDecoration(
                            labelText: 'Họ và tên',
                            prefixIcon: Icon(Icons.person_outline_rounded),
                            counterText: '',
                          ),
                          validator: fullNameError,
                          textCapitalization: TextCapitalization.words,
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: phone,
                          decoration: const InputDecoration(
                            labelText: 'Số điện thoại (tùy chọn)',
                            prefixIcon: Icon(Icons.phone_outlined),
                            counterText: '',
                          ),
                          keyboardType: TextInputType.phone,
                          maxLength: 10,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(10),
                          ],
                          validator: (v) => phoneError(v),
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (!widget.recovery && !waitingOtp) ...[
                        TextFormField(
                          controller: email,
                          maxLength: 254,
                          decoration: const InputDecoration(
                            labelText: 'Email',
                            prefixIcon: Icon(Icons.mail_outline_rounded),
                            counterText: '',
                          ),
                          validator: emailError,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email],
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (waitingOtp) ...[
                        TextFormField(
                          controller: otp,
                          keyboardType: TextInputType.number,
                          maxLength: 10,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 4,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(10),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Mã xác nhận (OTP)',
                            hintText: 'Nhập mã từ email',
                            prefixIcon: Icon(Icons.pin_outlined),
                            counterText: '',
                          ),
                          validator: (v) =>
                              RegExp(r'^\d{6,10}$').hasMatch(v?.trim() ?? '')
                              ? null
                              : 'Nhập mã xác nhận (6–10 chữ số).',
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (showPasswordFields) ...[
                        TextFormField(
                          controller: password,
                          obscureText: hidden,
                          maxLength: 72,
                          validator: passwordError,
                          decoration: InputDecoration(
                            labelText: widget.recovery
                                ? 'Mật khẩu mới'
                                : 'Mật khẩu',
                            prefixIcon: const Icon(Icons.lock_outline_rounded),
                            counterText: '',
                            suffixIcon: IconButton(
                              tooltip:
                                  hidden ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                              onPressed: () =>
                                  setState(() => hidden = !hidden),
                              icon: Icon(
                                hidden
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (showConfirmField) ...[
                        TextFormField(
                          controller: confirmation,
                          obscureText: true,
                          maxLength: 72,
                          decoration: const InputDecoration(
                            labelText: 'Nhập lại mật khẩu',
                            prefixIcon: Icon(Icons.lock_reset_rounded),
                            counterText: '',
                          ),
                          validator: (v) => (v == null || v.isEmpty)
                              ? 'Vui lòng nhập lại mật khẩu.'
                              : v == password.text
                              ? null
                              : 'Mật khẩu chưa khớp.',
                        ),
                        const SizedBox(height: 14),
                      ],
                      FilledButton(
                        onPressed: busy ? null : submit,
                        child: Text(
                          busy
                              ? 'Đang xử lý…'
                              : widget.recovery
                              ? 'Lưu mật khẩu'
                              : forgot
                              ? (otpSent
                                    ? 'Xác nhận mã'
                                    : 'Gửi mã xác nhận')
                              : register
                              ? (signupOtpSent
                                    ? 'Xác nhận & hoàn tất'
                                    : 'Đăng ký')
                              : 'Đăng nhập',
                        ),
                      ),
                      if (register && signupOtpSent) ...[
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            TextButton(
                              onPressed: busy ? null : _resendSignupOtp,
                              child: const Text('Gửi lại mã'),
                            ),
                            TextButton(
                              onPressed: busy
                                  ? null
                                  : () => setState(() {
                                      register = false;
                                      signupOtpSent = false;
                                      otp.clear();
                                    }),
                              child: const Text('Quay lại đăng nhập'),
                            ),
                          ],
                        ),
                      ],
                      if (forgot && otpSent) ...[
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            TextButton(
                              onPressed: busy ? null : _sendOtp,
                              child: const Text('Gửi lại mã'),
                            ),
                            TextButton(
                              onPressed: busy
                                  ? null
                                  : () => setState(() {
                                      otpSent = false;
                                      otp.clear();
                                    }),
                              child: const Text('Đổi email khác'),
                            ),
                          ],
                        ),
                      ],
                      if (widget.recovery && !Navigator.of(context).canPop()) ...[
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: busy
                              ? null
                              : () => context.read<SessionController>().signOut(),
                          child: const Text('Hủy và đăng xuất'),
                        ),
                      ],
                      if (!widget.recovery) ...[
                        if (!register && !forgot) ...[
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: busy
                                ? null
                                : () async {
                                    await perform(
                                      context,
                                      () async {
                                        await context
                                            .read<Repository>()
                                            .client
                                            .auth
                                            .signInWithOAuth(
                                              OAuthProvider.google,
                                              redirectTo: authRedirect,
                                            );
                                      },
                                      success:
                                          'Tiếp tục đăng nhập trong trình duyệt.',
                                    );
                                  },
                            icon: const Icon(Icons.login_rounded),
                            label: const Text('Tiếp tục với Google'),
                          ),
                        ],
                        const SizedBox(height: 10),
                        if (!forgot && !waitingOtp)
                          TextButton(
                            onPressed: busy
                                ? null
                                : () => setState(() {
                                    register = !register;
                                    signupOtpSent = false;
                                    forgot = false;
                                    otpSent = false;
                                  }),
                            child: Text(
                              register
                                  ? 'Đã có tài khoản? Đăng nhập'
                                  : 'Chưa có tài khoản? Đăng ký',
                            ),
                          ),
                        if (!register && !waitingOtp)
                          TextButton(
                            onPressed: busy
                                ? null
                                : () => setState(() {
                                    forgot = !forgot;
                                    otpSent = false;
                                    otp.clear();
                                  }),
                            child: Text(
                              forgot ? 'Quay lại đăng nhập' : 'Quên mật khẩu?',
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
