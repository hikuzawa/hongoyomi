import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/book_record.dart';
import '../theme/app_theme.dart';

class Brand extends StatelessWidget {
  const Brand({super.key, required this.compact});
  final bool compact;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '本ごよみ 読書記録',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(size: const Size(24, 30), painter: BookmarkPainter()),
        const SizedBox(width: 10),
        Text(
          '本ごよみ',
          style: serif(compact ? 21 : 24).copyWith(letterSpacing: 2.2),
        ),
        if (!compact) ...[
          const SizedBox(width: 8),
          const Text(
            '読書記録',
            style: TextStyle(color: C.muted, fontSize: 11, letterSpacing: 1.4),
          ),
        ],
      ],
    ),
  );
}

class BookmarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Path()
      ..moveTo(3, 1)
      ..lineTo(size.width - 3, 1)
      ..lineTo(size.width - 3, size.height - 2)
      ..lineTo(size.width / 2, size.height - 9)
      ..lineTo(3, size.height - 2)
      ..close();
    canvas.drawPath(p, Paint()..color = C.clay);
    canvas.drawLine(
      const Offset(8, 7),
      Offset(size.width - 8, 7),
      Paint()
        ..color = C.paper.withValues(alpha: .8)
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class SectionTitle extends StatelessWidget {
  const SectionTitle({
    super.key,
    required this.eyebrow,
    required this.title,
    this.trailing,
  });

  final String eyebrow;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              eyebrow,
              style: const TextStyle(
                color: C.clay,
                fontSize: 9,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.8,
              ),
            ),
            const SizedBox(height: 4),
            Text(title, style: serif(20)),
          ],
        ),
      ),
      ?trailing,
    ],
  );
}

class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final palette = HongoyomiPaperColors.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border.all(color: palette.line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: child,
    );
  }
}

class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10, bottom: 4),
    child: Container(
      width: 38,
      height: 4,
      decoration: BoxDecoration(
        color: C.line,
        borderRadius: BorderRadius.circular(2),
      ),
    ),
  );
}

class StatusDot extends StatelessWidget {
  const StatusDot({super.key, required this.color, this.size = 7});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status});
  final ReadingStatus status;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: status.color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          StatusDot(color: status.color, size: 6),
          const SizedBox(width: 5),
          Text(
            status.label,
            style: TextStyle(
              color: status.color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    ),
  );
}

class HonNoUraPill extends StatelessWidget {
  const HonNoUraPill({
    super.key,
    required this.onTap,
    this.label = '裏話あり',
  });

  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '賞と裏話の本棚で$labelを読む',
    child: Material(
      color: C.honSand,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: C.honIndigo.withValues(alpha: .32)),
        borderRadius: BorderRadius.circular(999),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.menu_book_outlined, size: 11, color: C.honIndigo),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  '$label ↗',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: C.honIndigo,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class DetailRow extends StatelessWidget {
  const DetailRow({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
  });
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 12),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: C.line)),
    ),
    child: Row(
      children: [
        Icon(icon, size: 18, color: C.muted),
        const SizedBox(width: 10),
        Text(label, style: const TextStyle(color: C.muted, fontSize: 13)),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ),
      ],
    ),
  );
}

class BookCover extends StatelessWidget {
  const BookCover({
    super.key,
    required this.book,
    required this.width,
    required this.height,
    this.miniBookmark = false,
  });

  final BookRecord book;
  final double width;
  final double height;
  final bool miniBookmark;

  @override
  Widget build(BuildContext context) {
    final imageUrl = book.coverImageUrl;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      return Container(
        width: width,
        height: height,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: C.surface,
          borderRadius: BorderRadius.circular(miniBookmark ? 2 : 4),
          border: Border.all(color: C.ink.withValues(alpha: .14)),
        ),
        child: Image.network(
          imageUrl,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, _, _) => _FallbackBookCover(
            book: book,
            width: width,
            height: height,
            miniBookmark: miniBookmark,
          ),
        ),
      );
    }
    return _FallbackBookCover(
      book: book,
      width: width,
      height: height,
      miniBookmark: miniBookmark,
    );
  }
}

class _FallbackBookCover extends StatelessWidget {
  const _FallbackBookCover({
    required this.book,
    required this.width,
    required this.height,
    this.miniBookmark = false,
  });

  final BookRecord book;
  final double width;
  final double height;
  final bool miniBookmark;

  @override
  Widget build(BuildContext context) {
    final dark =
        ThemeData.estimateBrightnessForColor(book.coverColor) ==
        Brightness.dark;
    final fg = dark ? const Color(0xFFF8F3E8) : C.ink;

    if (miniBookmark) {
      final firstChar = book.title.isEmpty ? '本' : book.title.characters.first;
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: book.coverColor,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(color: C.ink.withValues(alpha: .16), width: 0.75),
        ),
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 2.5,
              child: ColoredBox(color: Colors.black.withValues(alpha: .16)),
            ),
            Center(
              child: Padding(
                padding: const EdgeInsets.only(left: 1.5),
                child: Text(
                  firstChar,
                  style: serif(
                    math.max(9, width * .48),
                    color: fg,
                    height: 1,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final compact = height < 80 || width < 50;
    return Container(
      width: width,
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: book.coverColor,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: C.ink.withValues(alpha: .14)),
      ),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: math.max(4, width * .055),
            child: ColoredBox(color: Colors.black.withValues(alpha: .14)),
          ),
          Positioned(
            top: height * .12,
            left: width * .15,
            right: width * .12,
            child: Container(height: 1.5, color: book.coverAccent),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              width * .16,
              height * (compact ? .18 : .23),
              width * .11,
              height * .1,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  book.title,
                  maxLines: compact ? 2 : 4,
                  overflow: TextOverflow.ellipsis,
                  style: serif(
                    compact ? 7 : math.max(9, width * .12),
                    color: fg,
                    height: 1.32,
                  ),
                ),
                if (!compact) ...[
                  const Spacer(),
                  Text(
                    book.author,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fg.withValues(alpha: .78),
                      fontSize: math.max(6, width * .072),
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Positioned(
            right: width * .08,
            bottom: height * .07,
            child: Container(
              width: math.max(7, width * .1),
              height: math.max(7, width * .1),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: book.coverAccent, width: 1.25),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class MonthlyBars extends StatelessWidget {
  const MonthlyBars({super.key, required this.books});

  final List<BookRecord> books;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final targets = [
      for (var offset = 5; offset >= 0; offset--)
        DateTime(now.year, now.month - offset),
    ];
    final values = [
      for (final target in targets)
        books.fold<int>(
          0,
          (count, book) =>
              count +
              book.completedDates
                  .where(
                    (date) =>
                        date.year == target.year && date.month == target.month,
                  )
                  .length,
        ),
    ];
    final maxValue = math.max(1, values.fold<int>(0, math.max));
    return SizedBox(
      height: 138,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      '${values[i]}',
                      style: TextStyle(
                        color: i == 5 ? C.clay : C.muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Flexible(
                      child: FractionallySizedBox(
                        heightFactor: values[i] == 0
                            ? 0.04
                            : values[i] / maxValue,
                        alignment: Alignment.bottomCenter,
                        child: Container(
                          width: 24,
                          decoration: BoxDecoration(
                            color: values[i] == 0
                                ? C.line
                                : i == 5
                                ? C.clay
                                : C.forest,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(3),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      '${targets[i].month}月',
                      style: TextStyle(
                        color: i == 5 ? C.clay : C.muted,
                        fontSize: 10,
                        fontWeight: i == 5 ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class SettingsGroupItem {
  const SettingsGroupItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.badge,
    this.iconColor = C.forest,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? badge;
  final Color iconColor;
  final Widget? trailing;
  final VoidCallback? onTap;
}

class SettingsGroup extends StatelessWidget {
  const SettingsGroup({
    super.key,
    required this.title,
    required this.items,
  });

  final String title;
  final List<SettingsGroupItem> items;

  @override
  Widget build(BuildContext context) {
    final palette = HongoyomiPaperColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(
            title,
            style: const TextStyle(
              color: C.muted,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: .6,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: palette.surface,
            border: Border.all(color: palette.line),
            borderRadius: BorderRadius.circular(10),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                _SettingsRowTile(item: items[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SettingsRowTile extends StatelessWidget {
  const _SettingsRowTile({required this.item});
  final SettingsGroupItem item;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: item.onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Icon(item.icon, color: item.iconColor, size: 21),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        item.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: C.ink,
                        ),
                      ),
                    ),
                    if (item.badge != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: C.forestSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          item.badge!,
                          style: const TextStyle(
                            color: C.forest,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  item.subtitle,
                  style: const TextStyle(color: C.muted, fontSize: 11.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          item.trailing ??
              const Icon(Icons.chevron_right, color: C.muted, size: 20),
        ],
      ),
    ),
  );
}
