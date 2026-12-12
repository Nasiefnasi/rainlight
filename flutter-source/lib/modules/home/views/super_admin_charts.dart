part of 'super_admin_home.dart';

const _designColors = [Color(0xff204777), Color(0xff4b8fa7), Color(0xffd3ad59)];

class _DesignMixChart extends StatelessWidget {
  const _DesignMixChart(this.counts);

  final List<int> counts;

  @override
  Widget build(BuildContext context) {
    final total = counts.fold(0, (sum, count) => sum + count);
    final labels = [
      tr2('2D branding', 'الهوية ثنائية الأبعاد'),
      tr2('3D models', 'النماذج ثلاثية الأبعاد'),
      tr2('In review', 'قيد المراجعة'),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final diameter = (constraints.maxWidth * .32).clamp(72.0, 118.0);
        return Row(
          children: [
            SizedBox(
              width: diameter,
              height: diameter,
              child: CustomPaint(
                painter: _WorkflowDonut(
                  counts,
                  colors: _designColors,
                  stroke: 14,
                  inset: 7,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        numberFmt(total),
                        style: const TextStyle(
                          color: navy,
                          fontSize: 23,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        tr2('items', 'عناصر'),
                        style: const TextStyle(color: _muted, fontSize: 10),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                children: [
                  for (final (i, label) in labels.indexed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: _designColors[i],
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              label,
                              style: const TextStyle(color: _ink, fontSize: 12),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${numberFmt(total == 0 ? 0 : (counts[i] * 100 / total).round())}%',
                            style: const TextStyle(
                              color: navy,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SalesTrendChart extends StatelessWidget {
  const _SalesTrendChart({required this.ticks, required this.values});

  final List<String> ticks;
  final List<int> values;

  @override
  Widget build(BuildContext context) {
    final ceiling = math.max(2, (values.fold(0, math.max) / 2).ceil() * 2);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 96,
            width: 25,
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final value in [ceiling, ceiling ~/ 2, 0])
                    Text(
                      numberFmt(value),
                      style: const TextStyle(color: _muted, fontSize: 10),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Column(
              children: [
                Semantics(
                  label: [
                    for (final (i, tick) in ticks.indexed)
                      '$tick: ${numberFmt(values[i])}',
                  ].join(', '),
                  child: SizedBox(
                    height: 96,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _SalesTrendPainter(
                        values,
                        ceiling,
                        numberFmt(values.last),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    for (final tick in ticks)
                      Expanded(
                        child: Text(
                          tick,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          style: const TextStyle(color: _muted, fontSize: 9),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SalesTrendPainter extends CustomPainter {
  const _SalesTrendPainter(this.values, this.ceiling, this.lastLabel);

  final List<int> values;
  final int ceiling;
  final String lastLabel;

  @override
  void paint(Canvas canvas, Size size) {
    const top = 17.0;
    final bottom = size.height - 5;
    final points = [
      for (final (i, value) in values.indexed)
        Offset(
          size.width * (i + .5) / values.length,
          bottom - (bottom - top) * value / ceiling,
        ),
    ];
    final grid = Paint()
      ..color = _line
      ..strokeWidth = 1;
    for (final y in [top, (top + bottom) / 2, bottom]) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      line.lineTo(point.dx, point.dy);
    }
    final area = Path.from(line)
      ..lineTo(points.last.dx, bottom)
      ..lineTo(points.first.dx, bottom)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xffcde1ee), Color(0xfff8fbfd)],
        ).createShader(Rect.fromLTRB(0, top, size.width, bottom)),
    );
    const blue = Color(0xff244e6e);
    canvas.drawPath(
      line,
      Paint()
        ..color = blue
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
    for (final point in points) {
      canvas.drawCircle(point, 2.25, Paint()..color = blue);
    }
    final text = TextPainter(
      text: TextSpan(
        text: lastLabel,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final width = text.width + 16;
    final left = (points.last.dx - width / 2).clamp(
      0.0,
      math.max(0.0, size.width - width),
    );
    final rect = Rect.fromLTWH(
      left.toDouble(),
      math.max(0.0, points.last.dy - 20),
      width,
      16,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(6)),
      Paint()..color = navy,
    );
    text.paint(
      canvas,
      Offset(rect.center.dx - text.width / 2, rect.center.dy - text.height / 2),
    );
    text.dispose();
  }

  @override
  bool shouldRepaint(_SalesTrendPainter oldDelegate) =>
      !listEquals(oldDelegate.values, values) ||
      oldDelegate.ceiling != ceiling ||
      oldDelegate.lastLabel != lastLabel;
}
