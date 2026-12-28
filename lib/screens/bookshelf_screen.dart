import 'package:flutter/material.dart';

import '../models/book_record.dart';
import '../services/hon_no_ura_service.dart';
import '../theme/app_theme.dart';
import '../widgets/library_widgets.dart';

enum ShelfSortOrder {
  registeredNewest,
  registeredOldest,
  completedNewest,
  titleAsc,
  authorAsc,
}

extension ShelfSortOrderX on ShelfSortOrder {
  String get label => switch (this) {
    ShelfSortOrder.registeredNewest => '登録日新しい順',
    ShelfSortOrder.registeredOldest => '登録日古い順',
    ShelfSortOrder.completedNewest => '読了日新しい順',
    ShelfSortOrder.titleAsc => 'タイトル順',
    ShelfSortOrder.authorAsc => '著者順',
  };
}

class BookshelfScreen extends StatefulWidget {
  const BookshelfScreen({
    super.key,
    required this.books,
    required this.initialFilter,
    required this.onFilterChanged,
    required this.onBookTap,
    required this.honNoUraCatalog,
    required this.showHonNoUraLinks,
    required this.onOpenUrl,
  });

  final List<BookRecord> books;
  final ReadingStatus? initialFilter;
  final ValueChanged<ReadingStatus?> onFilterChanged;
  final ValueChanged<BookRecord> onBookTap;
  final HonNoUraCatalog honNoUraCatalog;
  final bool showHonNoUraLinks;
  final Future<void> Function(Uri uri) onOpenUrl;

  @override
  State<BookshelfScreen> createState() => _BookshelfScreenState();
}

class _BookshelfScreenState extends State<BookshelfScreen> {
  late ReadingStatus? filter;
  String query = '';
  ShelfSortOrder sortOrder = ShelfSortOrder.registeredNewest;
  bool gridView = true;

  @override
  void initState() {
    super.initState();
    filter = widget.initialFilter;
  }

  @override
  void didUpdateWidget(covariant BookshelfScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialFilter != widget.initialFilter) {
      filter = widget.initialFilter;
    }
  }

  void _setFilter(ReadingStatus? next) {
    setState(() => filter = next);
    widget.onFilterChanged(next);
  }

  List<BookRecord> _sortedAndFiltered() {
    final q = query.trim().toLowerCase();
    final filtered = widget.books
        .where(
          (b) =>
              (filter == null || b.status == filter) &&
              (q.isEmpty ||
                  b.title.toLowerCase().contains(q) ||
                  b.author.toLowerCase().contains(q) ||
                  (b.isbn?.toLowerCase().contains(q) ?? false)),
        )
        .toList();

    filtered.sort((a, b) => switch (sortOrder) {
      ShelfSortOrder.registeredNewest => b.registeredAt.compareTo(
        a.registeredAt,
      ),
      ShelfSortOrder.registeredOldest => a.registeredAt.compareTo(
        b.registeredAt,
      ),
      ShelfSortOrder.completedNewest => () {
        final ac = a.latestCompletion;
        final bc = b.latestCompletion;
        if (ac == null && bc == null) {
          return b.registeredAt.compareTo(a.registeredAt);
        }
        if (ac == null) return 1;
        if (bc == null) return -1;
        return bc.compareTo(ac);
      }(),
      ShelfSortOrder.titleAsc => a.title.compareTo(b.title),
      ShelfSortOrder.authorAsc => a.author.compareTo(b.author),
    });
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final shown = _sortedAndFiltered();
    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'MY LIBRARY',
                              style: TextStyle(
                                color: C.clay,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 2,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text('本棚', style: serif(30)),
                          ],
                        ),
                      ),
                      Text(
                        '${shown.length}冊',
                        style: const TextStyle(color: C.muted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    children: [
                      TextField(
                        onChanged: (v) => setState(() => query = v),
                        decoration: const InputDecoration(
                          hintText: 'タイトル・著者・ISBNで検索',
                          prefixIcon: Icon(Icons.search),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _SortMenuButton(
                            order: sortOrder,
                            onSelected: (next) =>
                                setState(() => sortOrder = next),
                          ),
                          const Spacer(),
                          _ViewSwitch(
                            gridView: gridView,
                            onChanged: (val) => setState(() => gridView = val),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            FilterButton(
                              label: 'すべて',
                              count: widget.books.length,
                              active: filter == null,
                              onTap: () => _setFilter(null),
                            ),
                            for (final s in ReadingStatus.values)
                              FilterButton(
                                label: s.label,
                                count: widget.books
                                    .where((b) => b.status == s)
                                    .length,
                                dotColor: s.color,
                                active: filter == s,
                                onTap: () => _setFilter(s),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Divider(),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (shown.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    '条件に一致する本はありません。',
                    style: TextStyle(color: C.muted, fontSize: 13),
                  ),
                ),
              ),
            )
          else if (gridView)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 128),
              sliver: SliverLayoutBuilder(
                builder: (_, box) {
                  final w = box.crossAxisExtent;
                  final cols = w >= 1000
                      ? 6
                      : w >= 700
                      ? 5
                      : w >= 480
                      ? 4
                      : 3;
                  return SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: cols,
                      mainAxisSpacing: 22,
                      crossAxisSpacing: 14,
                      childAspectRatio: .48,
                    ),
                    delegate: SliverChildBuilderDelegate((_, i) {
                      final book = shown[i];
                      final match = widget.showHonNoUraLinks
                          ? widget.honNoUraCatalog.findMatch(book)
                          : null;
                      return ShelfBook(
                        book: book,
                        honNoUraWork: match,
                        onTap: () => widget.onBookTap(book),
                        onOpenHonNoUra: match == null
                            ? null
                            : () => widget.onOpenUrl(match.workUrl),
                      );
                    }, childCount: shown.length),
                  );
                },
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 128),
              sliver: SliverList.separated(
                itemCount: shown.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  final book = shown[i];
                  final match = widget.showHonNoUraLinks
                      ? widget.honNoUraCatalog.findMatch(book)
                      : null;
                  return ShelfListRow(
                    book: book,
                    honNoUraWork: match,
                    onTap: () => widget.onBookTap(book),
                    onOpenHonNoUra: match == null
                        ? null
                        : () => widget.onOpenUrl(match.workUrl),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _SortMenuButton extends StatelessWidget {
  const _SortMenuButton({required this.order, required this.onSelected});

  final ShelfSortOrder order;
  final ValueChanged<ShelfSortOrder> onSelected;

  @override
  Widget build(BuildContext context) => PopupMenuButton<ShelfSortOrder>(
    tooltip: '並び替え',
    initialValue: order,
    onSelected: onSelected,
    color: C.surface,
    itemBuilder: (_) => [
      for (final item in ShelfSortOrder.values)
        PopupMenuItem(
          value: item,
          child: Row(
            children: [
              Icon(
                item == order ? Icons.check : Icons.circle,
                size: item == order ? 16 : 0,
                color: C.forest,
              ),
              SizedBox(width: item == order ? 8 : 24),
              Text(item.label, style: const TextStyle(fontSize: 13)),
            ],
          ),
        ),
    ],
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: C.surface,
        border: Border.all(color: C.line),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.swap_vert, size: 15, color: C.muted),
          const SizedBox(width: 5),
          Text(
            order.label,
            style: const TextStyle(
              color: C.ink,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 3),
          const Icon(Icons.arrow_drop_down, size: 16, color: C.muted),
        ],
      ),
    ),
  );
}

class _ViewSwitch extends StatelessWidget {
  const _ViewSwitch({required this.gridView, required this.onChanged});

  final bool gridView;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: C.surface,
      border: Border.all(color: C.line),
      borderRadius: BorderRadius.circular(8),
    ),
    clipBehavior: Clip.antiAlias,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _item(
          tooltip: 'グリッド表示',
          icon: Icons.grid_view_outlined,
          active: gridView,
          onTap: () => onChanged(true),
        ),
        _item(
          tooltip: 'リスト表示',
          icon: Icons.view_agenda_outlined,
          active: !gridView,
          onTap: () => onChanged(false),
        ),
      ],
    ),
  );

  Widget _item({
    required String tooltip,
    required IconData icon,
    required bool active,
    required VoidCallback onTap,
  }) => Semantics(
    button: true,
    label: tooltip,
    child: InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        color: active ? C.forestSoft : Colors.transparent,
        child: Icon(icon, size: 18, color: active ? C.forest : C.muted),
      ),
    ),
  );
}

class FilterButton extends StatelessWidget {
  const FilterButton({
    super.key,
    required this.label,
    required this.count,
    required this.active,
    required this.onTap,
    this.dotColor,
  });

  final String label;
  final int count;
  final bool active;
  final VoidCallback onTap;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Material(
      color: active ? C.forest : C.surface,
      shape: StadiumBorder(
        side: BorderSide(color: active ? C.forest : C.line),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (dotColor != null) ...[
                StatusDot(
                  color: active ? Colors.white : dotColor!,
                  size: 6.5,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                '$label $count',
                style: TextStyle(
                  color: active ? Colors.white : C.ink,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class ShelfBook extends StatelessWidget {
  const ShelfBook({
    super.key,
    required this.book,
    required this.onTap,
    this.honNoUraWork,
    this.onOpenHonNoUra,
  });

  final BookRecord book;
  final VoidCallback onTap;
  final HonNoUraWork? honNoUraWork;
  final VoidCallback? onOpenHonNoUra;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '${book.title}、${book.author}、${book.status.label}',
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (_, box) => Stack(
                fit: StackFit.expand,
                children: [
                  BookCover(
                    book: book,
                    width: box.maxWidth,
                    height: box.maxHeight,
                  ),
                  if (book.readCount > 1)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: C.forest,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '×${book.readCount}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            book.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: serif(12.5, height: 1.3),
          ),
          const SizedBox(height: 2),
          Text(
            book.author,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: C.muted, fontSize: 10.5),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              StatusDot(color: book.status.color, size: 6),
              const SizedBox(width: 4),
              Text(
                book.status.label,
                style: TextStyle(
                  color: book.status.color,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          if (honNoUraWork != null && onOpenHonNoUra != null) ...[
            const SizedBox(height: 5),
            HonNoUraPill(onTap: onOpenHonNoUra!),
          ],
        ],
      ),
    ),
  );
}

class ShelfListRow extends StatelessWidget {
  const ShelfListRow({
    super.key,
    required this.book,
    required this.onTap,
    this.honNoUraWork,
    this.onOpenHonNoUra,
  });

  final BookRecord book;
  final VoidCallback onTap;
  final HonNoUraWork? honNoUraWork;
  final VoidCallback? onOpenHonNoUra;

  @override
  Widget build(BuildContext context) => Material(
    color: C.surface,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: C.line),
      borderRadius: BorderRadius.circular(10),
    ),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            BookCover(book: book, width: 48, height: 70),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    book.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: serif(15, height: 1.3),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    book.author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: C.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      StatusBadge(status: book.status),
                      if (book.readCount > 1)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: C.forestSoft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '×${book.readCount} 再読',
                            style: const TextStyle(
                              color: C.forest,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      if (honNoUraWork != null && onOpenHonNoUra != null)
                        HonNoUraPill(onTap: onOpenHonNoUra!),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: C.muted, size: 20),
          ],
        ),
      ),
    ),
  );
}
