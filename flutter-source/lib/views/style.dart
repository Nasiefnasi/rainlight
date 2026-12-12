import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../models/domain.dart';
import '../controllers/app_controller.dart';

const navy = Color(0xff001142),
    ice = Color(0xffeff5f7),
    muted = Color(0xff586c80),
    aqua = Color(0xff9edbe6);
const rainlightCardGradient = LinearGradient(
  colors: [Color(0xfffcfdfe), Color(0xffd4e4ef)],
);

ThemeData rainTheme(Brightness brightness) {
  final colors = ColorScheme.fromSeed(seedColor: navy, brightness: brightness);
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: colors.copyWith(
      primary: brightness == Brightness.light ? navy : aqua,
    ),
    scaffoldBackgroundColor: brightness == Brightness.light
        ? ice
        : const Color(0xff101a28),
    appBarTheme: const AppBarTheme(
      centerTitle: false,
      scrolledUnderElevation: 0,
    ),
    datePickerTheme: brightness == Brightness.light
        ? const DatePickerThemeData(
            backgroundColor: Colors.white,
            headerBackgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
          )
        : null,
    inputDecorationTheme: _rainlightInputTheme(colors),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
  );
}

LinearGradient _fieldGradient(bool dark) => LinearGradient(
  begin: AlignmentDirectional.centerStart,
  end: AlignmentDirectional.centerEnd,
  colors: dark
      ? const [Color(0xff24394a), Color(0xff182b3c)]
      : const [Color(0xfffcfdfe), Color(0xffd4e4ef)],
);

InputDecorationTheme _rainlightInputTheme(ColorScheme colors) {
  final dark = colors.brightness == Brightness.dark;
  final border = _FieldBorder(
    _fieldGradient(dark),
    BorderSide(color: dark ? const Color(0xff425a6d) : const Color(0xffc4d6e1)),
  );
  return InputDecorationTheme(
    filled: true,
    fillColor: colors.surface,
    contentPadding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 12),
    labelStyle: TextStyle(
      color: dark ? const Color(0xffc6d9e5) : const Color(0xff405570),
    ),
    floatingLabelStyle: TextStyle(
      color: dark ? const Color(0xffe8f1f6) : navy,
      fontWeight: FontWeight.w600,
    ),
    suffixIconColor: dark ? const Color(0xffe8f1f6) : navy,
    errorMaxLines: 3,
    border: border,
    enabledBorder: border,
    disabledBorder: border,
    focusedBorder: border.copyWith(
      borderSide: BorderSide(color: dark ? aqua : navy, width: 1.6),
    ),
    errorBorder: border.copyWith(borderSide: BorderSide(color: colors.error)),
    focusedErrorBorder: border.copyWith(
      borderSide: BorderSide(color: colors.error, width: 1.6),
    ),
  );
}

Widget rainlightDropdown<T>(
  BuildContext context, {
  required T initialValue,
  required InputDecoration decoration,
  required List<DropdownMenuItem<T>> items,
  required ValueChanged<T?>? onChanged,
}) {
  final theme = Theme.of(context);
  final dark = theme.brightness == Brightness.dark;
  return Theme(
    data: theme.copyWith(
      focusColor: dark ? const Color(0xff35536a) : const Color(0xffd4e4ef),
      hoverColor: dark ? const Color(0xff2d4558) : const Color(0xffe2edf4),
    ),
    child: DropdownButtonFormField<T>(
      initialValue: initialValue,
      decoration: decoration,
      items: items,
      onChanged: onChanged,
      isExpanded: true,
      dropdownColor: dark ? const Color(0xff24394a) : const Color(0xffeff5f7),
      style: theme.textTheme.titleMedium?.copyWith(
        color: dark ? const Color(0xffe8f1f6) : navy,
      ),
    ),
  );
}

InputDecoration rainlightFieldDecoration(
  BuildContext context,
  String? label,
  IconData icon, {
  String? hintText,
  Widget? suffixIcon,
  bool multiline = false,
}) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return InputDecoration(
    labelText: label,
    hintText: hintText,
    alignLabelWithHint: multiline,
    prefixIcon: Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 10, 0),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: dark ? const Color(0xff314a60) : const Color(0xffdde9f1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(
              icon,
              size: 19,
              color: dark ? const Color(0xffe8f1f6) : navy,
            ),
          ),
        ),
      ),
    ),
    suffixIcon: suffixIcon,
  );
}

/// Uses the filled-field layout so floating labels stay inside the gradient.
/// Flutter lays out validation messages and character counts below this shape.
class _FieldBorder extends UnderlineInputBorder {
  const _FieldBorder(
    this.fill,
    BorderSide side, {
    super.borderRadius = const BorderRadius.all(Radius.circular(18)),
  }) : super(borderSide: side);

  final Gradient fill;

  @override
  _FieldBorder copyWith({BorderSide? borderSide, BorderRadius? borderRadius}) =>
      _FieldBorder(
        fill,
        borderSide ?? this.borderSide,
        borderRadius: borderRadius ?? this.borderRadius,
      );

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) {
    if (a is _FieldBorder) {
      return _FieldBorder(
        Gradient.lerp(a.fill, fill, t)!,
        BorderSide.lerp(a.borderSide, borderSide, t),
        borderRadius: BorderRadius.lerp(a.borderRadius, borderRadius, t)!,
      );
    }
    return super.lerpFrom(a, t);
  }

  @override
  bool get preferPaintInterior => true;

  @override
  void paintInterior(
    Canvas canvas,
    Rect rect,
    Paint paint, {
    TextDirection? textDirection,
  }) {
    canvas.drawRRect(
      borderRadius.toRRect(rect),
      Paint()..shader = fill.createShader(rect, textDirection: textDirection),
    );
  }

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0,
    double gapPercentage = 0,
    TextDirection? textDirection,
  }) {
    canvas.drawRRect(
      borderRadius.toRRect(rect).deflate(borderSide.width / 2),
      borderSide.toPaint(),
    );
  }
}

IconData iconFor(Kind k) => const {
  Kind.project: Icons.folder_outlined,
  Kind.task: Icons.task_alt,
  Kind.event: Icons.calendar_month_outlined,
  Kind.artwork: Icons.palette_outlined,
  Kind.printJob: Icons.print_outlined,
  Kind.milestone: Icons.flag_outlined,
  Kind.checklist: Icons.checklist,
  Kind.file: Icons.attach_file,
  Kind.message: Icons.forum_outlined,
  Kind.meetingRequest: Icons.event_available_outlined,
  Kind.announcement: Icons.campaign_outlined,
  Kind.attendance: Icons.schedule,
  Kind.leave: Icons.beach_access_outlined,
  Kind.report: Icons.assignment_outlined,
  Kind.contact: Icons.contacts_outlined,
  Kind.clientContact: Icons.contact_page_outlined,
  Kind.department: Icons.account_tree_outlined,
  Kind.expense: Icons.receipt_long_outlined,
  Kind.invoice: Icons.request_quote_outlined,
  Kind.equipment: Icons.inventory_2_outlined,
  Kind.supplier: Icons.local_shipping_outlined,
  Kind.purchase: Icons.shopping_cart_outlined,
  Kind.notification: Icons.notifications_outlined,
}[k]!;
String dateFmt(DateTime d) =>
    DateFormat.yMMMd(preferences.arabic.value ? 'ar' : 'en').format(d);
String numberFmt(num n) => NumberFormat.decimalPattern(
  preferences.arabic.value ? 'ar' : 'en',
).format(n);

class Brand extends StatelessWidget {
  final bool dark;
  const Brand({super.key, this.dark = false});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: Image.asset(
          'assets/brand/logo.png',
          height: 38,
          width: 29,
          fit: BoxFit.contain,
        ),
      ),
      const SizedBox(width: 10),
      Flexible(
        child: Text(
          tr2('Event Manager', 'إدارة الفعاليات'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: dark ? Colors.white : null,
          ),
        ),
      ),
    ],
  );
}

class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? tap;
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.tap,
  });
  @override
  Widget build(BuildContext context) {
    final light = Theme.of(context).brightness == Brightness.light;
    return Material(
      color: light ? Colors.white : const Color(0xff202d40),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: light ? const Color(0xffd7e4e9) : Colors.white12,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: tap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class RainlightCreateButton extends StatelessWidget {
  const RainlightCreateButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: dark
                ? const [Color(0xff314a60), Color(0xff233a55)]
                : const [Color(0xfff7fbfc), Color(0xffd0e1e9)],
          ),
        ),
        child: TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            foregroundColor: dark ? const Color(0xffedf5fa) : navy,
            minimumSize: const Size(double.infinity, 48),
            shape: const StadiumBorder(),
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
          ),
          child: Text(label),
        ),
      ),
    );
  }
}

class Heading extends StatelessWidget {
  final String title;
  const Heading(this.title, {super.key});
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 10),
    child: Text(
      title,
      style: Theme.of(
        c,
      ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
    ),
  );
}

class StateBadge extends StatelessWidget {
  final String status;
  final bool leave;
  const StateBadge(this.status, {super.key, this.leave = false});
  @override
  Widget build(BuildContext context) {
    final text = states[status];
    final (background, foreground) = switch ((leave, status)) {
      (true, 'approved') => (const Color(0xffdff3e7), const Color(0xff14532d)),
      (true, 'rejected') => (const Color(0xfffce3e3), const Color(0xff8a1c1c)),
      (true, 'pending') => (const Color(0xffffefcc), const Color(0xff704607)),
      _ => (const Color(0xffd7eef0), const Color(0xff174958)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text == null ? status : label(text),
        style: TextStyle(
          fontSize: 12,
          color: foreground,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class PageFrame extends StatelessWidget {
  final String title;
  final Widget body;
  final Widget? fab;
  final List<Widget>? actions;
  const PageFrame(this.title, this.body, {super.key, this.fab, this.actions});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: actions,
        foregroundColor: dark ? const Color(0xffe8f1f6) : navy,
        surfaceTintColor: Colors.transparent,
        backgroundColor: Colors.transparent,
        systemOverlayStyle:
            (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
                .copyWith(statusBarColor: Colors.transparent),
        flexibleSpace: SizedBox.expand(
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: _fieldGradient(dark)),
          ),
        ),
      ),
      floatingActionButton: fab,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 840),
            child: body,
          ),
        ),
      ),
    );
  }
}

void notice(String message) {
  final ctx = Get.context;
  if (ctx != null) {
    ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(message)));
  }
}

Future<void> attempt(Future<void> Function() fn) async {
  try {
    await fn();
  } catch (e) {
    notice(app.errorText(e));
  }
}
