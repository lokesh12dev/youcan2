import 'dart:async';

import 'package:clerk_auth/clerk_auth.dart' as clerk;
import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phone_input/phone_input_package.dart';

import '../theme/app_colors.dart';
import 'auth_style.dart';

enum YouCanAuthIntent { signIn, register }

enum YouCanAuthChannel { email, phone }

enum _Channel {
  email('Email', Icons.mail_outline_rounded, clerk.Strategy.emailCode, clerk.UserAttribute.emailAddress),
  phone('Phone', Icons.phone_iphone_rounded, clerk.Strategy.phoneCode, clerk.UserAttribute.phoneNumber);

  const _Channel(this.label, this.icon, this.strategy, this.attribute);
  final String label;
  final IconData icon;
  final clerk.Strategy strategy;
  final clerk.UserAttribute attribute;
}

/// Legacy recovery implementation retained during the Google account-linking
/// migration. Not reachable from the public root gate or application routes.
/// V18 supersedes this phone/email/registration experience with Google-only.
class YouCanAuthScreen extends StatefulWidget {
  const YouCanAuthScreen({
    super.key,
    required this.auth,
    required this.intent,
    required this.onBack,
    required this.legal,
    this.trainer = false,
    this.initialChannel,
  });

  final ClerkAuthState auth;
  final YouCanAuthIntent intent;
  final VoidCallback onBack;
  final Widget legal;
  final bool trainer;
  final YouCanAuthChannel? initialChannel;

  @override
  State<YouCanAuthScreen> createState() => _YouCanAuthScreenState();
}

class _YouCanAuthScreenState extends State<YouCanAuthScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _phone = PhoneController(null);
  final _code = TextEditingController();
  final _details = <clerk.UserAttribute, String>{};
  _Channel _chosen = _Channel.email;
  _Channel? _verifying;
  String? _destination;
  bool _busy = false;
  bool _recovery = false;
  bool _otherMethods = false;
  bool _acceptTerms = false;
  String? _error;
  DateTime? _resendAt;
  Timer? _clock;

  ClerkAuthState get _auth => widget.auth;
  bool get _register => widget.intent == YouCanAuthIntent.register;
  bool get _termsRequired => _register && _auth.env.user.signUp.legalConsentEnabled;

  List<_Channel> get _channels => [
    if (_auth.env.supportsEmailCode) _Channel.email,
    if (_auth.env.supportsPhoneCode) _Channel.phone,
  ];

  _Channel get _channel {
    final preferred = switch (widget.initialChannel) {
      YouCanAuthChannel.email => _Channel.email,
      YouCanAuthChannel.phone => _Channel.phone,
      null => null,
    };
    if (preferred != null && _channels.contains(preferred)) return preferred;
    return _channels.contains(_chosen) ? _chosen : _channels.first;
  }

  bool _required(clerk.UserAttribute attribute) {
    final data = _auth.env.user.attributes[attribute];
    return data?.isEnabled == true && data?.isRequired == true;
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    await _auth.safelyCall(
      context,
      action,
      onError: (error) {
        if (mounted) setState(() => _error = error.message);
      },
    );
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _resetAttempt() async {
    if (!_auth.isSignedIn && (_auth.signIn != null || _auth.signUp != null)) {
      await _auth.resetClient();
    }
  }

  void _back() {
    if (_busy) return;
    if (_verifying == null && !_recovery && !_otherMethods) {
      widget.onBack();
      return;
    }
    unawaited(
      _run(() async {
        await _resetAttempt();
        if (!mounted) return;
        _code.clear();
        setState(() {
          if (_verifying == null) {
            _recovery = false;
            _otherMethods = false;
          }
          _verifying = null;
          _destination = null;
        });
      }),
    );
  }

  String get _emailAddress => _email.text.trim();
  String get _phoneNumber => _phone.value?.international ?? '';

  void _begin() {
    if (_busy || _form.currentState?.validate() != true) return;
    _form.currentState!.save();
    FocusScope.of(context).unfocus();
    final channel = _channel;
    unawaited(
      _run(() async {
        await _resetAttempt();
        if (_register) {
          final password = _details[clerk.UserAttribute.password];
          await _auth.attemptSignUp(
            emailAddress: channel == _Channel.email || _required(_Channel.email.attribute) ? _emailAddress : null,
            phoneNumber: channel == _Channel.phone || _required(_Channel.phone.attribute) ? _phoneNumber : null,
            firstName: _details[clerk.UserAttribute.firstName],
            lastName: _details[clerk.UserAttribute.lastName],
            username: _details[clerk.UserAttribute.username],
            password: password,
            passwordConfirmation: password,
            legalAccepted: _termsRequired ? _acceptTerms : null,
          );
          if (!_auth.isSignedIn) await _prepareRegistration(channel);
        } else {
          final identifier = channel == _Channel.email ? _emailAddress : _phoneNumber;
          await _auth.attemptSignIn(strategy: clerk.Strategy.unknown, identifier: identifier);
          final signIn = _auth.signIn;
          final factor = signIn
              ?.factorsFor(clerk.Stage.first)
              .where((factor) => factor.strategy == channel.strategy)
              .firstOrNull;
          if (factor == null) {
            throw clerk.ClerkError.clientAppError(
              message: 'A ${channel.label.toLowerCase()} code is unavailable for this account. '
                  'Try another sign-in method.',
            );
          }
          await _auth.attemptSignIn(strategy: channel.strategy);
          _showCode(channel, factor.safeIdentifier ?? identifier);
        }
      }),
    );
  }

  Future<void> _prepareRegistration(_Channel preferred) async {
    final signUp = _auth.signUp;
    if (signUp == null) return;
    final channel = [preferred, ..._channels]
        .where((item) => signUp.unverified(item == _Channel.email ? clerk.Field.emailAddress : clerk.Field.phoneNumber))
        .firstOrNull;
    if (signUp.missingFields.isNotEmpty || channel == null) {
      throw clerk.ClerkError.clientAppError(
        message: 'Registration needs more information. Check the fields or open other account options.',
      );
    }
    await _auth.attemptSignUp(strategy: channel.strategy);
    _showCode(channel, channel == _Channel.email ? signUp.emailAddress : signUp.phoneNumber);
  }

  void _showCode(_Channel channel, String? destination) {
    if (!mounted) return;
    _code.clear();
    setState(() {
      _verifying = channel;
      _destination = destination;
    });
    _startCooldown();
  }

  void _verify() {
    final channel = _verifying;
    if (channel == null || _code.text.length != clerk.Strategy.numericalCodeLength) return;
    FocusScope.of(context).unfocus();
    unawaited(
      _run(() async {
        if (_register) {
          await _auth.attemptSignUp(strategy: channel.strategy, code: _code.text);
          if (!_auth.isSignedIn) await _prepareRegistration(channel);
        } else {
          await _auth.attemptSignIn(strategy: channel.strategy, code: _code.text);
          if (!_auth.isSignedIn && mounted) setState(() => _otherMethods = true);
        }
      }),
    );
  }

  int get _secondsLeft {
    final remaining = _resendAt?.difference(DateTime.now()).inMilliseconds ?? 0;
    return remaining <= 0 ? 0 : (remaining / 1000).ceil();
  }

  void _startCooldown() {
    _clock?.cancel();
    setState(() => _resendAt = DateTime.now().add(const Duration(seconds: 30)));
    _clock = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsLeft == 0) timer.cancel();
      setState(() {});
    });
  }

  void _resend() {
    final channel = _verifying;
    if (channel == null || _secondsLeft > 0) return;
    unawaited(
      _run(() async {
        await _auth.resendCode(channel.strategy);
        if (mounted) _startCooldown();
      }),
    );
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted || _verifying == null || _busy) return;
    final digits = data?.text?.replaceAll(RegExp(r'\D'), '');
    if (digits?.length == clerk.Strategy.numericalCodeLength) {
      setState(() => _code.text = digits!);
    } else {
      setState(() => _error = 'Copy the six-digit code, then try pasting again.');
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    _code.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  InputDecoration _input(String label, {String? hint, IconData? icon}) => InputDecoration(
    labelText: label,
    hintText: hint,
    prefixIcon: icon == null ? null : Icon(icon, size: 20),
    filled: true,
    fillColor: context.gc.bgRaised,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(15),
      borderSide: BorderSide(color: context.gc.border),
    ),
  );

  List<Widget> _identityFields() {
    final channel = _channel;
    final isoCode = Localizations.localeOf(context).countryCode;
    final region = IsoCode.values.where((item) => item.name == isoCode).firstOrNull ?? IsoCode.US;
    return [
      if (_channels.length > 1) ...[
        SegmentedButton<_Channel>(
          showSelectedIcon: false,
          segments: [
            for (final item in _channels)
              ButtonSegment(value: item, label: Text(item.label), icon: Icon(item.icon, size: 17)),
          ],
          selected: {channel},
          onSelectionChanged: _busy
              ? null
              : (items) => setState(() {
                  _chosen = items.single;
                  _error = null;
                }),
        ),
        const SizedBox(height: 20),
      ],
      if (channel == _Channel.email || (_register && _required(_Channel.email.attribute)))
        TextFormField(
          key: const ValueKey('youcan-auth-email'),
          controller: _email,
          enabled: !_busy,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          autocorrect: false,
          textCapitalization: TextCapitalization.none,
          decoration: _input('Email address', hint: 'name@example.com', icon: Icons.mail_outline_rounded),
          validator: (value) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value?.trim() ?? '')
              ? null
              : 'Enter a valid email address.',
        ),
      if (channel == _Channel.phone || (_register && _required(_Channel.phone.attribute))) ...[
        if (channel == _Channel.email || (_register && _required(_Channel.email.attribute))) const SizedBox(height: 12),
        PhoneInput(
          key: const ValueKey('youcan-auth-phone'),
          defaultCountry: region,
          controller: _phone,
          enabled: !_busy,
          autofillHints: const [AutofillHints.telephoneNumber],
          countrySelectorNavigator: const CountrySelectorNavigator.dialog(),
          decoration: _input('Phone number'),
          autovalidateMode: AutovalidateMode.disabled,
          validator: (number) => RegExp(r'^\+[1-9]\d{6,14}$').hasMatch(number?.international ?? '')
              ? null
              : 'Enter a phone number with its country code.',
        ),
      ],
      if (_register)
        for (final (attribute, label, hint) in [
          (clerk.UserAttribute.firstName, 'First name', AutofillHints.givenName),
          (clerk.UserAttribute.lastName, 'Last name', AutofillHints.familyName),
          (clerk.UserAttribute.username, 'Username', AutofillHints.newUsername),
          (clerk.UserAttribute.password, 'Password', AutofillHints.newPassword),
        ])
          if (_required(attribute)) ...[
            const SizedBox(height: 12),
            TextFormField(
              enabled: !_busy,
              decoration: _input(label),
              obscureText: attribute == clerk.UserAttribute.password,
              autofillHints: [hint],
              onSaved: (value) =>
                  _details[attribute] = attribute == clerk.UserAttribute.password ? value! : value!.trim(),
              validator: (value) => value?.trim().isNotEmpty == true ? null : 'Enter your $label.',
            ),
          ],
      if (_termsRequired)
        FormField<bool>(
          builder: (field) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _acceptTerms,
                onChanged: _busy
                    ? null
                    : (value) => setState(() {
                        _acceptTerms = value == true;
                        field.didChange(_acceptTerms);
                      }),
                title: const Text('I agree to the terms and privacy policy.'),
              ),
              if (field.errorText case final error?)
                Text(error, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ),
          validator: (_) => _acceptTerms ? null : 'Accept the terms to continue.',
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gc;
    final theme = Theme.of(context);
    final channel = _verifying;
    final fallback = _otherMethods || _channels.isEmpty;
    final title = switch ((channel != null && !fallback, _recovery, _register, widget.trainer)) {
      (true, _, _, _) => 'Enter your code',
      (_, true, _, _) => 'Recover your account',
      (_, _, true, true) => 'Register as a trainer',
      (_, _, true, false) => 'Create your account',
      _ => 'Welcome back',
    };
    final detail = channel != null && !fallback
        ? 'Enter the six-digit code sent to ${_destination ?? 'your ${channel.label.toLowerCase()}'}.'
        : _recovery
        ? 'Use an email address or phone number already linked to your account.'
        : _register && widget.trainer
        ? 'Verify your contact details first. Then complete your profile and submit your qualifications for review.'
        : 'Continue with a private, one-time verification code.';
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: _busy ? null : _back),
        title: const Text('YouCan'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(26, 20, 26, 24),
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: colors.accentSoft,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(channel?.icon ?? Icons.lock_outline_rounded, color: colors.accent),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  widget.trainer ? 'PROFESSIONAL ACCESS' : 'YOUR YOUCAN ACCOUNT',
                  style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.8, color: colors.accent),
                ),
                const SizedBox(height: 8),
                Text(title, style: authTitle(context, 44)),
                const SizedBox(height: 12),
                Text(detail, style: theme.textTheme.bodyLarge?.copyWith(color: colors.textSecondary)),
                const SizedBox(height: 24),
                if (_auth.isNotAvailable)
                  OutlinedButton(
                    onPressed: _busy ? null : () => _run(_auth.refreshEnvironment),
                    child: const Text('Sign-in unavailable · Retry'),
                  )
                else if (fallback)
                  const ClerkAuthentication()
                else ...[
                  AutofillGroup(
                    onDisposeAction: AutofillContextAction.cancel,
                    child: Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: channel == null
                            ? _identityFields()
                            : [
                                TextFormField(
                                  key: const ValueKey('youcan-auth-otp'),
                                  controller: _code,
                                  enabled: !_busy,
                                  autofillHints: const [AutofillHints.oneTimeCode],
                                  keyboardType: TextInputType.number,
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) => _verify(),
                                  onChanged: (_) => setState(() => _error = null),
                                  autocorrect: false,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(clerk.Strategy.numericalCodeLength),
                                  ],
                                  style: theme.textTheme.headlineSmall?.copyWith(letterSpacing: 9),
                                  decoration: _input('Verification code').copyWith(
                                    suffixIcon: IconButton(
                                      tooltip: 'Paste verification code',
                                      onPressed: _busy ? null : _paste,
                                      icon: const Icon(Icons.content_paste_rounded),
                                    ),
                                  ),
                                ),
                              ],
                    ),
                  ),
                ),
                  if (_error case final error?) ...[
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: Text(error, style: TextStyle(color: theme.colorScheme.error)),
                    ),
                  ],
                  const SizedBox(height: 18),
                  FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: _busy
                        ? null
                        : channel == null
                        ? _begin
                        : _code.text.length == clerk.Strategy.numericalCodeLength
                        ? _verify
                        : null,
                    child: _busy
                        ? const SizedBox.square(
                            dimension: 19,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(channel == null ? 'Send verification code' : 'Verify and continue'),
                  ),
                  if (channel != null)
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        TextButton(onPressed: _busy ? null : _back, child: const Text('Change contact')),
                        TextButton(
                          onPressed: _busy || _secondsLeft > 0 ? null : _resend,
                          child: Text(_secondsLeft > 0 ? 'Resend in ${_secondsLeft}s' : 'Resend code'),
                        ),
                      ],
                    )
                  else ...[
                    if (!_register && !_recovery)
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                _error = null;
                                _recovery = true;
                              }),
                        child: const Text('Recover account'),
                      ),
                    if (_register || _auth.env.hasPasswordStrategy || _auth.env.hasOauthStrategies)
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => _run(() async {
                                await _resetAttempt();
                                if (mounted) setState(() => _otherMethods = true);
                              }),
                        child: const Text('Other account options'),
                      ),
                  ],
                ],
                widget.legal,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
