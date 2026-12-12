import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/app_controller.dart';
import '../models/domain.dart';
import 'style.dart';
import 'design_preview.dart';
import '../modules/pavilion/views/pavilion_delivery.dart';

class DesignLoginView extends StatelessWidget {
  const DesignLoginView({super.key});
  @override
  Widget build(BuildContext c) => Obx(
    () => Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(24),
              children: [
                const Brand(),
                const SizedBox(height: 24),
                if (app.problem.value.isNotEmpty)
                  Text(
                    app.problem.value,
                    style: TextStyle(color: Theme.of(c).colorScheme.error),
                  ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => Get.to(() => const DesignPreview()),
                  icon: const Icon(Icons.phone_android),
                  label: Text(tr2('Open design preview', 'فتح معاينة التصميم')),
                ),
                TextButton(
                  onPressed: () => browseDesignScreens(c),
                  child: Text(
                    tr2('Browse design screens', 'تصفّح شاشات التصميم'),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => Get.to(() => const PavilionDelivery()),
                  icon: const Icon(Icons.view_in_ar),
                  label: const Text('3D Designer walkthrough'),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.dashboard_outlined),
                  label: Text(tr2('Explore demo', 'استكشف النسخة التجريبية')),
                  onPressed: () => showModalBottomSheet<void>(
                    context: c,
                    builder: (ctx) => SafeArea(
                      child: ListView(
                        shrinkWrap: true,
                        children: [
                          for (final role in Role.values)
                            ListTile(
                              title: Text(label(role.label)),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () {
                                Navigator.pop(ctx);
                                app.guard(() => app.explore(role));
                              },
                            ),
                        ],
                      ),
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
}

class ProfileView extends StatelessWidget {
  const ProfileView({super.key});
  @override
  Widget build(BuildContext c) => Obx(() {
    final m = app.me.value;
    if (m == null) return const SizedBox();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Brand(),
        Heading(tr2('Profile', 'الملف الشخصي')),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (app.avatar.value != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: CircleAvatar(
                    radius: 36,
                    backgroundImage: MemoryImage(app.avatar.value!),
                  ),
                ),
              Text(m.name, style: Theme.of(c).textTheme.headlineSmall),
              Text(label(m.role.label)),
              Text(m.email),
              TextButton(
                onPressed: () async {
                  final name = await _editProfileName(c, m.name);
                  if (name != null && name.trim().isNotEmpty) {
                    await attempt(() => app.rename(name.trim()));
                  }
                },
                child: Text(tr2('Edit name', 'تعديل الاسم')),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Panel(
          padding: EdgeInsets.zero,
          child: ListTile(
            leading: const Icon(Icons.translate),
            title: Text(tr2('Language and theme', 'اللغة والمظهر')),
            subtitle: Text(
              '${tr2("English", "العربية")} · ${themeName(preferences.mode.value)}',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Get.to(() => const LanguageView()),
          ),
        ),
        const SizedBox(height: 16),
        if (app.demo)
          OutlinedButton.icon(
            onPressed: () => openRoleDesign(m.role),
            icon: const Icon(Icons.phone_android),
            label: Text(tr2('Open design preview', 'فتح معاينة التصميم')),
          ),
        OutlinedButton.icon(
          onPressed: () => app.guard(app.logout),
          icon: const Icon(Icons.logout),
          label: Text(tr2('Sign out', 'تسجيل الخروج')),
        ),
      ],
    );
  });
}

Future<String?> _editProfileName(BuildContext context, String initial) {
  final formKey = GlobalKey<FormState>();
  var name = initial;
  final theme = Theme.of(context);
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 480),
    backgroundColor: theme.brightness == Brightness.dark
        ? theme.scaffoldBackgroundColor
        : ice,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetContext) {
      final colors = Theme.of(sheetContext).colorScheme;
      final dark = colors.brightness == Brightness.dark;
      void save() {
        if (formKey.currentState!.validate()) {
          Navigator.pop(sheetContext, name.trim());
        }
      }

      return AnimatedPadding(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: dark
                            ? colors.primaryContainer
                            : const Color(0xffdce9f2),
                        foregroundColor: dark
                            ? colors.onPrimaryContainer
                            : navy,
                        child: const Icon(Icons.person_outline),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          tr2('Edit name', 'تعديل الاسم'),
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    tr2('Full name', 'الاسم الكامل'),
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    initialValue: initial,
                    decoration: rainlightFieldDecoration(
                      sheetContext,
                      null,
                      Icons.edit_outlined,
                    ).copyWith(counterText: ''),
                    maxLength: 80,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.done,
                    onChanged: (value) => name = value,
                    onFieldSubmitted: (_) => save(),
                    validator: (value) => (value ?? '').trim().isEmpty
                        ? tr2('Enter your name.', 'أدخل اسمك.')
                        : null,
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: save,
                    child: Text(tr2('Save', 'حفظ')),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    child: Text(tr2('Cancel', 'إلغاء')),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

String themeName(ThemeMode mode) => switch (mode) {
  ThemeMode.system => tr2('System theme', 'مظهر النظام'),
  ThemeMode.light => tr2('Light', 'فاتح'),
  ThemeMode.dark => tr2('Dark', 'داكن'),
};

class LanguageView extends StatelessWidget {
  const LanguageView({super.key});
  @override
  Widget build(BuildContext c) => Obx(
    () => PageFrame(
      tr2('Language and theme', 'اللغة والمظهر'),
      ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Heading(tr2('App language', 'لغة التطبيق')),
          Panel(
            child: Column(
              children: [
                for (final ar in [false, true])
                  ListTile(
                    title: Text(ar ? 'العربية' : 'English'),
                    trailing: preferences.arabic.value == ar
                        ? const Icon(Icons.check)
                        : null,
                    onTap: () => preferences.language(ar),
                  ),
              ],
            ),
          ),
          Heading(tr2('Appearance', 'المظهر')),
          Panel(
            child: Column(
              children: [
                for (final mode in ThemeMode.values)
                  ListTile(
                    title: Text(themeName(mode)),
                    trailing: preferences.mode.value == mode
                        ? const Icon(Icons.check)
                        : null,
                    onTap: () => preferences.theme(mode),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

Future<String?> askText(
  BuildContext c,
  String title, {
  String initial = '',
}) async {
  var value = initial;
  return showDialog<String>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextFormField(
        initialValue: initial,
        decoration: rainlightFieldDecoration(ctx, null, Icons.edit_outlined),
        maxLength: initial.isEmpty ? 2000 : 80,
        onChanged: (s) => value = s,
        autofocus: true,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(tr2('Cancel', 'إلغاء')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, value),
          child: Text(tr2('Save', 'حفظ')),
        ),
      ],
    ),
  );
}
