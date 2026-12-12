import 'package:flutter/material.dart';

import '../../../controllers/app_controller.dart';
import '../../../views/style.dart';
import '../models/client_project.dart';
import '../views/client_components.dart';

class ClientHomeView extends StatelessWidget {
  const ClientHomeView({
    super.key,
    required this.projects,
    required this.onOpen,
  });
  final List<ClientProject> projects;
  final ValueChanged<ClientProject> onOpen;

  @override
  Widget build(BuildContext context) {
    final past = projects.where((project) => project.completed).toList();
    final active = projects.where((project) => !project.completed).toList();
    final events = [
      if (active.isNotEmpty) active.first,
      ...past,
      ...active.skip(1),
    ];
    final photos = [
      for (final project in past)
        ...project.photos.map((photo) => (project, photo)),
    ];
    return ListView(
      key: const PageStorageKey('client-home'),
      padding: const EdgeInsets.only(top: 15, bottom: 12),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 16),
          child: Text(
            tr2('Your events', 'فعالياتك'),
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              fontSize: 28,
              color: clientInk(context),
            ),
          ),
        ),
        if (projects.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Text(
              tr2(
                'Your shared projects will appear here.',
                'ستظهر مشاريعك المشتركة هنا.',
              ),
            ),
          )
        else
          _EventCarousel(events: events, onOpen: onOpen),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 15, 22, 13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Divider(),
              const SizedBox(height: 10),
              Text(
                tr2('Photos', 'الصور'),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: clientInk(context),
                ),
              ),
              Text(tr2('Past events', 'الفعاليات السابقة')),
              if (photos.isEmpty)
                Text(
                  tr2(
                    'No photos from past events yet.',
                    'لا توجد صور لفعاليات سابقة بعد.',
                  ),
                ),
            ],
          ),
        ),
        if (photos.isNotEmpty)
          SizedBox(
            height: 201,
            child: ListView.separated(
              key: const PageStorageKey('client-past-photos'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 22),
              itemCount: photos.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, i) {
                final (project, photo) = photos[i];
                return SizedBox(
                  width: 157,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(15),
                          child: InkWell(
                            onTap: () => showDialog<void>(
                              context: context,
                              builder: (_) => Dialog(
                                child: AspectRatio(
                                  aspectRatio: 1.35,
                                  child: ClientPhoto(
                                    photo,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              ),
                            ),
                            child: SizedBox.expand(child: ClientPhoto(photo)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        titleOf(project.project),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _EventCarousel extends StatefulWidget {
  const _EventCarousel({required this.events, required this.onOpen});
  final List<ClientProject> events;
  final ValueChanged<ClientProject> onOpen;

  @override
  State<_EventCarousel> createState() => _EventCarouselState();
}

class _EventCarouselState extends State<_EventCarousel> {
  int position = 0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = (constraints.maxWidth - 93).clamp(186.0, 338.0);
      final index = position.clamp(0, widget.events.length - 1);
      final event = widget.events[index];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 294,
            child: NotificationListener<ScrollEndNotification>(
              onNotification: (notification) {
                if (notification.metrics.axis != Axis.horizontal) return false;
                final index = (notification.metrics.pixels / (width + 16))
                    .round()
                    .clamp(0, widget.events.length - 1);
                if (index != position) setState(() => position = index);
                return false;
              },
              child: ListView.separated(
                key: const PageStorageKey('client-event-carousel'),
                padding: const EdgeInsets.symmetric(horizontal: 22),
                scrollDirection: Axis.horizontal,
                itemCount: widget.events.length,
                separatorBuilder: (_, _) => const SizedBox(width: 16),
                itemBuilder: (context, i) => SizedBox(
                  width: width,
                  child: _EventCard(
                    project: widget.events[i],
                    onTap: () => widget.onOpen(widget.events[i]),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 3, 22, 0),
            child: Row(
              children: [
                Expanded(
                  child: TextButton(
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      foregroundColor: clientInk(context),
                      alignment: AlignmentDirectional.centerStart,
                    ),
                    onPressed: () => widget.onOpen(event),
                    child: Text(
                      event.completed
                          ? tr2('Open previous event', 'افتح الفعالية السابقة')
                          : tr2(
                              'Open current presentation',
                              'افتح العرض الحالي',
                            ),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                if (widget.events.length > 1)
                  Row(
                    children: [
                      for (
                        var dot = 0;
                        dot < widget.events.length.clamp(1, 5);
                        dot++
                      )
                        Container(
                          width: (dot == index.clamp(0, 4)) ? 14 : 5,
                          height: 5,
                          margin: const EdgeInsetsDirectional.only(start: 6),
                          decoration: BoxDecoration(
                            color: (dot == index.clamp(0, 4))
                                ? const Color(0xff16746f)
                                : const Color(0xffb7c8c9),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.project, required this.onTap});
  final ClientProject project;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    borderRadius: BorderRadius.circular(18),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClientPhoto(project.cover),
          PositionedDirectional(
            start: 13,
            top: 13,
            child: _CardBadge(
              text: project.completed
                  ? tr2('PREVIOUS WORK', 'عمل سابق')
                  : tr2('CURRENT WORK', 'العمل الحالي'),
            ),
          ),
          if (project.completed)
            if (project.review?.rating case final int rating)
              PositionedDirectional(
                end: 13,
                top: 13,
                child: _CardBadge(text: '★ ${numberFmt(rating)}/5'),
              ),
          PositionedDirectional(
            start: 10,
            end: 10,
            bottom: 10,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: navy,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titleOf(project.project),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (project.type.isNotEmpty)
                      Text(
                        project.type,
                        style: const TextStyle(color: Color(0xffdceeed)),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _CardBadge extends StatelessWidget {
  const _CardBadge({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: navy,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}
