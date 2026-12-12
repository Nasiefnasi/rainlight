part of 'records.dart';

class _AdminLeaveQueue extends StatelessWidget {
  const _AdminLeaveQueue();

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    child: PageFrame(
      tr2('Review leave requests', 'مراجعة طلبات الإجازة'),
      Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xffedf2f6),
                borderRadius: BorderRadius.circular(17),
              ),
              child: TabBar(
                indicator: BoxDecoration(
                  color: navy,
                  borderRadius: BorderRadius.circular(14),
                ),
                indicatorSize: TabBarIndicatorSize.tab,
                indicatorPadding: const EdgeInsets.all(4),
                dividerHeight: 0,
                labelColor: Colors.white,
                unselectedLabelColor: muted,
                tabs: [
                  Tab(text: tr2('Pending', 'قيد المراجعة')),
                  Tab(text: tr2('Approved', 'المعتمدة')),
                  Tab(text: tr2('Rejected', 'المرفوضة')),
                ],
              ),
            ),
          ),
          const Expanded(
            child: TabBarView(
              children: [
                _AdminLeaveList(status: 'pending'),
                _AdminLeaveList(status: 'approved'),
                _AdminLeaveList(status: 'rejected'),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _AdminLeaveList extends StatelessWidget {
  const _AdminLeaveList({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) => Obx(() {
    final entries =
        app.of(Kind.leave).where((entry) => entry.status == status).toList()
          ..sort((a, b) => b.updated.compareTo(a.updated));
    final count = numberFmt(entries.length);
    final (heading, empty) = switch (status) {
      'approved' => (
        tr2('$count approved', '$count معتمدة'),
        tr2('No approved requests yet.', 'لا توجد طلبات معتمدة بعد.'),
      ),
      'rejected' => (
        tr2('$count rejected', '$count مرفوضة'),
        tr2('No rejected requests yet.', 'لا توجد طلبات مرفوضة بعد.'),
      ),
      _ => (
        tr2('$count awaiting approval', '$count بانتظار الموافقة'),
        tr2(
          'No leave requests awaiting approval.',
          'لا توجد طلبات إجازة بانتظار الموافقة.',
        ),
      ),
    };
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        Heading(heading),
        if (entries.isEmpty) Text(empty, style: const TextStyle(color: muted)),
        for (final entry in entries)
          _AdminLeaveApplicant(
            entry: entry,
            onOpen: () async {
              final result = await Get.to<String>(
                () => DetailView(entry.id),
                preventDuplicates: false,
              );
              if (context.mounted && result != null) {
                DefaultTabController.of(
                  context,
                ).animateTo(result == 'approved' ? 1 : 2);
              }
            },
          ),
      ],
    );
  });
}

class _AdminLeaveApplicant extends StatelessWidget {
  const _AdminLeaveApplicant({required this.entry, required this.onOpen});
  final Entry entry;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final name = app.person(entry.owner);
    final dates = ['start', 'due']
        .map((key) => displayValue(entry.fields[key], InputType.date))
        .where((date) => date.isNotEmpty)
        .toSet()
        .join(' – ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        padding: EdgeInsets.zero,
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: const Color(0xffdce8ef),
            foregroundColor: navy,
            child: Text(name.characters.take(1).toString()),
          ),
          title: Text(name),
          subtitle: dates.isEmpty ? null : Text(dates),
          trailing: const Icon(Icons.chevron_right),
          onTap: onOpen,
        ),
      ),
    );
  }
}

class _LeaveReview extends StatefulWidget {
  const _LeaveReview({
    required this.entry,
    required this.busy,
    required this.onDecision,
  });

  final Entry entry;
  final bool busy;
  final Future<bool> Function(String, String) onDecision;

  @override
  State<_LeaveReview> createState() => _LeaveReviewState();
}

class _LeaveReviewState extends State<_LeaveReview> {
  late final comments = TextEditingController(
    text: fieldText(widget.entry, 'managerComment'),
  );

  @override
  void dispose() {
    comments.dispose();
    super.dispose();
  }

  Future<void> _reject() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: false,
      enableDrag: false,
      builder: (context) => _RejectLeaveSheet(
        onSubmit: (reason) => widget.onDecision('rejected', reason),
      ),
    );
    if (mounted && saved == true) {
      Navigator.of(context).pop('rejected');
    }
  }

  Future<void> _approve() async {
    final reconsidering = widget.entry.status == 'rejected';
    final saved = await widget.onDecision(
      'approved',
      reconsidering ? '' : comments.text.trim(),
    );
    if (mounted && saved && reconsidering) {
      Navigator.of(context).pop('approved');
    }
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final member = app.me.value!;
    final actions = actionsFor(entry, member);
    final canApprove = actions.contains('approved');
    final canReject = actions.contains('rejected');
    final applicant = app.team.firstWhereOrNull(
      (person) => person.uid == entry.owner,
    );
    final start = DateTime.tryParse(fieldText(entry, 'start'));
    final end = DateTime.tryParse(fieldText(entry, 'due'));
    final reason = fieldText(entry, 'reason');
    final leaveType = fieldText(entry, 'leaveType');
    final cover = fieldText(entry, 'cover');
    final workingDays = num.tryParse(fieldText(entry, 'workingDays'));
    final workingHours = num.tryParse(fieldText(entry, 'workingHours'));
    final duration = start == null || end == null || end.isBefore(start)
        ? null
        : DateTime.utc(end.year, end.month, end.day)
                  .difference(DateTime.utc(start.year, start.month, start.day))
                  .inDays +
              1;
    final history = entry.fields['history'];
    final decision = history is List
        ? history.reversed.whereType<Map>().toList().firstWhereOrNull(
            (row) => row['state'] == entry.status,
          )
        : null;
    final savedComment = decision?['reason']?.toString().trim() ?? '';
    final details = [
      (tr2('Leave type', 'نوع الإجازة'), leaveType),
      (
        tr2('Dates', 'التواريخ'),
        [
          if (start != null) dateFmt(start),
          if (end != null && end != start) dateFmt(end),
        ].join(' – '),
      ),
      (
        tr2('Duration', 'المدة'),
        [
          if (workingDays != null && workingDays > 0)
            tr2(
              '${numberFmt(workingDays)} working days',
              '${numberFmt(workingDays)} أيام عمل',
            ),
          if (workingHours != null && workingHours > 0)
            tr2(
              '${numberFmt(workingHours)} working hours',
              '${numberFmt(workingHours)} ساعات عمل',
            ),
          if (workingDays == null && workingHours == null && duration != null)
            tr2(
              '${numberFmt(duration)} calendar days',
              '${numberFmt(duration)} أيام تقويمية',
            ),
        ].join(' · '),
      ),
      (tr2('Cover', 'البديل'), cover),
    ];
    return Scaffold(
      backgroundColor: ice,
      appBar: AppBar(
        backgroundColor: ice,
        foregroundColor: navy,
        centerTitle: true,
        leading: Padding(
          padding: const EdgeInsetsDirectional.only(
            start: 12,
            top: 6,
            bottom: 6,
          ),
          child: IconButton.filled(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xffdde9f1),
              foregroundColor: navy,
            ),
            onPressed: () => Navigator.maybePop(context),
            icon: const BackButtonIcon(),
          ),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/brand/logo.png', width: 33, height: 46),
            const SizedBox(width: 8),
            Text(
              tr2('People operations', 'عمليات الموارد البشرية'),
              style: const TextStyle(fontSize: 13, color: muted),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Text(
            tr2('Review leave request', 'مراجعة طلب الإجازة'),
            style: const TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.bold,
              color: navy,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            [
              applicant?.name ?? app.person(entry.owner),
              if (applicant != null && applicant.department.isNotEmpty)
                applicant.department,
            ].join(' / '),
            style: const TextStyle(color: muted),
          ),
          const SizedBox(height: 14),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: entry.status == 'pending'
                ? Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xffffefdd),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      tr2('Pending review', 'قيد المراجعة'),
                      style: const TextStyle(
                        color: Color(0xff934600),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  )
                : StateBadge(entry.status, leave: true),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xfff7fafb), Color(0xffccdee7)],
              ),
              borderRadius: BorderRadius.circular(19),
            ),
            child: Column(
              children: [
                for (final (index, (title, value)) in details.indexed) ...[
                  if (index > 0)
                    const Divider(height: 1, color: Color(0xffd7e4ed)),
                  _leaveValue(title, value.isEmpty ? '—' : value),
                ],
              ],
            ),
          ),
          if (reason.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              tr2('Reason', 'السبب'),
              style: const TextStyle(
                fontSize: 18,
                color: navy,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(reason, style: const TextStyle(fontSize: 15, color: muted)),
          ],
          if (canApprove || savedComment.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              tr2('Manager comments', 'تعليقات المدير'),
              style: const TextStyle(fontWeight: FontWeight.w600, color: navy),
            ),
            const SizedBox(height: 6),
            if (entry.status == 'rejected' && savedComment.isNotEmpty)
              Panel(child: Text(savedComment))
            else if (canApprove)
              TextField(
                controller: comments,
                minLines: 2,
                maxLines: 4,
                maxLength: 500,
                decoration: rainlightFieldDecoration(
                  context,
                  null,
                  Icons.edit_outlined,
                  multiline: true,
                ).copyWith(counterText: ''),
              )
            else
              Panel(child: Text(savedComment)),
          ],
        ],
      ),
      bottomNavigationBar: canApprove || canReject
          ? ColoredBox(
              color: Colors.white,
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                child: Row(
                  children: [
                    if (canApprove)
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: navy,
                            foregroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(50),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: widget.busy ? null : _approve,
                          child: Text(
                            tr2('Approve leave', 'الموافقة على الإجازة'),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    if (canApprove && canReject) const SizedBox(width: 10),
                    if (canReject)
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Theme.of(
                              context,
                            ).colorScheme.error,
                            minimumSize: const Size.fromHeight(50),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: widget.busy ? null : _reject,
                          child: Text(
                            tr2('Reject leave', 'رفض الإجازة'),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            )
          : null,
    );
  }

  Widget _leaveValue(String title, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 13, color: muted),
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

class _RejectLeaveSheet extends StatefulWidget {
  const _RejectLeaveSheet({required this.onSubmit});

  final Future<bool> Function(String) onSubmit;

  @override
  State<_RejectLeaveSheet> createState() => _RejectLeaveSheetState();
}

class _RejectLeaveSheetState extends State<_RejectLeaveSheet> {
  final form = GlobalKey<FormState>();
  final reason = TextEditingController();
  bool saving = false;

  @override
  void dispose() {
    reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (saving || !form.currentState!.validate()) return;
    setState(() => saving = true);
    final saved = await widget.onSubmit(reason.text.trim());
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Form(
            key: form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        tr2('Reject leave', 'رفض الإجازة'),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).closeButtonTooltip,
                      onPressed: saving
                          ? null
                          : () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  tr2(
                    'Tell the applicant why this request was rejected.',
                    'أخبر مقدم الطلب بسبب رفض الإجازة.',
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: reason,
                  enabled: !saving,
                  minLines: 2,
                  maxLines: 3,
                  maxLength: 500,
                  decoration: rainlightFieldDecoration(
                    context,
                    tr2('Rejection reason', 'سبب الرفض'),
                    Icons.edit_outlined,
                    multiline: true,
                  ).copyWith(counterText: ''),
                  validator: (value) => (value ?? '').trim().isEmpty
                      ? tr2('Enter a rejection reason.', 'أدخل سبب الرفض.')
                      : null,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: navy,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(50),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: saving ? null : _submit,
                  child: Text(tr2('Submit', 'إرسال')),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
