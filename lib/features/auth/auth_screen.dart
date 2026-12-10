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
  bool register = false, forgot = false, busy = false, hidden = true;
  @override
  void dispose() {
    for (final c in [email, password, name, phone, confirmation]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    setState(() => busy = true);
    final auth = context.read<Repository>().client.auth;
    try {
      if (widget.recovery) {
        await auth.updateUser(UserAttributes(password: password.text));
        if (!mounted) return;
        context.read<SessionController>().finishRecovery();
        message(context, 'Đã đổi mật khẩu.');
      } else if (forgot) {
        await auth.resetPasswordForEmail(
          email.text.trim(),
          redirectTo: authRedirect,
        );
        if (mounted) {
          message(
            context,
            'Nếu email hợp lệ, bạn sẽ nhận được liên kết khôi phục.',
          );
        }
      } else if (register) {
        await auth.signUp(
          email: email.text.trim(),
          password: password.text,
          emailRedirectTo: authRedirect,
          data: {'full_name': name.text.trim(), 'phone': phone.text.trim()},
        );
        if (!mounted) return;
        message(
          context,
          'Đã gửi đăng ký. Kiểm tra email để xác thực tài khoản.',
        );
        setState(() => register = false);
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
    final title = widget.recovery
        ? 'Đặt mật khẩu mới'
        : forgot
        ? 'Khôi phục mật khẩu'
        : register
        ? 'Tạo tài khoản'
        : 'Chào bạn trở lại';
    return Scaffold(
      appBar: AppBar(title: const Text('HolaFood')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.ramen_dining,
                    color: Theme.of(context).colorScheme.primary,
                    size: 56,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    title,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  const Text('Khám phá hương vị Hòa Lạc cùng cộng đồng.'),
                  const SizedBox(height: 24),
                  if (register) ...[
                    TextFormField(
                      controller: name,
                      decoration: const InputDecoration(labelText: 'Họ và tên'),
                      validator: requiredText,
                      textCapitalization: TextCapitalization.words,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: phone,
                      decoration: const InputDecoration(
                        labelText: 'Số điện thoại (tùy chọn)',
                      ),
                      keyboardType: TextInputType.phone,
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (!widget.recovery) ...[
                    TextFormField(
                      controller: email,
                      decoration: const InputDecoration(labelText: 'Email'),
                      validator: emailError,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (!forgot) ...[
                    TextFormField(
                      controller: password,
                      obscureText: hidden,
                      validator: passwordError,
                      decoration: InputDecoration(
                        labelText: 'Mật khẩu',
                        suffixIcon: IconButton(
                          tooltip: hidden ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                          onPressed: () => setState(() => hidden = !hidden),
                          icon: Icon(
                            hidden
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (register || widget.recovery) ...[
                    TextFormField(
                      controller: confirmation,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Nhập lại mật khẩu',
                      ),
                      validator: (v) =>
                          v == password.text ? null : 'Mật khẩu chưa khớp.',
                    ),
                    const SizedBox(height: 16),
                  ],
                  FilledButton(
                    onPressed: busy ? null : submit,
                    child: Text(
                      busy
                          ? 'Đang xử lý…'
                          : widget.recovery
                          ? 'Lưu mật khẩu'
                          : forgot
                          ? 'Gửi liên kết'
                          : register
                          ? 'Đăng ký'
                          : 'Đăng nhập',
                    ),
                  ),
                  if (!widget.recovery) ...[
                    if (!register && !forgot)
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
                        icon: const Icon(Icons.login),
                        label: const Text('Tiếp tục với Google'),
                      ),
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => setState(() {
                              register = !register;
                              forgot = false;
                            }),
                      child: Text(
                        register
                            ? 'Đã có tài khoản? Đăng nhập'
                            : 'Chưa có tài khoản? Đăng ký',
                      ),
                    ),
                    if (!register)
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => setState(() => forgot = !forgot),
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
    );
  }
}
