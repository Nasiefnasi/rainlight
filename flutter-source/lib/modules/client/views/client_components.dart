import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../controllers/app_controller.dart';
import '../../../models/domain.dart';
import '../../../views/style.dart';

Color clientInk(BuildContext context) =>
    Theme.of(context).brightness == Brightness.light ? navy : Colors.white;

Color clientPaper(BuildContext context) =>
    Theme.of(context).brightness == Brightness.light
    ? const Color(0xfff4f8f7)
    : Theme.of(context).scaffoldBackgroundColor;

class ClientPhoto extends StatefulWidget {
  const ClientPhoto(this.record, {super.key, this.fit = BoxFit.cover});

  final Entry record;
  final BoxFit fit;

  @override
  State<ClientPhoto> createState() => _ClientPhotoState();
}

class _ClientPhotoState extends State<ClientPhoto> {
  Future<Uint8List?>? _bytes;

  void _load() {
    _bytes =
        widget.record.fields['contentType']?.toString().startsWith('image/') ==
            true
        ? app.download(widget.record)
        : null;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ClientPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.record.id != widget.record.id ||
        oldWidget.record.revision != widget.record.revision) {
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final asset = switch (widget.record.fields['photo']) {
      'forum' => 'assets/brand/forum.jpg',
      'pavilion' => 'assets/pavilion/pavilion.png',
      _ => null,
    };
    final placeholder = DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [navy, Color(0xff306a70)]),
      ),
      child: Center(
        child: Icon(
          widget.record.kind == Kind.artwork
              ? Icons.layers_outlined
              : Icons.image_outlined,
          color: const Color(0xffc5e2df),
          size: 37,
        ),
      ),
    );
    if (_bytes != null) {
      return FutureBuilder<Uint8List?>(
        future: _bytes,
        builder: (context, state) => state.data == null
            ? placeholder
            : Image.memory(
                state.data!,
                fit: widget.fit,
                errorBuilder: (_, _, _) => placeholder,
              ),
      );
    }
    return asset == null ? placeholder : Image.asset(asset, fit: widget.fit);
  }
}

class ClientSelectedProject extends StatelessWidget {
  const ClientSelectedProject({
    super.key,
    required this.title,
    required this.onTap,
  });
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: navy,
    borderRadius: BorderRadius.circular(20),
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      title: Text(
        tr2('Your project', 'مشروعك'),
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(title, style: const TextStyle(color: Color(0xffdceeed))),
      trailing: const Icon(Icons.keyboard_arrow_down, color: Colors.white),
      onTap: onTap,
    ),
  );
}

class ClientRating extends StatelessWidget {
  const ClientRating(this.rating, {super.key, this.onChanged});
  final int rating;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    children: [
      for (int i = 1; i <= 5; i++)
        if (onChanged == null)
          Icon(
            i <= rating ? Icons.star : Icons.star_border,
            color: const Color(0xffa56625),
            size: 23,
          )
        else
          IconButton(
            tooltip: tr2('${numberFmt(i)} stars', '${numberFmt(i)} نجوم'),
            onPressed: () => onChanged!(i),
            icon: Icon(
              i <= rating ? Icons.star : Icons.star_border,
              color: const Color(0xffa56625),
            ),
          ),
    ],
  );
}

class ClientAction extends StatelessWidget {
  const ClientAction(this.title, {super.key, required this.onPressed});
  final String title;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onPressed,
    style: FilledButton.styleFrom(
      backgroundColor: navy,
      foregroundColor: Colors.white,
      minimumSize: const Size.fromHeight(48),
      shape: const StadiumBorder(),
    ),
    child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
  );
}
