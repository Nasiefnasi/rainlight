import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../views/style.dart';

class RainlightBottomNavigation extends StatelessWidget {
  final List<({IconData icon, String label})> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final Color backgroundColor;
  final double maxWidth;
  final double? tabSpacing;
  final bool fillWidth;

  const RainlightBottomNavigation({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    this.backgroundColor = const Color(0xff203b59),
    this.maxWidth = 400,
    this.tabSpacing,
    this.fillWidth = false,
  });

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: backgroundColor == Colors.transparent
        ? const SystemUiOverlayStyle(
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: Brightness.dark,
          )
        : const SystemUiOverlayStyle(
            systemNavigationBarColor: navy,
            systemNavigationBarIconBrightness: Brightness.light,
          ),
    child: ColoredBox(
      color: backgroundColor,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(10, 5, 10, 6),
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: navy,
                borderRadius: BorderRadius.circular(36),
                border: Border.all(color: const Color(0xff63779b)),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final gap = tabSpacing == null
                      ? constraints.maxWidth < 300
                            ? 4.0
                            : 7.0
                      : ((constraints.maxWidth - 296) / 3 + 4)
                            .clamp(4.0, tabSpacing!)
                            .toDouble();
                  final count = destinations.length;
                  final available = constraints.maxWidth - gap * (count - 1);
                  final collapsed = selectedIndex < 0 ? count : count - 1;
                  final circleWidth = math.min(
                    52.0,
                    available / (collapsed + (selectedIndex < 0 ? 0 : 1.5)),
                  );
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var index = 0; index < count; index++) ...[
                        if (index > 0) SizedBox(width: gap),
                        if (fillWidth)
                          Expanded(
                            flex: index == selectedIndex ? 6 : 4,
                            child: _destination(
                              index,
                              circleWidth,
                              selected: index == selectedIndex,
                            ),
                          )
                        else if (index == selectedIndex)
                          Expanded(
                            child: _destination(
                              index,
                              circleWidth,
                              selected: true,
                            ),
                          )
                        else
                          SizedBox(
                            width: circleWidth,
                            child: _destination(index, circleWidth),
                          ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _destination(int index, double size, {bool selected = false}) {
    final destination = destinations[index];
    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: Tooltip(
        message: destination.label,
        excludeFromSemantics: true,
        child: Material(
          color: selected ? Colors.white : const Color(0xffdbe9f3),
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onSelected(index),
            child: SizedBox(
              height: size,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    destination.icon,
                    size: fillWidth
                        ? math.min(25, size * .54)
                        : math.min(22, size * .48),
                    color: navy,
                  ),
                  if (selected) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      child: ExcludeSemantics(
                        child: fillWidth
                            ? FittedBox(
                                fit: BoxFit.scaleDown,
                                child: _destinationLabel(destination.label),
                              )
                            : _destinationLabel(destination.label),
                      ),
                    ),
                    const SizedBox(width: 3),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _destinationLabel(String label) => Text(
    label,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: const TextStyle(
      color: navy,
      fontSize: 12,
      fontWeight: FontWeight.w700,
    ),
  );
}
