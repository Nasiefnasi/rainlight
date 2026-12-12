import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../controllers/app_controller.dart';
import '../../../models/domain.dart';
import '../controllers/access_controller.dart';
import '../models/account_access.dart';
import '../../../views/style.dart';
import 'entry_choices.dart';
import '../models/entry_model.dart';
import '../../splash/controllers/splash_controller.dart';

class AccountView extends StatefulWidget {
  const AccountView({super.key});
  @override
  State<AccountView> createState() => _AccountViewState();
}

class _AccountViewState extends State<AccountView> {
  final form = GlobalKey<FormState>();
  final identity = TextEditingController(),
      mobile = TextEditingController(),
      password = TextEditingController(),
      username = TextEditingController(),
      code = TextEditingController(),
      name = TextEditingController();
  late final c = Get.put(AccessController(app, AccountAccessService()));
  bool hide = true;
  @override
  void dispose() {
    for (final t in [identity, password, username, mobile, code, name]) {
      t.dispose();
    }
    Get.delete<AccessController>();
    super.dispose();
  }

  void reset({bool? create}) {
    c.reset(create: create);
    form.currentState?.reset();
    for (final field in [identity, password, mobile, code, name, username]) {
      field.clear();
    }
  }

  void fillTestAccount() {
    reset(create: false);
    if (c.usesMobile) c.useGuestTestPin.value = true;
    identity.text = localTestEmail;
    password.text = localTestPassword;
  }

  void back() {
    if (c.busy.value) return;
    FocusManager.instance.primaryFocus?.unfocus();
    switch (c.entry.value) {
      case EntryPage.role:
        Get.find<SplashController>().reopenWelcome();
      case EntryPage.language:
        c.entry.value = EntryPage.role;
      case EntryPage.form:
        final verification = c.step.value != AccessStep.credentials;
        reset();
        if (!verification) c.entry.value = EntryPage.language;
    }
  }

  String localizedAccessMessage(String message) {
    if (!preferences.arabic.value ||
        RegExp(r'[\u0600-\u06ff]').hasMatch(message)) {
      return message;
    }
    return accessMessagesAr[message] ??
        'تعذر إكمال العملية. تحقق من بياناتك وحاول مجددًا.';
  }

  String? validName(String? value) =>
      RegExp(r'^[A-Za-z0-9][A-Za-z0-9_.-]{2,31}$').hasMatch(value?.trim() ?? '')
      ? null
      : tr2(
          'Use 3–32 letters, numbers, dots, dashes or underscores.',
          'استخدم من ٣ إلى ٣٢ حرفًا لاتينيًا أو رقمًا أو نقطة أو شرطة أو شرطة سفلية.',
        );
  Future<void> submit() async {
    if (c.busy.value || !(form.currentState?.validate() ?? false)) return;
    FocusManager.instance.primaryFocus?.unfocus();
    switch (c.step.value) {
      case AccessStep.credentials:
        if (emulate && c.usesMobile && c.useGuestTestPin.value) {
          await c.startGuestTest(identity.text, password.text);
        } else if (c.usesMobile) {
          await c.startOutside(username.text, mobile.text);
        } else {
          await c.start(identity.text, password.text, username.text);
        }
        if (mounted && c.step.value == AccessStep.code) password.clear();
      case AccessStep.code:
        await c.verify(code.text);
        if (mounted &&
            c.step.value == AccessStep.code &&
            c.error.value == 'Incorrect verification code.') {
          code.clear();
        }
        if (mounted && c.step.value == AccessStep.profile) {
          username.text = c.username;
          name.text = c.displayName;
        }
      case AccessStep.profile:
        await c.finish(name.text, username.text);
    }
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final page = c.entry.value;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) back();
      },
      child: page == EntryPage.form
          ? accountForm(context)
          : EntryChoices(
              language: page == EntryPage.language,
              create: c.register.value,
              onBack: back,
              onRole: c.chooseRole,
              onLanguage: c.chooseLanguage,
            ),
    );
  });

  Widget accountForm(BuildContext context) {
    final outside = c.outside;
    final fixedCode = c.fixedTestCode;
    final mobileSignIn = c.usesMobile;
    final offline = app.offline;
    final guestPin = emulate && mobileSignIn && c.useGuestTestPin.value;
    final step = c.step.value,
        create = c.register.value && !outside,
        busy = c.busy.value;
    final title = switch (step) {
      AccessStep.credentials =>
        create && !outside
            ? tr2('Create your account', 'إنشاء حساب')
            : tr2('Sign in', 'تسجيل الدخول'),
      AccessStep.code =>
        fixedCode
            ? tr2('Verify test account', 'التحقق من حساب الاختبار')
            : outside
            ? tr2('Verify your mobile', 'التحقق من رقم الجوال')
            : tr2('Verify your email', 'التحقق من البريد الإلكتروني'),
      AccessStep.profile => tr2('Set up your profile', 'إعداد ملفك الشخصي'),
    };
    final caption = switch (step) {
      AccessStep.credentials =>
        guestPin
            ? tr2(
                'Enter your local test alias and PIN.',
                'أدخل معرّف الاختبار المحلي ورمزه.',
              )
            : mobileSignIn
            ? tr2(
                'Use the username and mobile number your manager registered.',
                'أدخل اسم المستخدم ورقم الجوال اللذين سجلهما مديرك.',
              )
            : create
            ? tr2(
                'Enter your details to create your account.',
                'أدخل بياناتك لإنشاء حسابك.',
              )
            : null,
      AccessStep.code =>
        fixedCode
            ? tr2(
                'Enter 0000 to verify this local test account.',
                'أدخل 0000 للتحقق من حساب الاختبار المحلي.',
              )
            : tr2(
                'Enter the six-digit code sent to ${c.address.value}.',
                'أدخل الرمز المكوّن من ستة أرقام والمرسل إلى ${c.address.value}.',
              ),
      AccessStep.profile => tr2(
        'Add your photo and the name your team will see.',
        'أضف صورتك والاسم الذي سيظهر لفريقك.',
      ),
    };
    final overlay = Theme.of(context).brightness == Brightness.dark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlay.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                child: AutofillGroup(
                  child: Form(
                    key: form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          textDirection: TextDirection.ltr,
                          children: [
                            IconButton(
                              onPressed: busy ? null : back,
                              tooltip: MaterialLocalizations.of(
                                context,
                              ).backButtonTooltip,
                              icon: const BackButtonIcon(),
                            ),
                            const Spacer(),
                            Image.asset(
                              'assets/brand/logo.png',
                              width: 31,
                              height: 45,
                              fit: BoxFit.contain,
                            ),
                            const SizedBox(width: 12),
                            Flexible(
                              child: Text(
                                'Rainlight Events',
                                textAlign: TextAlign.right,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color:
                                          Theme.of(context).brightness ==
                                              Brightness.light
                                          ? navy
                                          : null,
                                    ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 44),
                        Text(
                          title,
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        if (step == AccessStep.credentials &&
                            c.section.value != null)
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: TextButton.icon(
                              key: const ValueKey('change-role'),
                              icon: const Icon(
                                Icons.swap_horiz_rounded,
                                size: 16,
                              ),
                              onPressed: busy
                                  ? null
                                  : () {
                                      reset();
                                      c.entry.value = EntryPage.role;
                                    },
                              label: Text(label(c.section.value!.label)),
                            ),
                          ),
                        if ((emulate || offline) &&
                            step == AccessStep.credentials)
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: TextButton.icon(
                              onPressed: busy ? null : fillTestAccount,
                              icon: const Icon(
                                Icons.science_outlined,
                                size: 18,
                              ),
                              label: Text(
                                tr2(
                                  'Use test account ($localTestUsername)',
                                  'استخدام حساب الاختبار ($localTestUsername)',
                                ),
                              ),
                            ),
                          ),
                        if (caption != null) ...[
                          const SizedBox(height: 8),
                          Text(caption),
                        ],
                        const SizedBox(height: 24),
                        if (step == AccessStep.credentials) ...[
                          if (mobileSignIn && !guestPin) ...[
                            TextFormField(
                              key: const ValueKey('guest-username'),
                              controller: username,
                              enabled: !busy,
                              autofillHints: const [AutofillHints.username],
                              autocorrect: false,
                              decoration: rainlightFieldDecoration(
                                context,
                                tr2('Username', 'اسم المستخدم'),
                                Icons.person_outline,
                              ),
                              validator: validName,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              key: const ValueKey('guest-mobile'),
                              controller: mobile,
                              enabled: !busy,
                              keyboardType: TextInputType.phone,
                              autofillHints: const [
                                AutofillHints.telephoneNumber,
                              ],
                              decoration: rainlightFieldDecoration(
                                context,
                                tr2(
                                  'Mobile with country code',
                                  'رقم الجوال مع رمز الدولة',
                                ),
                                Icons.phone_outlined,
                              ),
                              validator: (v) => validateGuestMobile(v) == null
                                  ? null
                                  : tr2(
                                      'Include your country code, for example +971501234567.',
                                      'أدخل رمز الدولة، مثل ‎+971501234567.',
                                    ),
                              onFieldSubmitted: (_) => submit(),
                            ),
                          ] else ...[
                            if (create) ...[
                              TextFormField(
                                key: const ValueKey('signup-username'),
                                controller: username,
                                enabled: !busy,
                                autocorrect: false,
                                autofillHints: const [
                                  AutofillHints.newUsername,
                                ],
                                decoration: rainlightFieldDecoration(
                                  context,
                                  tr2('Username', 'اسم المستخدم'),
                                  Icons.person_outline_rounded,
                                ),
                                validator: validName,
                              ),
                              const SizedBox(height: 12),
                            ],
                            TextFormField(
                              key: ValueKey('identity-$create'),
                              controller: identity,
                              enabled: !busy,
                              autocorrect: false,
                              keyboardType: create
                                  ? TextInputType.emailAddress
                                  : TextInputType.text,
                              autofillHints: [
                                create
                                    ? AutofillHints.email
                                    : AutofillHints.username,
                              ],
                              decoration: rainlightFieldDecoration(
                                context,
                                create
                                    ? tr2('Email address', 'البريد الإلكتروني')
                                    : tr2(
                                        'Username or email',
                                        'اسم المستخدم أو البريد الإلكتروني',
                                      ),
                                create
                                    ? Icons.alternate_email_rounded
                                    : Icons.person_outline_rounded,
                              ),
                              validator: (v) =>
                                  create && !GetUtils.isEmail(v?.trim() ?? '')
                                  ? tr2(
                                      'Enter a valid email address.',
                                      'أدخل بريدًا إلكترونيًا صالحًا.',
                                    )
                                  : (v?.trim().isEmpty ?? true)
                                  ? tr2(
                                      'Enter your username or email.',
                                      'أدخل اسم المستخدم أو بريدك الإلكتروني.',
                                    )
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              key: const ValueKey('password'),
                              controller: password,
                              enabled: !busy,
                              obscureText: hide,
                              autocorrect: false,
                              enableSuggestions: false,
                              autofillHints: [
                                create
                                    ? AutofillHints.newPassword
                                    : AutofillHints.password,
                              ],
                              decoration: rainlightFieldDecoration(
                                context,
                                guestPin
                                    ? tr2('Test PIN', 'رمز الاختبار')
                                    : tr2('Password', 'كلمة المرور'),
                                Icons.lock_outline_rounded,
                                suffixIcon: IconButton(
                                  tooltip: hide
                                      ? tr2(
                                          'Show password',
                                          'إظهار كلمة المرور',
                                        )
                                      : tr2(
                                          'Hide password',
                                          'إخفاء كلمة المرور',
                                        ),
                                  onPressed: () => setState(() => hide = !hide),
                                  icon: Icon(
                                    hide
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                ),
                              ),
                              validator: (v) => create && (v?.length ?? 0) < 8
                                  ? tr2(
                                      'Use at least 8 characters.',
                                      'استخدم ٨ أحرف على الأقل.',
                                    )
                                  : (v?.isEmpty ?? true)
                                  ? tr2(
                                      'Enter your password.',
                                      'أدخل كلمة المرور.',
                                    )
                                  : null,
                              onFieldSubmitted: (_) => submit(),
                            ),
                            if (!offline && !create && !guestPin)
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: TextButton(
                                  onPressed: busy
                                      ? null
                                      : () => c.resetPassword(identity.text),
                                  child: Text(
                                    tr2(
                                      'Forgot password?',
                                      'نسيت كلمة المرور؟',
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ],
                        if (step == AccessStep.code) ...[
                          TextFormField(
                            key: const ValueKey('otp'),
                            controller: code,
                            enabled: !busy,
                            autofocus: true,
                            autofillHints: const [AutofillHints.oneTimeCode],
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(
                                c.codeLength.value,
                              ),
                            ],
                            decoration: rainlightFieldDecoration(
                              context,
                              tr2('Verification code', 'رمز التحقق'),
                              Icons.verified_user_outlined,
                            ),
                            validator: (v) => v?.length == c.codeLength.value
                                ? null
                                : tr2(
                                    'Enter all digits of the code.',
                                    'أدخل جميع أرقام الرمز.',
                                  ),
                            onFieldSubmitted: (_) => submit(),
                          ),
                          if (!fixedCode)
                            TextButton(
                              onPressed: busy || c.seconds.value > 0
                                  ? null
                                  : () async {
                                      await c.resend();
                                      if (mounted && c.error.value.isEmpty) {
                                        code.clear();
                                      }
                                    },
                              child: Text(
                                c.seconds.value > 0
                                    ? tr2(
                                        'Resend in ${c.seconds.value}s',
                                        'إعادة الإرسال بعد ${c.seconds.value} ثانية',
                                      )
                                    : tr2('Resend code', 'إعادة إرسال الرمز'),
                              ),
                            ),
                        ],
                        if (step == AccessStep.profile) ...[
                          Center(
                            child: CircleAvatar(
                              radius: 43,
                              backgroundImage: c.photo.value != null
                                  ? MemoryImage(c.photo.value!)
                                  : null,
                              child: c.photo.value == null
                                  ? const Icon(Icons.person_outline, size: 38)
                                  : null,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: busy ? null : c.pick,
                            icon: const Icon(Icons.add_a_photo_outlined),
                            label: Text(
                              c.photo.value == null
                                  ? tr2(
                                      'Choose profile photo',
                                      'اختيار صورة شخصية',
                                    )
                                  : tr2('Change photo', 'تغيير الصورة'),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: name,
                            key: const ValueKey('display-name'),
                            enabled: !busy,
                            autofillHints: const [AutofillHints.name],
                            maxLength: 80,
                            decoration: rainlightFieldDecoration(
                              context,
                              tr2('Display name', 'الاسم الظاهر'),
                              Icons.badge_outlined,
                            ),
                            validator: (v) => (v?.trim().isEmpty ?? true)
                                ? tr2('Enter your name.', 'أدخل اسمك.')
                                : null,
                          ),
                          TextFormField(
                            controller: username,
                            key: const ValueKey('profile-username'),
                            enabled: !busy,
                            validator: validName,
                            decoration: rainlightFieldDecoration(
                              context,
                              tr2('Username', 'اسم المستخدم'),
                              Icons.person_outline_rounded,
                            ),
                          ),
                        ],
                        if (c.error.value.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                localizedAccessMessage(c.error.value),
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ),
                          ),
                        if (c.info.value.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Semantics(
                              liveRegion: true,
                              child: Text(localizedAccessMessage(c.info.value)),
                            ),
                          ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: busy ? null : submit,
                          child: busy
                              ? const SizedBox.square(
                                  dimension: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(switch (step) {
                                  AccessStep.credentials =>
                                    offline
                                        ? tr2(
                                            'Continue to verification',
                                            'متابعة للتحقق',
                                          )
                                        : mobileSignIn
                                        ? tr2(
                                            'Send SMS code',
                                            'إرسال رمز برسالة نصية',
                                          )
                                        : tr2(
                                            'Send verification code',
                                            'إرسال رمز التحقق',
                                          ),
                                  AccessStep.code => tr2(
                                    'Verify code',
                                    'تأكيد الرمز',
                                  ),
                                  AccessStep.profile =>
                                    create
                                        ? tr2(
                                            'Save profile',
                                            'حفظ الملف الشخصي',
                                          )
                                        : tr2(
                                            'Save and enter workspace',
                                            'حفظ ودخول مساحة العمل',
                                          ),
                                }),
                        ),
                        if (emulate &&
                            mobileSignIn &&
                            step == AccessStep.credentials)
                          TextButton(
                            onPressed: busy
                                ? null
                                : () {
                                    reset();
                                    c.useGuestTestPin.value = !guestPin;
                                  },
                            child: Text(
                              guestPin
                                  ? tr2(
                                      'Use mobile number',
                                      'استخدام رقم الجوال',
                                    )
                                  : tr2(
                                      'Use local test PIN',
                                      'استخدام رمز الاختبار المحلي',
                                    ),
                            ),
                          ),
                        if (!outside || step != AccessStep.credentials)
                          TextButton(
                            onPressed: busy
                                ? null
                                : () {
                                    reset();
                                    if (step == AccessStep.credentials) {
                                      c.chooseMode(!create);
                                    }
                                  },
                            child: Text(
                              step == AccessStep.credentials
                                  ? (create
                                        ? tr2(
                                            'Already have an account? Sign in',
                                            'لديك حساب؟ سجل الدخول',
                                          )
                                        : tr2(
                                            'Create an account',
                                            'إنشاء حساب',
                                          ))
                                  : tr2(
                                      'Edit account details',
                                      'تعديل بيانات الحساب',
                                    ),
                            ),
                          ),
                      ],
                    ),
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
