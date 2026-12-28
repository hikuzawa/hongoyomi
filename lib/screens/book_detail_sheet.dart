import 'package:flutter/material.dart';

import '../models/book_record.dart';
import '../services/hon_no_ura_service.dart';
import '../theme/app_theme.dart';
import '../widgets/library_widgets.dart';

class BookDetailSheet extends StatefulWidget {
  const BookDetailSheet({
    super.key,
    required this.book,
    required this.onChanged,
    required this.onDelete,
    required this.honNoUraCatalog,
    required this.showHonNoUraLinks,
    required this.onOpenUrl,
    required this.onQuickAddRelated,
  });

  final BookRecord book;
  final VoidCallback onChanged;
  final VoidCallback onDelete;
  final HonNoUraCatalog honNoUraCatalog;
  final bool showHonNoUraLinks;
  final Future<void> Function(Uri uri) onOpenUrl;
  final void Function(HonNoUraWork work) onQuickAddRelated;

  @override
  State<BookDetailSheet> createState() => _BookDetailSheetState();
}

class _BookDetailSheetState extends State<BookDetailSheet> {
  void selectStatus(ReadingStatus status) {
    if (status == widget.book.status) return;
    setState(() => widget.book.changeStatus(status, DateTime.now()));
    widget.onChanged();
  }

  void startReread() {
    setState(() => widget.book.startReading(DateTime.now()));
    widget.onChanged();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('「${widget.book.title}」の再読を開始しました')),
    );
  }

  Future<void> editNote() async {
    final controller = TextEditingController(text: widget.book.note ?? '');
    final saved = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: C.surface,
        title: Text('ひとことメモ', style: serif(20)),
        content: SizedBox(
          width: 420,
          child: TextField(
            controller: controller,
            autofocus: true,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              hintText: '読み終えて残った一文や、読んだ日のことなど…',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('キャンセル'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (saved == null || !mounted) return;
    setState(() => widget.book.note = saved.isEmpty ? null : saved);
    widget.onChanged();
  }

  Future<void> edit() async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => BookEditDialog(book: widget.book),
    );
    if (changed == true && mounted) {
      setState(() {});
      widget.onChanged();
    }
  }

  Future<void> deleteBook() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: C.surface,
        title: const Text('本棚から削除しますか？'),
        content: Text('「${widget.book.title}」の読書履歴もこの端末から削除されます。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('キャンセル'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: C.clay),
            child: const Text('削除'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      widget.onDelete();
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.book;
    final honWork = widget.showHonNoUraLinks
        ? widget.honNoUraCatalog.findMatch(b)
        : null;
    final related = honWork == null
        ? const <HonNoUraWork>[]
        : widget.honNoUraCatalog.relatedWorks(honWork, limit: 2);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: .9,
      minChildSize: .58,
      maxChildSize: .96,
      builder: (_, controller) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 8, 0),
            child: Row(
              children: [
                const SizedBox(width: 40),
                const Expanded(child: Center(child: SheetHandle())),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  tooltip: '閉じる',
                  icon: const Icon(Icons.close, color: C.muted, size: 22),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(22, 6, 22, 40),
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BookCover(book: b, width: 96, height: 144),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              StatusBadge(status: b.status),
                              if (b.readCount > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    border: Border.all(color: C.line),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '${b.readCount}回読了',
                                    style: const TextStyle(
                                      color: C.muted,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              if (honWork != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: C.honCinnabar.withValues(alpha: .08),
                                    border: Border.all(
                                      color: C.honCinnabar.withValues(
                                        alpha: .4,
                                      ),
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    honWork.awardBadge,
                                    style: const TextStyle(
                                      color: C.honCinnabar,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(b.title, style: serif(22, height: 1.3)),
                          const SizedBox(height: 5),
                          Text(
                            b.author,
                            style: const TextStyle(
                              color: C.muted,
                              fontSize: 13.5,
                            ),
                          ),
                          if (b.publisher != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              b.publisher!,
                              style: const TextStyle(
                                color: C.muted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                _StatusSegmentedBar(
                  current: b.status,
                  onSelected: selectStatus,
                ),
                if (b.status == ReadingStatus.completed) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: startReread,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                      backgroundColor: C.surface,
                      side: const BorderSide(color: C.forest),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    icon: const Icon(Icons.replay, size: 18, color: C.clay),
                    label: const Text(
                      'もう一度読む（再読を開始）',
                      style: TextStyle(
                        color: C.ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ],
                if (honWork != null) ...[
                  const SizedBox(height: 24),
                  _HonNoUraSynergyCard(
                    work: honWork,
                    onOpenWork: () => widget.onOpenUrl(honWork.workUrl),
                    onOpenAward: () => widget.onOpenUrl(honWork.awardUrl),
                  ),
                  if (related.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    const SectionTitle(
                      eyebrow: 'FROM HON-NO-URA',
                      title: '同じ賞・関連のおすすめ作',
                    ),
                    const SizedBox(height: 10),
                    for (var i = 0; i < related.length; i++) ...[
                      if (i > 0) const SizedBox(height: 8),
                      _RelatedHonWorkTile(
                        work: related[i],
                        onOpen: () => widget.onOpenUrl(related[i].workUrl),
                        onQuickAdd: () => widget.onQuickAddRelated(related[i]),
                      ),
                    ],
                  ],
                ],
                const SizedBox(height: 28),
                SectionTitle(
                  eyebrow: 'READING TIMELINE',
                  title: '読書のあゆみ',
                  trailing: TextButton(
                    onPressed: edit,
                    style: TextButton.styleFrom(
                      foregroundColor: C.ink,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: const Size(0, 32),
                    ),
                    child: const Text('日付を編集', style: TextStyle(fontSize: 12)),
                  ),
                ),
                const SizedBox(height: 14),
                _ReadingTimeline(book: b),
                const SizedBox(height: 26),
                SectionTitle(
                  eyebrow: 'QUICK NOTE',
                  title: 'ひとことメモ',
                  trailing: TextButton(
                    onPressed: editNote,
                    style: TextButton.styleFrom(
                      foregroundColor: C.ink,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: const Size(0, 32),
                    ),
                    child: Text(
                      b.note == null ? '追加' : '編集',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Material(
                  color: C.paper,
                  shape: RoundedRectangleBorder(
                    side: const BorderSide(color: C.line),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: InkWell(
                    onTap: editNote,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        (b.note == null || b.note!.trim().isEmpty)
                            ? 'ひとことメモを残す…'
                            : b.note!,
                        style: TextStyle(
                          color: (b.note == null || b.note!.trim().isEmpty)
                              ? C.muted
                              : C.ink,
                          fontSize: 13.5,
                          height: 1.6,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                const SectionTitle(eyebrow: 'BOOK DETAILS', title: '書誌情報'),
                const SizedBox(height: 6),
                if (b.publisher != null)
                  DetailRow(
                    label: '出版社',
                    value: b.publisher!,
                    icon: Icons.apartment_outlined,
                  ),
                if (b.isbn != null)
                  DetailRow(label: 'ISBN', value: b.isbn!, icon: Icons.numbers),
                DetailRow(
                  label: '登録日',
                  value: fullDate(b.registeredAt),
                  icon: Icons.bookmark_added_outlined,
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: edit,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                    side: const BorderSide(color: C.line),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('本の情報と日付を編集'),
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: deleteBook,
                  style: TextButton.styleFrom(
                    foregroundColor: C.clay,
                    minimumSize: const Size.fromHeight(44),
                  ),
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text('本棚から削除'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusSegmentedBar extends StatelessWidget {
  const _StatusSegmentedBar({
    required this.current,
    required this.onSelected,
  });

  final ReadingStatus current;
  final ValueChanged<ReadingStatus> onSelected;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: C.paper,
      border: Border.all(color: C.line),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      children: [
        for (final status in ReadingStatus.values)
          Expanded(
            child: Semantics(
              button: true,
              selected: status == current,
              label: 'ステータスを${status.label}にする',
              child: Material(
                color: status == current ? C.forest : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                child: InkWell(
                  onTap: () => onSelected(status),
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 9,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          StatusDot(
                            color: status == current
                                ? Colors.white
                                : status.color,
                            size: 6,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            status.label,
                            style: TextStyle(
                              color: status == current ? Colors.white : C.ink,
                              fontSize: 12,
                              fontWeight: status == current
                                  ? FontWeight.w700
                                  : FontWeight.w600,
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
      ],
    ),
  );
}

class _HonNoUraSynergyCard extends StatelessWidget {
  const _HonNoUraSynergyCard({
    required this.work,
    required this.onOpenWork,
    required this.onOpenAward,
  });

  final HonNoUraWork work;
  final VoidCallback onOpenWork;
  final VoidCallback onOpenAward;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: C.paper,
      border: Border.all(color: C.line),
      borderRadius: BorderRadius.circular(10),
    ),
    clipBehavior: Clip.antiAlias,
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(width: 3.5, color: C.honCinnabar),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.menu_book_outlined,
                        size: 16,
                        color: C.honIndigo,
                      ),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '賞と裏話の本棚 · 執筆の裏話',
                          style: TextStyle(
                            color: C.honIndigo,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '「${work.hookStory}」',
                    style: const TextStyle(
                      color: C.ink,
                      fontSize: 13,
                      height: 1.55,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilledButton(
                        onPressed: onOpenWork,
                        style: FilledButton.styleFrom(
                          backgroundColor: C.honIndigo,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text(
                          '執筆の裏話をWebで読む ↗',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: onOpenAward,
                        style: TextButton.styleFrom(
                          foregroundColor: C.honIndigo,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                        ),
                        child: const Text(
                          '受賞一覧を見る ↗',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _RelatedHonWorkTile extends StatelessWidget {
  const _RelatedHonWorkTile({
    required this.work,
    required this.onOpen,
    required this.onQuickAdd,
  });

  final HonNoUraWork work;
  final VoidCallback onOpen;
  final VoidCallback onQuickAdd;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: C.surface,
      border: Border.all(color: C.line),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: onOpen,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  work.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: serif(14, height: 1.25),
                ),
                const SizedBox(height: 2),
                Text(
                  '${work.author} · ${work.awardBadge}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: C.muted, fontSize: 11),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          onPressed: onQuickAdd,
          style: OutlinedButton.styleFrom(
            foregroundColor: C.forest,
            side: const BorderSide(color: C.forest),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            minimumSize: const Size(0, 32),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          child: const Text(
            '＋ 読みたい',
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

class _ReadingTimeline extends StatelessWidget {
  const _ReadingTimeline({required this.book});
  final BookRecord book;

  @override
  Widget build(BuildContext context) {
    final items = <_TimelineItemData>[
      if (book.status == ReadingStatus.reading && book.currentStartedAt != null)
        _TimelineItemData(
          title: book.readCount > 0 ? '今回の再読（読書中）' : '読書中',
          detail: '${fullDate(book.currentStartedAt!)} 開始',
          badge: book.readingDaysSinceStart() == null
              ? null
              : '${book.readingDaysSinceStart()}日目',
          filledColor: C.clay,
        ),
      for (final session in book.sessions.reversed)
        _TimelineItemData(
          title: '${session.sequenceNumber}回目の読書',
          detail: session.startedAt != null && session.finishedAt != null
              ? '${fullDate(session.startedAt!)} 開始 → ${fullDate(session.finishedAt!)} 読了'
              : session.finishedAt != null
              ? '${fullDate(session.finishedAt!)} 読了'
              : session.startedAt != null
              ? '${fullDate(session.startedAt!)} 開始'
              : '日時未設定',
          badge: session.durationDays == null
              ? null
              : '${session.durationDays}日間',
          filledColor: C.forest,
        ),
      _TimelineItemData(
        title: '本棚に登録',
        detail: fullDate(book.registeredAt),
        filledColor: null,
      ),
    ];

    return Column(
      children: [
        for (var i = 0; i < items.length; i++)
          _TimelineRow(
            data: items[i],
            isLast: i == items.length - 1,
          ),
      ],
    );
  }
}

class _TimelineItemData {
  const _TimelineItemData({
    required this.title,
    required this.detail,
    this.badge,
    this.filledColor,
  });

  final String title;
  final String detail;
  final String? badge;
  final Color? filledColor;
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.data, required this.isLast});
  final _TimelineItemData data;
  final bool isLast;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 20,
          child: Column(
            children: [
              const SizedBox(height: 4),
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: data.filledColor ?? C.surface,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: data.filledColor ?? C.muted,
                    width: 1.5,
                  ),
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 1,
                    color: C.line,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      data.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: C.ink,
                      ),
                    ),
                    if (data.badge != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: data.filledColor == C.clay
                              ? C.clay.withValues(alpha: .12)
                              : C.forestSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          data.badge!,
                          style: TextStyle(
                            color: data.filledColor == C.clay
                                ? C.clay
                                : C.forest,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  data.detail,
                  style: const TextStyle(color: C.muted, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class BookEditDialog extends StatefulWidget {
  const BookEditDialog({super.key, required this.book});

  final BookRecord book;

  @override
  State<BookEditDialog> createState() => _BookEditDialogState();
}

class _BookEditDialogState extends State<BookEditDialog> {
  late final TextEditingController titleController;
  late final TextEditingController authorController;
  late final TextEditingController publisherController;
  late final TextEditingController isbnController;
  late final TextEditingController noteController;
  late DateTime registeredAt;
  DateTime? currentStartedAt;
  late final List<DateTime?> sessionStarts;
  late final List<DateTime?> sessionFinishes;

  @override
  void initState() {
    super.initState();
    final book = widget.book;
    titleController = TextEditingController(text: book.title);
    authorController = TextEditingController(text: book.author);
    publisherController = TextEditingController(text: book.publisher);
    isbnController = TextEditingController(text: book.isbn);
    noteController = TextEditingController(text: book.note);
    registeredAt = book.registeredAt;
    currentStartedAt = book.currentStartedAt;
    sessionStarts = [for (final session in book.sessions) session.startedAt];
    sessionFinishes = [for (final session in book.sessions) session.finishedAt];
  }

  @override
  void dispose() {
    titleController.dispose();
    authorController.dispose();
    publisherController.dispose();
    isbnController.dispose();
    noteController.dispose();
    super.dispose();
  }

  Future<DateTime?> pickDate(DateTime? current) => showDatePicker(
    context: context,
    initialDate: current ?? DateTime.now(),
    firstDate: DateTime(1900),
    lastDate: DateTime.now().add(const Duration(days: 366)),
  );

  void save() {
    final title = titleController.text.trim();
    if (title.isEmpty) return;
    final book = widget.book;
    book
      ..title = title
      ..author = authorController.text.trim().isEmpty
          ? '著者不明'
          : authorController.text.trim()
      ..publisher = publisherController.text.trim().isEmpty
          ? null
          : publisherController.text.trim()
      ..isbn = isbnController.text.trim().isEmpty
          ? null
          : isbnController.text.trim()
      ..note = noteController.text.trim().isEmpty
          ? null
          : noteController.text.trim()
      ..registeredAt = registeredAt
      ..currentStartedAt = currentStartedAt;
    for (var i = 0; i < book.sessions.length; i++) {
      book.sessions[i]
        ..startedAt = sessionStarts[i]
        ..finishedAt = sessionFinishes[i];
    }
    book.refreshStatusFromSessions();
    Navigator.pop(context, true);
  }

  Widget dateTile(
    String label,
    DateTime? value,
    ValueChanged<DateTime?> onSet,
  ) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label, style: const TextStyle(fontSize: 13)),
      subtitle: Text(value == null ? '未設定' : fullDate(value)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (value != null)
            IconButton(
              onPressed: () => setState(() => onSet(null)),
              tooltip: '日付を消す',
              icon: const Icon(Icons.clear, size: 18),
            ),
          IconButton(
            onPressed: () async {
              final selected = await pickDate(value);
              if (selected != null && mounted) setState(() => onSet(selected));
            },
            tooltip: '日付を選ぶ',
            icon: const Icon(Icons.calendar_month_outlined),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: C.surface,
    title: Text('本の情報と日付を編集', style: serif(20)),
    content: SizedBox(
      width: 520,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: titleController,
              decoration: const InputDecoration(labelText: 'タイトル'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: authorController,
              decoration: const InputDecoration(labelText: '著者'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: publisherController,
              decoration: const InputDecoration(labelText: '出版社'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: isbnController,
              decoration: const InputDecoration(labelText: 'ISBN'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: noteController,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'ひとことメモ'),
            ),
            const SizedBox(height: 14),
            const Divider(),
            dateTile(
              '本棚への登録日',
              registeredAt,
              (value) => registeredAt = value ?? registeredAt,
            ),
            if (widget.book.status == ReadingStatus.reading)
              dateTile(
                '今回の開始日',
                currentStartedAt,
                (value) => currentStartedAt = value,
              ),
            for (var i = 0; i < widget.book.sessions.length; i++) ...[
              const Divider(),
              Text(
                '${i + 1}回目',
                style: const TextStyle(
                  color: C.forest,
                  fontWeight: FontWeight.w700,
                ),
              ),
              dateTile(
                '開始日',
                sessionStarts[i],
                (value) => sessionStarts[i] = value,
              ),
              dateTile(
                '読了日',
                sessionFinishes[i],
                (value) => sessionFinishes[i] = value,
              ),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('キャンセル'),
      ),
      FilledButton(onPressed: save, child: const Text('保存')),
    ],
  );
}
