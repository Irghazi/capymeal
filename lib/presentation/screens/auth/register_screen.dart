import 'package:material_ui/material_ui.dart';

import '../../../core/constants/asset_paths.dart';
import '../../../core/services/sound_haptic_service.dart';
import '../../../core/theme/capymeal_tokens.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../state/capymeal_session_controller.dart';
import '../../widgets/clay_components.dart';

/// Evaluates password strength on a 0..4 scale per PRD 3.1.
class PasswordStrength {
  final int score;
  final String label;
  final Color color;

  const PasswordStrength({
    required this.score,
    required this.label,
    required this.color,
  });

  static PasswordStrength evaluate(String password) {
    if (password.isEmpty) {
      return const PasswordStrength(
        score: 0,
        label: 'Belum diisi',
        color: CapyColors.borderHairline,
      );
    }
    var score = 0;
    if (password.length >= 8) score++;
    if (RegExp(r'[A-Z]').hasMatch(password) &&
        RegExp(r'[a-z]').hasMatch(password)) {
      score++;
    }
    if (RegExp(r'[0-9]').hasMatch(password)) score++;
    if (password.length >= 12 || RegExp(r'[^A-Za-z0-9]').hasMatch(password)) {
      score++;
    }
    if (score == 0) score = 1;

    return switch (score) {
      1 => const PasswordStrength(
          score: 1,
          label: 'Lemah',
          color: CapyColors.alertAccent,
        ),
      2 => const PasswordStrength(
          score: 2,
          label: 'Cukup',
          color: CapyColors.recoveryAccent,
        ),
      3 => const PasswordStrength(
          score: 3,
          label: 'Sedang',
          color: CapyColors.accentMoss,
        ),
      _ => const PasswordStrength(
          score: 4,
          label: 'Kuat',
          color: CapyColors.primaryForest,
        ),
    };
  }
}

/// Screen `02_Daftar` — Clean Bento Claymorphism Sign Up.
class RegisterScreen extends StatefulWidget {
  final CapyMealSessionController controller;
  final VoidCallback onNavigateLogin;
  final SoundHapticService? soundService;

  const RegisterScreen({
    super.key,
    required this.controller,
    required this.onNavigateLogin,
    this.soundService,
  });

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _obscurePassword = true;
  bool _submitting = false;
  String? _nameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmError;
  String? _formError;

  SoundHapticService get _sfx =>
      widget.soundService ?? SoundHapticService.instance;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submitRegister() async {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final confirm = _confirmController.text;

    String? nameErr;
    String? emailErr;
    String? passErr;
    String? confirmErr;

    if (name.length < 2) nameErr = 'Nama minimal 2 karakter';
    if (!email.contains('@') || !email.contains('.')) {
      emailErr = 'Masukkan email yang valid';
    }
    if (password.length < 8) passErr = 'Kata sandi minimal 8 karakter';
    if (confirm != password) confirmErr = 'Kata sandi belum sama';

    setState(() {
      _nameError = nameErr;
      _emailError = emailErr;
      _passwordError = passErr;
      _confirmError = confirmErr;
      _formError = null;
    });
    if (nameErr != null ||
        emailErr != null ||
        passErr != null ||
        confirmErr != null) {
      return;
    }

    setState(() => _submitting = true);
    try {
      await widget.controller.signUpWithEmail(
        fullName: name,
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

  @override
  Widget build(BuildContext context) {
    final strength = PasswordStrength.evaluate(_passwordController.text);

    return Scaffold(
      backgroundColor: CapyColors.bgCanvas,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _ClayBackButton(
                          soundService: _sfx,
                          onTap: widget.onNavigateLogin,
                        ),
                        const Text(
                          'Buat Akun',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: CapyColors.primaryForest,
                          ),
                        ),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.asset(
                            AssetPaths.logo,
                            width: 38,
                            height: 38,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    ClayCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ClayInput(
                            label: 'Nama',
                            controller: _nameController,
                            hintText: 'Nama lengkap',
                            autofillHints: const [AutofillHints.name],
                            textInputAction: TextInputAction.next,
                            errorText: _nameError,
                            onChanged: (_) {
                              if (_nameError != null) {
                                setState(() => _nameError = null);
                              }
                            },
                          ),
                          const SizedBox(height: 12),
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
                          const SizedBox(height: 12),
                          ClayInput(
                            label: 'Kata sandi',
                            controller: _passwordController,
                            hintText: 'Minimal 8 karakter',
                            obscureText: _obscurePassword,
                            autofillHints: const [AutofillHints.newPassword],
                            textInputAction: TextInputAction.next,
                            errorText: _passwordError,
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
                            onChanged: (_) => setState(() {
                              _passwordError = null;
                            }),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              for (var i = 1; i <= 4; i++) ...[
                                Expanded(
                                  child: AnimatedContainer(
                                    duration: CapyMotion.resolve(
                                      context,
                                      CapyMotion.fast,
                                    ),
                                    height: 5,
                                    decoration: BoxDecoration(
                                      color: i <= strength.score
                                          ? strength.color
                                          : CapyColors.borderHairline,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  ),
                                ),
                                if (i < 4) const SizedBox(width: 5),
                              ],
                              const SizedBox(width: 10),
                              Text(
                                strength.label,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: strength.score == 0
                                      ? CapyColors.textMuted
                                      : strength.color,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ClayInput(
                            label: 'Ulangi kata sandi',
                            controller: _confirmController,
                            hintText: 'Ketik ulang kata sandi',
                            obscureText: _obscurePassword,
                            autofillHints: const [AutofillHints.newPassword],
                            textInputAction: TextInputAction.done,
                            errorText: _confirmError,
                            onChanged: (_) {
                              if (_confirmError != null) {
                                setState(() => _confirmError = null);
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
                            label: 'Buat Akun',
                            isLoading: _submitting,
                            soundService: _sfx,
                            onPressed: _submitRegister,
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
                            onPressed: _submitting ? null : _submitGoogle,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ClayButton(
                            label: 'Sudah punya akun',
                            variant: ClayButtonVariant.secondary,
                            soundService: _sfx,
                            onPressed:
                                _submitting ? null : widget.onNavigateLogin,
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

class _ClayBackButton extends StatelessWidget {
  final VoidCallback onTap;
  final SoundHapticService soundService;

  const _ClayBackButton({
    required this.onTap,
    required this.soundService,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Kembali',
      child: ClayPressable(
        soundService: soundService,
        pressedScale: 0.9,
        pressedTranslateY: 2.0,
        onTap: onTap,
        builder: (_, pressed) => Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: pressed
                ? CapyColors.borderHairline
                : CapyColors.surfaceRaised,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xCCFFFFFF)),
          ),
          child: const Icon(
            Icons.chevron_left_rounded,
            color: CapyColors.primaryForest,
            size: 24,
          ),
        ),
      ),
    );
  }
}
