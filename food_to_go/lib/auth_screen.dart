import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'account_type.dart';
import 'home_screen.dart';
import 'services/app_data.dart';

bool isUsjrEmail(String email) =>
    email.trim().toLowerCase().endsWith('@usjr.edu.ph');

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    required this.supabaseConfigured,
    required this.appData,
  });

  final bool supabaseConfigured;
  final AppData appData;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _stallNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  StreamSubscription<AuthState>? _authSubscription;

  bool _creatingAccount = false;
  bool _loading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmation = true;
  bool _requestingReset = false;
  bool _resettingPassword = false;

  String? get _authRedirect {
    if (kIsWeb) return Uri.base.origin;
    if (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS) {
      return 'foodtogo://auth/callback';
    }
    return null;
  }

  AccountType _selectedType = AccountType.regular;
  User? _user;

  String? _error;
  String? _success;

  @override
  void initState() {
    super.initState();

    if (widget.supabaseConfigured) {
      final auth = Supabase.instance.client.auth;
      _user = auth.currentUser;
      unawaited(_loadUserData(_user));

      _authSubscription = auth.onAuthStateChange.listen((state) {
        if (!mounted) return;
        final user = state.session?.user;
        if (_user?.id != user?.id) {
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
        setState(() {
          _user = user;
          if (state.event == AuthChangeEvent.passwordRecovery) {
            _resettingPassword = true;
            _requestingReset = false;
            _creatingAccount = false;
            _passwordController.clear();
            _confirmController.clear();
            _error = null;
            _success = null;
          } else if (user == null) {
            _resettingPassword = false;
          }
        });
        unawaited(_loadUserData(user));
      });
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _stallNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';

    if (email.isEmpty) return 'Enter your email address.';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Enter a valid email address.';
    }

    if (_creatingAccount &&
        _selectedType == AccountType.regular &&
        !isUsjrEmail(email)) {
      return 'Regular accounts must use an @usjr.edu.ph email.';
    }

    if (_creatingAccount &&
        _selectedType == AccountType.foodStall &&
        !email.toLowerCase().endsWith('@gmail.com')) {
      return 'Enter a Gmail address for your stall account.';
    }

    return null;
  }

  Future<void> _submit() async {
    if (_loading || !_formKey.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();

    if (!widget.supabaseConfigured) {
      setState(() {
        _error = 'Authentication is not configured for this application.';
        _success = null;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
      _success = null;
    });

    try {
      final auth = Supabase.instance.client.auth;
      final email = _emailController.text.trim();

      if (_resettingPassword) {
        await auth.updateUser(
          UserAttributes(password: _passwordController.text),
        );
        if (!mounted) return;
        _passwordController.clear();
        _confirmController.clear();
        setState(() => _resettingPassword = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Password updated.')));
      } else if (_requestingReset) {
        await auth.resetPasswordForEmail(email, redirectTo: _authRedirect);
        if (!mounted) return;
        setState(() {
          _requestingReset = false;
          _success = 'If this email is registered, we’ll send a reset link.';
        });
      } else if (_creatingAccount) {
        final response = await auth.signUp(
          email: email,
          password: _passwordController.text,
          emailRedirectTo: _authRedirect,
          data: {
            'requested_account_type': _selectedType == AccountType.foodStall
                ? 'foodstall'
                : 'regular',
            if (_selectedType == AccountType.foodStall)
              'requested_stall_name': _stallNameController.text.trim(),
          },
        );

        if (!mounted) return;

        if (response.session != null) {
          setState(() => _user = response.session!.user);
        } else {
          setState(() {
            _success = _selectedType == AccountType.foodStall
                ? 'Check your email to confirm your account. Then sign in to check your stall approval.'
                : 'Check your email to confirm your account, then sign in.';
            _creatingAccount = false;
            _passwordController.clear();
            _confirmController.clear();
          });
        }
      } else {
        final response = await auth.signInWithPassword(
          email: email,
          password: _passwordController.text,
        );

        if (!mounted) return;
        setState(() => _user = response.user);
      }
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = switch (error.code) {
          'invalid_credentials' => 'Check your email and password.',
          'email_not_confirmed' => 'Confirm your email before signing in.',
          'over_email_send_rate_limit' => 'Wait a moment and try again.',
          _ => error.message,
        };
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not connect. Try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadUserData(User? user, {bool force = false}) {
    return widget.appData.setUser(
      user?.id,
      storefrontId:
          user != null &&
              AccountTypeInfo.fromUser(user) == AccountType.foodStall
          ? assignedStorefrontId(user)
          : null,
      force: force,
    );
  }

  Future<void> _refreshApproval() async {
    final response = await Supabase.instance.client.auth.refreshSession();
    if (!mounted) return;
    final user = response.session?.user;
    if (user != null &&
        user.id == _user?.id &&
        AccountTypeInfo.fromUser(user) == AccountType.foodStall) {
      await _loadUserData(user, force: !widget.appData.isLoading);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_user != null && !_resettingPassword) {
      return HomeScreen(
        key: ValueKey(_user!.id),
        onRefreshApproval: _refreshApproval,
        email: _user!.email ?? '',
        accountType: AccountTypeInfo.fromUser(_user!),
        storefrontId: assignedStorefrontId(_user!),
        appData: widget.appData,
        profileMetadata: _user!.userMetadata ?? const {},
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: _buildAuthForm(Theme.of(context).colorScheme),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAuthForm(ColorScheme colors) {
    final needsConfirmation = _creatingAccount || _resettingPassword;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: colors.primaryContainer,
              foregroundColor: colors.onPrimaryContainer,
              child: const Icon(Icons.restaurant),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                'Food to Go',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          _resettingPassword
              ? 'Choose a new password'
              : _requestingReset
              ? 'Reset your password'
              : _creatingAccount
              ? 'Create your account'
              : 'Welcome back',
          style: Theme.of(
            context,
          ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          _resettingPassword
              ? 'Enter and confirm your new password.'
              : _requestingReset
              ? 'Enter your email to request a reset link.'
              : _creatingAccount
              ? 'Choose how you’ll use Food to Go.'
              : 'Sign in using your registered email address.',
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 24),
        if (_creatingAccount) ...[
          SegmentedButton<AccountType>(
            segments: const [
              ButtonSegment<AccountType>(
                value: AccountType.regular,
                label: Text('Student or faculty', textAlign: TextAlign.center),
              ),
              ButtonSegment<AccountType>(
                value: AccountType.foodStall,
                label: Text('Food stall'),
              ),
            ],
            selected: {_selectedType},
            onSelectionChanged: _loading
                ? null
                : (selection) {
                    setState(() => _selectedType = selection.first);
                  },
          ),
          const SizedBox(height: 8),
          Text(
            _selectedType == AccountType.regular
                ? 'Use your USJ-R email.'
                : 'Use Gmail. Your stall needs admin approval.',
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
          ),
          const SizedBox(height: 16),
        ],
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_creatingAccount &&
                  _selectedType == AccountType.foodStall) ...[
                TextFormField(
                  controller: _stallNameController,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.words,
                  maxLength: 80,
                  decoration: const InputDecoration(
                    labelText: 'Stall name',
                    prefixIcon: Icon(Icons.storefront_outlined),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter your stall name.'
                      : null,
                ),
                const SizedBox(height: 12),
              ],
              if (!_resettingPassword)
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: _requestingReset
                      ? TextInputAction.done
                      : TextInputAction.next,
                  onFieldSubmitted: _requestingReset ? (_) => _submit() : null,
                  autofillHints: const [AutofillHints.email],
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText:
                        _creatingAccount &&
                            _selectedType == AccountType.foodStall
                        ? 'Gmail address'
                        : 'Email address',
                    hintText:
                        _creatingAccount && _selectedType == AccountType.regular
                        ? 'name@usjr.edu.ph'
                        : 'example@gmail.com',
                    prefixIcon: const Icon(Icons.email_outlined),
                  ),
                  validator: _validateEmail,
                ),
              if (!_requestingReset) const SizedBox(height: 16),
              if (!_requestingReset)
                TextFormField(
                  controller: _passwordController,
                  onFieldSubmitted: needsConfirmation ? null : (_) => _submit(),
                  obscureText: _obscurePassword,
                  textInputAction: needsConfirmation
                      ? TextInputAction.next
                      : TextInputAction.done,
                  autofillHints: [
                    needsConfirmation
                        ? AutofillHints.newPassword
                        : AutofillHints.password,
                  ],
                  decoration: InputDecoration(
                    labelText: _resettingPassword ? 'New password' : 'Password',
                    helperText: needsConfirmation
                        ? 'At least 8 characters'
                        : null,
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      tooltip: _obscurePassword
                          ? 'Show password'
                          : 'Hide password',
                      onPressed: () {
                        setState(() => _obscurePassword = !_obscurePassword);
                      },
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Enter your password.';
                    }
                    if (needsConfirmation && value.length < 8) {
                      return 'Use at least 8 characters.';
                    }
                    return null;
                  },
                ),
              if (needsConfirmation) ...[
                const SizedBox(height: 16),
                TextFormField(
                  controller: _confirmController,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  obscureText: _obscureConfirmation,
                  decoration: InputDecoration(
                    labelText: 'Confirm password',
                    prefixIcon: const Icon(Icons.lock_reset_outlined),
                    suffixIcon: IconButton(
                      tooltip: _obscureConfirmation
                          ? 'Show confirmation password'
                          : 'Hide confirmation password',
                      onPressed: () => setState(() {
                        _obscureConfirmation = !_obscureConfirmation;
                      }),
                      icon: Icon(
                        _obscureConfirmation
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                  validator: (value) {
                    if (value != _passwordController.text) {
                      return 'Passwords do not match.';
                    }
                    return null;
                  },
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 16),
                Semantics(
                  liveRegion: true,
                  child: Text(_error!, style: TextStyle(color: colors.error)),
                ),
              ],
              if (_success != null) ...[
                const SizedBox(height: 16),
                Semantics(liveRegion: true, child: Text(_success!)),
              ],
              const SizedBox(height: 22),
              FilledButton(
                onPressed: _loading ? null : _submit,
                child: _loading
                    ? Text(
                        _creatingAccount ? 'Creating account…' : 'Please wait…',
                      )
                    : Text(
                        _resettingPassword
                            ? 'Save password'
                            : _requestingReset
                            ? 'Send reset link'
                            : _creatingAccount
                            ? 'Create Account'
                            : 'Log in',
                      ),
              ),
              if (!_creatingAccount && !_requestingReset && !_resettingPassword)
                TextButton(
                  onPressed: _loading
                      ? null
                      : () => setState(() {
                          _requestingReset = true;
                          _error = null;
                          _success = null;
                        }),
                  child: const Text('Forgot password?'),
                ),
              if (!_resettingPassword)
                TextButton(
                  onPressed: _loading
                      ? null
                      : () {
                          setState(() {
                            _creatingAccount =
                                !_requestingReset && !_creatingAccount;
                            _requestingReset = false;
                            _selectedType = AccountType.regular;
                            _error = null;
                            _success = null;
                          });
                        },
                  child: Text(
                    _requestingReset
                        ? 'Back to log in'
                        : _creatingAccount
                        ? 'Already have an account? Log in'
                        : 'New here? Create an account',
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
