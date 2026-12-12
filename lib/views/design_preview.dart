import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../controllers/app_controller.dart';
import '../models/domain.dart';
import 'style.dart';
import '../modules/pavilion/views/pavilion_delivery.dart';

const designHome = {
  Role.manager: 6,
  Role.employee: 46,
  Role.teamLeader: 47,
  Role.admin: 48,
  Role.superAdmin: 49,
  Role.client: 50,
};

void openRoleDesign(Role role) {
  final number = designHome[role];
  if (number != null) {
    Get.to(() => DesignPreview(initial: number));
  } else {
    Get.to(
      () => PavilionDelivery(viewer: role == Role.designer3d ? null : role),
    );
  }
}

class DesignBook {
  final Map<String, dynamic> screens;
  final List<Path> paths;
  DesignBook(this.screens, this.paths);
  static final _cache = <String, Future<DesignBook>>{};
  static final _loaded = <bool, DesignBook>{};
  static Future<DesignBook> load(bool ar) =>
      _cache.putIfAbsent(ar ? 'ar' : 'en', () async {
        final data = jsonDecode(
          await rootBundle.loadString('assets/design/${ar ? "ar" : "en"}.json'),
        );
        return _loaded[ar] = DesignBook(
          Map<String, dynamic>.from(data['screens']),
          (data['paths'] as List).cast<String>().map(_path).toList(),
        );
      });
  static Path _path(String encoded) {
    final bytes = ByteData.sublistView(base64Decode(encoded));
    int i = 0;
    double coordinate() {
      final n = bytes.getFloat32(i, Endian.little);
      i += 4;
      return n;
    }

    final path = Path();
    while (i < bytes.lengthInBytes) {
      switch (bytes.getUint8(i++)) {
        case 0:
          path.close();
        case 1:
          path.moveTo(coordinate(), coordinate());
        case 2:
          path.lineTo(coordinate(), coordinate());
        case 4:
          path.cubicTo(
            coordinate(),
            coordinate(),
            coordinate(),
            coordinate(),
            coordinate(),
            coordinate(),
          );
        default:
          throw const FormatException('Invalid vector');
      }
    }
    return path;
  }
}

Future<void> browseDesignScreens(BuildContext context) async {
  final book = await DesignBook.load(preferences.arabic.value);
  if (!context.mounted) return;
  final screen = await showModalBottomSheet<int>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => FractionallySizedBox(
      heightFactor: .8,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            Heading(tr2('Role dashboards', 'لوحات الأدوار')),
            Wrap(
              spacing: 8,
              children: [
                for (final r in Role.values)
                  ActionChip(
                    label: Text(label(r.label)),
                    onPressed: () =>
                        Navigator.pop(ctx, designHome[r] ?? -(10 + r.index)),
                  ),
              ],
            ),
            Heading(tr2('All screens', 'كل الشاشات')),
            for (var i = 1; i <= book.screens.length; i++)
              ListTile(
                title: Text(book.screens['$i']['name']),
                onTap: () => Navigator.pop(ctx, i),
              ),
          ],
        ),
      ),
    ),
  );
  if (screen != null && context.mounted) {
    if (screen <= -10) {
      openRoleDesign(Role.values[-screen - 10]);
    } else {
      Get.to(() => DesignPreview(initial: screen));
    }
  }
}

class DesignPreview extends StatefulWidget {
  final int initial;
  const DesignPreview({super.key, this.initial = 6});
  @override
  State<DesignPreview> createState() => _DesignPreviewState();
}

class _DesignPreviewState extends State<DesignPreview> {
  late int screen = widget.initial;
  final history = <int>[];
  void go(int next) {
    if (next == -1) {
      if (history.isEmpty) {
        Navigator.maybePop(context);
      } else {
        setState(() => screen = history.removeLast());
      }
      return;
    }
    if (next == -2 || next == -3) {
      preferences.language(next == -2);
      return;
    }
    if (next == screen) return;
    setState(() {
      history.add(screen);
      screen = next;
    });
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final ar = preferences.arabic.value;
    return FutureBuilder<DesignBook>(
      key: ValueKey(ar),
      initialData: DesignBook._loaded[ar],
      future: DesignBook.load(ar),
      builder: (context, snapshot) {
        final book = snapshot.data;
        if (book == null) {
          return Scaffold(
            body: Center(
              child: snapshot.hasError
                  ? Text(tr2('Unable to open design', 'تعذّر فتح التصميم'))
                  : const CircularProgressIndicator(),
            ),
          );
        }
        final page = book.screens['$screen'];
        return PopScope(
          canPop: history.isEmpty,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop && history.isNotEmpty) go(-1);
          },
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.escape): () => go(-1),
            },
            child: Focus(
              autofocus: true,
              child: Semantics(
                namesRoute: true,
                scopesRoute: true,
                label: page['name'],
                explicitChildNodes: true,
                child: _MobilePage(
                  key: ValueKey('$ar-$screen'),
                  root: page['tree'],
                  book: book,
                  go: go,
                ),
              ),
            ),
          ),
        );
      },
    );
  });
}

typedef _Node = Map<String, dynamic>;
double _number(dynamic v) => (v as num).toDouble();
Size _size(_Node n) => Size(_number(n['box'][2]), _number(n['box'][3]));
BoxDecoration _decoration(_Node n, double unit) => BoxDecoration(
  color: n['color'] == null ? null : Color(n['color']),
  borderRadius: BorderRadius.circular(_number(n['radius'] ?? 0) * unit),
  border: n['border'] == null
      ? null
      : Border.all(color: Color(n['border']), width: unit),
  gradient: n['gradient'] == null
      ? null
      : LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [for (final v in n['gradient']) Color(v)],
        ),
);

class _MobilePage extends StatelessWidget {
  final _Node root;
  final DesignBook book;
  final ValueChanged<int> go;
  const _MobilePage({
    super.key,
    required this.root,
    required this.book,
    required this.go,
  });
  @override
  Widget build(BuildContext context) {
    final regions = (root['children'] as List).cast<_Node>();
    final header = regions.firstWhereOrNull((r) => r['region'] == 'header');
    final body = regions.firstWhere((r) => r['region'] == 'body');
    final footer = regions.firstWhereOrNull((r) => r['region'] == 'footer');
    final gradient = root['gradient'] as List?;
    final topColor = Color(gradient?.first ?? root['color']);
    final bottomColor = Color(
      root['bottomColor'] ?? gradient?.last ?? root['color'],
    );
    final lightTop =
        ThemeData.estimateBrightnessForColor(topColor) == Brightness.dark;
    final lightBottom =
        ThemeData.estimateBrightnessForColor(bottomColor) == Brightness.dark;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: lightTop ? Brightness.light : Brightness.dark,
        statusBarBrightness: lightTop ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness: lightBottom
            ? Brightness.light
            : Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Scaffold(
        backgroundColor: topColor,
        body: DecoratedBox(
          key: const ValueKey('design-background'),
          decoration: _decoration(root, 1),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (root['bottomColor'] != null && bottomInset > 0)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: bottomInset,
                  child: ColoredBox(color: bottomColor),
                ),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, space) {
                    // Type and controls stay phone-sized when the phone rotates. Columns and cards take the available width.
                    final width = math.min(space.maxWidth, 1040.0);
                    final unit = (math.min(width, space.maxHeight + 32) / 393)
                        .clamp(.82, 1.18)
                        .toDouble();
                    final horizontal = width / 393;
                    Widget band(_Node section) => SizedBox(
                      key: ValueKey('design-${section["region"]}'),
                      width: width,
                      height: _size(section).height * unit,
                      child: _Layer(
                        node: section,
                        book: book,
                        go: go,
                        horizontal: horizontal,
                        unit: unit,
                      ),
                    );
                    final content = band(body);
                    final fixedHeight =
                        ((header == null ? 0.0 : _size(header).height) +
                            (footer == null ? 0.0 : _size(footer).height)) *
                        unit;
                    final short = space.maxHeight < fixedHeight + 48;
                    final bodySpace = math.max(
                      0.0,
                      space.maxHeight - fixedHeight,
                    );
                    Widget scrollBody;
                    if (root['layout'] == 'splash') {
                      scrollBody = Center(
                        child: FittedBox(fit: BoxFit.scaleDown, child: content),
                      );
                    } else {
                      scrollBody = SingleChildScrollView(
                        key: const ValueKey('design-scroll'),
                        primary: false,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: bodySpace),
                          child: Align(
                            alignment: root['layout'] == 'sheet'
                                ? Alignment.bottomCenter
                                : Alignment.topCenter,
                            child: content,
                          ),
                        ),
                      );
                    }
                    return Align(
                      alignment: Alignment.topCenter,
                      child: SizedBox(
                        width: width,
                        height: space.maxHeight,
                        child: short
                            ? SingleChildScrollView(
                                child: Column(
                                  children: [
                                    if (header != null) band(header),
                                    content,
                                    if (footer != null) band(footer),
                                  ],
                                ),
                              )
                            : Column(
                                children: [
                                  if (header != null) band(header),
                                  Expanded(child: scrollBody),
                                  if (footer != null) band(footer),
                                ],
                              ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Layer extends StatelessWidget {
  final _Node node;
  final DesignBook book;
  final ValueChanged<int> go;
  final double horizontal, unit;
  const _Layer({
    required this.node,
    required this.book,
    required this.go,
    required this.horizontal,
    required this.unit,
  });
  @override
  Widget build(BuildContext context) {
    final n = node, color = Color(n['color'] ?? navy.toARGB32());
    final radius = BorderRadius.circular(_number(n['radius'] ?? 0) * unit);
    Widget layer;
    if (n.containsKey('text')) {
      layer = FittedBox(
        fit: BoxFit.scaleDown,
        alignment: n['rtl'] == true
            ? Alignment.centerRight
            : Alignment.centerLeft,
        child: Text(
          n['text'],
          maxLines: 1,
          softWrap: false,
          textDirection: n['rtl'] == true
              ? TextDirection.rtl
              : TextDirection.ltr,
          style: TextStyle(
            color: color,
            fontSize: _number(n['font']) * unit,
            height: 1.1,
            fontWeight: switch (n['bold']) {
              700 => FontWeight.bold,
              500 => FontWeight.w500,
              _ => FontWeight.normal,
            },
            letterSpacing: _number(n['spacing'] ?? 0) * unit,
          ),
        ),
      );
    } else if (n.containsKey('paths')) {
      final size = _size(n);
      layer = FittedBox(
        fit: BoxFit.contain,
        child: SizedBox.fromSize(
          size: size,
          child: CustomPaint(
            painter: _Shape([for (final i in n['paths']) book.paths[i]], color),
          ),
        ),
      );
    } else if (n.containsKey('asset')) {
      layer = Image.asset(
        'assets/brand/${n["asset"]}',
        fit: n['asset'] == 'logo.png' ? BoxFit.contain : BoxFit.cover,
      );
    } else {
      final children = (n['children'] as List? ?? const []).cast<_Node>();
      layer = DecoratedBox(
        decoration: _decoration(n, unit),
        child: Stack(
          clipBehavior: Clip.none,
          children: [for (final child in children) position(child)],
        ),
      );
    }
    if (n['clip'] == true || n['asset'] != null && n['radius'] != null) {
      layer = ClipRRect(borderRadius: radius, child: layer);
    }
    if (n['alpha'] != null) {
      layer = Opacity(opacity: _number(n['alpha']), child: layer);
    }
    if (n['to'] != null) {
      layer = Semantics(
        button: true,
        label: n['label'],
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => go(n['to']),
          child: layer,
        ),
      );
    }
    return layer;
  }

  Widget position(_Node child) {
    final b = child['box'], size = _size(child);
    final x = _number(b[0]);
    final keepShape =
        child['asset'] == 'logo.png' ||
        (size.width == size.height && size.width <= 90);
    final childScale = keepShape ? math.min(horizontal, unit) : horizontal;
    final left = x * horizontal + (horizontal - childScale) * size.width / 2;
    return Positioned(
      left: left,
      top: _number(b[1]) * unit,
      width: size.width * childScale,
      height: size.height * unit,
      child: _Layer(
        node: child,
        book: book,
        go: go,
        horizontal: childScale,
        unit: unit,
      ),
    );
  }
}

class _Shape extends CustomPainter {
  final List<Path> paths;
  final Color color;
  _Shape(this.paths, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()..color = color;
    for (final p in paths) {
      canvas.drawPath(p, ink);
    }
  }

  @override
  bool shouldRepaint(_Shape old) => old.color != color || old.paths != paths;
}
