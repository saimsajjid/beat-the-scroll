import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/bottom_padding.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../state/auth_controller.dart';
import '../widgets/focus_mascot.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.authController});

  final AuthController authController;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isRegisterMode = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _setMode(bool register) {
    if (_isRegisterMode == register || widget.authController.isBusy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    AppHaptics.selection();
    widget.authController.clearError();
    _formKey.currentState?.reset();
    setState(() => _isRegisterMode = register);
  }

  Future<void> _submit() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    AppHaptics.light();
    final bool ok;
    if (_isRegisterMode) {
      ok = await widget.authController.register(
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
    } else {
      ok = await widget.authController.signIn(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
    }

    if (ok) {
      TextInput.finishAutofillContext();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: widget.authController,
          builder: (context, _) {
            final busy = widget.authController.isBusy;
            final error = widget.authController.errorMessage;

            final bottomPad = BottomPadding.of(context, minimum: 28);

            return LayoutBuilder(
              builder: (context, constraints) {
                return Scrollbar(
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.fromLTRB(24, 16, 24, bottomPad),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: (constraints.maxHeight - 16 - bottomPad)
                            .clamp(0.0, double.infinity),
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Visually Centered Brand & Title
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  FocusMascot(
                                    size: 54,
                                    mood: _isRegisterMode
                                        ? MascotMood.celebrating
                                        : MascotMood.idle,
                                  ),
                                  const SizedBox(height: 10),
                                  const BrandWordmark(fontSize: 25),
                                  const SizedBox(height: 20),
                                  AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 200),
                                    switchInCurve: Curves.easeOutCubic,
                                    child: Column(
                                      key: ValueKey(_isRegisterMode),
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        Text(
                                          _isRegisterMode
                                              ? 'Create your account'
                                              : 'Sign in',
                                          textAlign: TextAlign.center,
                                          style: Theme.of(context)
                                              .textTheme
                                              .displayLarge,
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          _isRegisterMode
                                              ? 'Save your focus sessions, streaks, and favourite study places.'
                                              : 'Pick up your study streak and saved spots.',
                                          textAlign: TextAlign.center,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                color: AppColors.textMuted,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 24),

                    // Animated Sliding Switcher
                    _AuthModeSlider(
                      isRegister: _isRegisterMode,
                      enabled: !busy,
                      onChanged: _setMode,
                    ),
                    const SizedBox(height: 20),

                    if (error != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.dangerSoft,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.danger,
                            width: 1.5,
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              color: AppColors.danger,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                error,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      color: AppColors.danger,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Clean Borderless Form directly on canvas
                    AutofillGroup(
                      onDisposeAction: AutofillContextAction.cancel,
                      child: Form(
                        key: _formKey,
                        child: AnimatedSize(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topCenter,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_isRegisterMode) ...[
                                TextFormField(
                                  controller: _nameController,
                                  enabled: !busy,
                                  maxLength: 50,
                                  textCapitalization: TextCapitalization.words,
                                  keyboardType: TextInputType.name,
                                  autofillHints: const [AutofillHints.name],
                                  autocorrect: false,
                                  textInputAction: TextInputAction.next,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.deny(
                                      RegExp('[0-9]'),
                                    ),
                                    FilteringTextInputFormatter.deny(
                                      RegExp(r'^\s'),
                                    ),
                                    FilteringTextInputFormatter.deny(
                                      RegExp(r'\s\s'),
                                      replacementString: ' ',
                                    ),
                                  ],
                                  decoration: const InputDecoration(
                                    labelText: 'Full name',
                                    counterText: '',
                                    prefixIcon: Icon(
                                      Icons.person_outline_rounded,
                                    ),
                                  ),
                                  validator: (value) {
                                    if (!_isRegisterMode) return null;
                                    if (value == null ||
                                        value.trim().length < 2) {
                                      return 'Enter your name (at least 2 letters).';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 14),
                              ],
                              TextFormField(
                                controller: _emailController,
                                enabled: !busy,
                                keyboardType: TextInputType.emailAddress,
                                autofillHints: const [
                                  AutofillHints.username,
                                  AutofillHints.email,
                                ],
                                autocorrect: false,
                                textInputAction: TextInputAction.next,
                                decoration: const InputDecoration(
                                  labelText: 'Email address',
                                  prefixIcon: Icon(Icons.mail_outline_rounded),
                                ),
                                validator: (value) {
                                  final text = value?.trim() ?? '';
                                  if (text.isEmpty ||
                                      !text.contains('@') ||
                                      !text.contains('.')) {
                                    return 'Enter a valid email address.';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _passwordController,
                                enabled: !busy,
                                obscureText: _obscurePassword,
                                autofillHints: [
                                  _isRegisterMode
                                      ? AutofillHints.newPassword
                                      : AutofillHints.password,
                                ],
                                autocorrect: false,
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) => _submit(),
                                decoration: InputDecoration(
                                  labelText: 'Password',
                                  prefixIcon: const Icon(
                                    Icons.lock_outline_rounded,
                                  ),
                                  suffixIcon: IconButton(
                                    tooltip: _obscurePassword
                                        ? 'Show password'
                                        : 'Hide password',
                                    onPressed: () {
                                      setState(() {
                                        _obscurePassword = !_obscurePassword;
                                      });
                                    },
                                    icon: Icon(
                                      _obscurePassword
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                  ),
                                ),
                                validator: (value) {
                                  if (value == null || value.length < 6) {
                                    return 'Password must be at least 6 characters.';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 22),
                              SizedBox(
                                height: 52,
                                child: FilledButton(
                                  onPressed: busy ? null : _submit,
                                  child: busy
                                      ? const SizedBox(
                                          height: 20,
                                          width: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              _isRegisterMode
                                                  ? 'Create Account'
                                                  : 'Sign In',
                                            ),
                                            const SizedBox(width: 8),
                                            const Icon(
                                              Icons.arrow_forward_rounded,
                                              size: 18,
                                            ),
                                          ],
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Center(
                      child: TextButton(
                        onPressed: busy
                            ? null
                            : () => _setMode(!_isRegisterMode),
                        child: Text(
                          _isRegisterMode
                              ? 'Already have an account? Sign in'
                              : 'New to Beat The Scroll? Create account',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
},
        ),
      ),
    );
  }
}

class _AuthModeSlider extends StatelessWidget {
  const _AuthModeSlider({
    required this.isRegister,
    required this.enabled,
    required this.onChanged,
  });

  final bool isRegister;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    const padding = 4.0;
    const height = 46.0;

    return Container(
      height: height,
      padding: const EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: AppColors.surfaceGrey,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.lineGrey, width: 1.5),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segmentWidth = constraints.maxWidth / 2;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                left: isRegister ? segmentWidth : 0,
                top: 0,
                bottom: 0,
                width: segmentWidth,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.ink,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: _ModeLabel(
                      label: 'Sign In',
                      selected: !isRegister,
                      onTap: enabled ? () => onChanged(false) : null,
                    ),
                  ),
                  Expanded(
                    child: _ModeLabel(
                      label: 'Create Account',
                      selected: isRegister,
                      onTap: enabled ? () => onChanged(true) : null,
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ModeLabel extends StatelessWidget {
  const _ModeLabel({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Center(
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 160),
          style: Theme.of(context).textTheme.labelLarge!.copyWith(
                fontSize: 13,
                color: selected ? Colors.white : AppColors.textMuted,
              ),
          child: Text(label),
        ),
      ),
    );
  }
}
