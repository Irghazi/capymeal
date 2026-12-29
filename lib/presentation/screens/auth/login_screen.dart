import 'package:material_ui/material_ui.dart';

import '../../../core/constants/asset_paths.dart';
import '../../../core/services/sound_haptic_service.dart';
import '../../../core/theme/capymeal_tokens.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../state/capymeal_session_controller.dart';
import '../../widgets/clay_components.dart';

/// Screen `01_Masuk` — Clean Bento Claymorphism Sign In.
class LoginScreen extends StatefulWidget {
  final CapyMealSessionController controller;
  final VoidCallback onNavigateRegister;
  final SoundHapticService? soundService;

  const LoginScreen({
    super.key,
    required this.controller,
    required this.onNavigateRegister,
    this.soundService,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _submitting = false;
  String? _emailError;
  String? _passwordError;
  String? _formError;

  SoundHapticService get _sfx =>
      widget.soundService ?? SoundHapticService.instance;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submitEmail() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    String? emailErr;
    String? passErr;
    if (!email.contains('@') || !email.contains('.')) {
      emailErr = 'Masukkan email yang valid';
    }
    if (password.length < 8) {
      passErr = 'Kata sandi minimal 8 karakter';
    }

    setState(() {
      _emailError = emailErr;
      _passwordError = passErr;
      _formError = null;
    });
    if (emailErr != null || passErr != null) return;

    setState(() => _submitting = true);
    try {
      await widget.controller.signInWithEmail(
        email: email,
        password: password,
      );
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _formError = e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _submitGoogle() async {
    setState(() {
      _formError = null;
      _submitting = true;
    });
    try {
      await widget.controller.signInWithGoogle();
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _formError = e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _openResetSheet() async {
    _sfx.playClick();
    final resetEmailCtrl = TextEditingController(text: _emailController.text);
    String? feedback;
    bool isError = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: CapyColors.bgCanvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.viewInsetsOf(sheetCtx).bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Atur ulang kata sandi',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: CapyColors.primaryForest,
                ),
              ),
              const SizedBox(height: 14),
              ClayInput(
                label: 'Email',
                controller: resetEmailCtrl,
                hintText: 'nama@email.com',
                keyboardType: TextInputType.emailAddress,
              ),
              if (feedback != null) ...[
                const SizedBox(height: 10),
                Text(
                  feedback!,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isError
                        ? CapyColors.alertText
                        : CapyColors.accentMoss,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              ClayButton(
                label: 'Kirim tautan reset',
                soundService: _sfx,
                onPressed: () async {
                  try {
                    await widget.controller
                        .sendPasswordReset(resetEmailCtrl.text);
                    setSheetState(() {
                      isError = false;
                      feedback = 'Tautan atur ulang sudah dikirim ke emailmu.';
                    });
                  } on AuthFailure catch (e) {
                    setSheetState(() {
                      isError = true;
                      feedback = e.message;
                    });
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
    resetEmailCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CapyColors.bgCanvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x2B314C3B),
                            offset: Offset(0, 10),
                            blurRadius: 18,
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: Image.asset(
                          AssetPaths.logo,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'CapyMeal',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: CapyColors.primaryForest,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 26),
                    ClayCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ClayInput(
                            label: 'Email',
                            controller: _emailController,
                            hintText: 'nama@email.com',
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            textInputAction: TextInputAction.next,
                            errorText: _emailError,
                            onChanged: (_) {
                              if (_emailError != null) {
                                setState(() => _emailError = null);
                              }
                            },
                          ),
                          const SizedBox(height: 14),
                          ClayInput(
                            label: 'Kata sandi',
                            controller: _passwordController,
                            hintText: 'Minimal 8 karakter',
                            obscureText: _obscurePassword,
                            autofillHints: const [AutofillHints.password],
                            textInputAction: TextInputAction.done,
                            errorText: _passwordError,
                            labelTrailing: GestureDetector(
                              onTap: _openResetSheet,
                              child: const Padding(
                                padding: EdgeInsets.symmetric(vertical: 4),
                                child: Text(
                                  'Lupa?',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: CapyColors.accentMoss,
                                  ),
                                ),
                              ),
                            ),
                            suffix: GestureDetector(
                              onTap: () {
                                _sfx.playClick();
                                setState(
                                  () => _obscurePassword = !_obscurePassword,
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 8,
                                ),
                                child: Text(
                                  _obscurePassword ? 'Lihat' : 'Tutup',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: CapyColors.textMuted,
                                  ),
                                ),
                              ),
                            ),
                            onChanged: (_) {
                              if (_passwordError != null) {
                                setState(() => _passwordError = null);
                              }
                            },
                          ),
                          if (_formError != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: CapyColors.alertBg,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                _formError!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: CapyColors.alertText,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          ClayButton(
                            label: 'Masuk',
                            isLoading: _submitting,
                            soundService: _sfx,
                            onPressed: _submitEmail,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: ClayButton(
                            label: 'Google',
                            variant: ClayButtonVariant.secondary,
                            soundService: _sfx,
                            leading: const _GoogleMonogram(),
                            onPressed: _submitting ? null : _submitGoogle,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ClayButton(
                            label: 'Daftar baru',
                            variant: ClayButtonVariant.secondary,
                            soundService: _sfx,
                            onPressed:
                                _submitting ? null : widget.onNavigateRegister,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GoogleMonogram extends StatelessWidget {
  const _GoogleMonogram();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: CapyColors.primaryForest,
        shape: BoxShape.circle,
      ),
      child: const Text(
        'G',
        style: TextStyle(
          color: CapyColors.bgCanvas,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
