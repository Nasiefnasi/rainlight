import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../views/style.dart';

const pavilionPaper = Color(0xfff1f5f7);
const pavilionInk = Color(0xff111d35);
const pavilionMuted = Color(0xff526278);
const _tile = Color(0xffdde9f1);

Text pavilionText(
  String text,
  double size, {
  Color color = pavilionInk,
  FontWeight weight = FontWeight.normal,
  TextAlign? align,
}) => Text(
  text,
  textAlign: align,
  style: TextStyle(
    fontFamily: 'Roboto',
    fontSize: size,
    height: 1.24,
    letterSpacing: 0,
    color: color,
    fontWeight: weight,
  ),
);

class DeliveryBlock extends StatelessWidget {
  final Map<String, dynamic> block;
  final ValueChanged<String> go;
  const DeliveryBlock(this.block, this.go, {super.key});

  @override
  Widget build(BuildContext context) {
    final a = block['args'] as List<dynamic>;
    switch (block['type']) {
      case 'heading':
        return pavilionText(a[0], 16, color: navy, weight: FontWeight.bold);
      case 'paragraph':
        return pavilionText(a[0], 14);
      case 'render':
        return const PavilionRender();
      case 'progress':
        return _Progress(a[0], a[1]);
      case 'milestones':
        return _Milestones(a[0]);
      case 'details':
        return _Details(List<List<dynamic>>.from(a[0]));
      case 'notice':
        return _Notice(a[0], a[1], a.length > 2 ? a[2] : 'light');
      case 'link':
        return _LinkTile(a[0], a[1], a[2], () => go(a[3]));
      case 'file':
        return _FileCard(a[0], a[1], a[2], () => go(a[3]));
      case 'plan':
        return const _Drawing();
      case 'button':
        return DeliveryButton(a[0], () => go(a[1]), primary: false);
      case 'handoff':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            pavilionText('Prototype preview', 11, color: pavilionMuted),
            const SizedBox(height: 6),
            DeliveryButton(a[0], () => go(a[1]), primary: false),
          ],
        );
      default:
        throw FormatException('Unrecognised pavilion block ${block['type']}');
    }
  }
}

class DeliveryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool primary;
  const DeliveryButton(
    this.label,
    this.onPressed, {
    super.key,
    this.primary = true,
  });
  @override
  Widget build(BuildContext context) => FilledButton(
    style: FilledButton.styleFrom(
      backgroundColor: primary ? navy : const Color(0xffdde8ef),
      foregroundColor: primary ? Colors.white : navy,
      minimumSize: const Size.fromHeight(48),
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
      textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
    ),
    onPressed: onPressed,
    child: Text(label, textAlign: TextAlign.center),
  );
}

class _Card extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final VoidCallback? action;
  final Gradient? gradient;
  final bool border;
  const _Card(
    this.child, {
    this.padding = const EdgeInsets.all(13),
    this.color = Colors.white,
    this.action,
    this.gradient,
    this.border = false,
  });
  @override
  Widget build(BuildContext context) => Material(
    color: color,
    clipBehavior: Clip.antiAlias,
    borderRadius: BorderRadius.circular(15),
    child: Ink(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(15),
        border: border ? Border.all(color: const Color(0xffd8e3ea)) : null,
      ),
      child: InkWell(
        onTap: action,
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

class PavilionRender extends StatelessWidget {
  const PavilionRender({super.key});
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(15),
    child: AspectRatio(
      aspectRatio: 353 / 126,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/pavilion/pavilion.png',
            fit: BoxFit.cover,
            semanticLabel: 'Afterlight pavilion, model M04',
          ),
          PositionedDirectional(
            start: 11,
            bottom: 10,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: navy,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 5,
                ),
                child: pavilionText(
                  'AF–018  /  MODEL M04',
                  11,
                  color: Colors.white,
                  weight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Progress extends StatelessWidget {
  final int count;
  final String caption;
  const _Progress(this.count, this.caption);
  @override
  Widget build(BuildContext context) => _Card(
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: pavilionText(
                caption,
                14,
                color: navy,
                weight: FontWeight.bold,
              ),
            ),
            const SizedBox(width: 8),
            pavilionText(
              '${20 * count}%',
              19,
              color: navy,
              weight: FontWeight.bold,
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (var i = 0; i < 5; i++) ...[
              if (i > 0) const SizedBox(width: 5),
              Expanded(
                child: Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: i < count
                        ? const Color(0xff275f80)
                        : const Color(0xffd9e4ec),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 9),
        pavilionText(
          '$count of 5 milestones complete',
          11,
          color: pavilionMuted,
          weight: FontWeight.w500,
        ),
      ],
    ),
  );
}

class _Milestones extends StatelessWidget {
  final int count;
  const _Milestones(this.count);
  static const names = [
    'PDF presentation attached',
    'Team member approval',
    'Branding reviewed and handed off',
    'Client approved presentation',
    'Client approved CAD drawing',
  ];
  @override
  Widget build(BuildContext context) => _Card(
    Column(
      children: [
        for (final (i, name) in names.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 10,
                  backgroundColor: i < count
                      ? const Color(0xff206960)
                      : i == count
                      ? navy
                      : const Color(0xffe0e8ef),
                  child: i < count
                      ? const Icon(Icons.check, size: 13, color: Colors.white)
                      : pavilionText(
                          '${i + 1}',
                          10,
                          color: i == count ? Colors.white : pavilionMuted,
                          weight: FontWeight.bold,
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: pavilionText(
                    name,
                    13,
                    color: i <= count ? pavilionInk : pavilionMuted,
                    weight: i == count ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

class _Details extends StatelessWidget {
  final List<List<dynamic>> rows;
  const _Details(this.rows);
  @override
  Widget build(BuildContext context) => _Card(
    Column(
      children: [
        for (final (i, row) in rows.indexed) ...[
          if (i > 0) const Divider(height: 1, color: Color(0xffe4ecf1)),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: pavilionText(row[0], 12, color: pavilionMuted),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: pavilionText(
                    row[1],
                    13,
                    align: TextAlign.end,
                    weight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    ),
    padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 13),
  );
}

class _Notice extends StatelessWidget {
  final String title, message, style;
  const _Notice(this.title, this.message, this.style);
  @override
  Widget build(BuildContext context) => _Card(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        pavilionText(
          title,
          13,
          color: style == 'dark' ? const Color(0xfff2daa9) : navy,
          weight: FontWeight.bold,
        ),
        const SizedBox(height: 6),
        pavilionText(
          message,
          14,
          color: style == 'dark' ? Colors.white : pavilionInk,
        ),
      ],
    ),
    color: switch (style) {
      'dark' => navy,
      'ok' => const Color(0xffdeefe9),
      'warn' => const Color(0xfff8eddb),
      _ => const Color(0xffe7eef4),
    },
  );
}

Widget pavilionIcon(String name, double size) => SvgPicture.asset(
  'assets/pavilion/$name.svg',
  width: name == 'chevron' ? 4.63 : size,
  height: name == 'chevron' ? 7.5 : size,
  excludeFromSemantics: true,
);

class _LinkTile extends StatelessWidget {
  final String title, subtitle, icon;
  final VoidCallback tap;
  const _LinkTile(this.title, this.subtitle, this.icon, this.tap);
  @override
  Widget build(BuildContext context) => _Card(
    Row(
      children: [
        Container(
          width: 37,
          height: 37,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _tile,
            borderRadius: BorderRadius.circular(11),
          ),
          child: pavilionIcon(
            const {
              'help outline': 'tips',
              'description': 'website',
              'view in ar': 'model',
              'picture as pdf': 'pdf',
            }[icon]!,
            37,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              pavilionText(title, 15, weight: FontWeight.w500),
              const SizedBox(height: 5),
              pavilionText(subtitle, 12, color: pavilionMuted),
            ],
          ),
        ),
        const SizedBox(width: 6),
        pavilionIcon('chevron', 15),
      ],
    ),
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 12),
    action: tap,
    gradient: const LinearGradient(
      colors: [Color(0xfffcfdfe), Color(0xffdeebf1)],
    ),
  );
}

class _FileCard extends StatelessWidget {
  final bool cad;
  final int p, c;
  final VoidCallback tap;
  const _FileCard(this.cad, this.p, this.c, this.tap);
  @override
  Widget build(BuildContext context) {
    final name = cad ? 'AF018_M04_P0${p}_C0$c.dwg' : 'AF018_M04_P0$p.pdf';
    final size = cad
        ? const {
            '11': '18.6 MB',
            '12': '19.1 MB',
            '21': '18.8 MB',
            '22': '19.3 MB',
          }['$p$c']!
        : (p == 1 ? '6.4 MB' : '6.8 MB');
    return _Card(
      Row(
        children: [
          Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: cad ? const Color(0xffe1eef2) : const Color(0xffeee8f6),
              borderRadius: BorderRadius.circular(11),
            ),
            child: pavilionText(
              cad ? 'DWG' : 'PDF',
              12,
              color: cad ? navy : const Color(0xff594272),
              weight: FontWeight.bold,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                pavilionText(name, 14, weight: FontWeight.bold),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 3,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    pavilionText(
                      size,
                      13,
                      color: navy,
                      weight: FontWeight.bold,
                    ),
                    pavilionText(
                      cad
                          ? 'Drawing C0$c · millimetres'
                          : '3 pages · Presentation P0$p',
                      11,
                      color: pavilionMuted,
                    ),
                  ],
                ),
              ],
            ),
          ),
          pavilionIcon('chevron', 13),
        ],
      ),
      action: tap,
      border: true,
    );
  }
}

class _Drawing extends StatelessWidget {
  const _Drawing();
  @override
  Widget build(BuildContext context) => Semantics(
    label:
        'Pavilion floor plan, 6,000 by 4,000 millimetres, with entrance and branding wall',
    child: _Card(
      AspectRatio(
        aspectRatio: 353 / 202,
        child: CustomPaint(painter: const _PlanPainter()),
      ),
      padding: EdgeInsets.zero,
      color: const Color(0xfff9fcfe),
      border: true,
    ),
  );
}

class _PlanPainter extends CustomPainter {
  const _PlanPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 353, size.height / 202);
    final pen = Paint();
    void bar(double x, double y, double w, double h, Color color) =>
        canvas.drawRect(Rect.fromLTWH(x, y, w, h), pen..color = color);
    void caption(String value, double x, double y, double font, Color color) {
      final t = TextPainter(
        text: TextSpan(
          text: value,
          style: TextStyle(
            fontSize: font,
            color: color,
            fontWeight: FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      t.paint(canvas, Offset(x, y));
    }

    const grid = Color(0xffedf2f5),
        wall = Color(0xff224b6d),
        entry = Color(0xff246d70);
    for (var i = 0; i < 9; i++) {
      bar(15, 36 + i * 17, 322, 1, grid);
    }
    for (var i = 0; i < 16; i++) {
      bar(17 + i * 21, 31, 1, 145, grid);
    }
    bar(92, 53, 149, 3, wall);
    bar(92, 53, 3, 99, wall);
    bar(238, 53, 3, 99, wall);
    bar(92, 149, 45, 3, entry);
    bar(174, 149, 67, 3, entry);
    bar(120, 77, 80, 6, const Color(0xff99b7c9));
    caption('PAVILION  /  PLAN', 13, 10, 11, pavilionMuted);
    caption('6,000 mm', 140, 33, 10, navy);
    caption('4,000 mm', 245, 92, 10, navy);
    caption('Entrance', 131, 155, 10, entry);
    caption('Schematic preview · A1 sheet', 13, 179, 11, pavilionMuted);
  }

  @override
  bool shouldRepaint(_PlanPainter oldDelegate) => false;
}
