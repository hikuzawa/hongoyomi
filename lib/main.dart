import 'dart:async';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:share_plus/share_plus.dart';

import 'data/reading_repository.dart';
import 'models/book_record.dart';
import 'services/book_catalog.dart';
import 'services/booklog_import.dart';
import 'services/export_service.dart';
import 'services/google_drive_export_service.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final repository = await HiveReadingRepository.open();
  runApp(ReadingLogApp(repository: repository, catalog: HttpBookCatalog()));
}

class ReadingLogApp extends StatelessWidget {
  const ReadingLogApp({super.key, this.repository, this.catalog});

  final ReadingRepository? repository;
  final BookCatalog? catalog;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '本ごよみ — 読書記録',
    debugShowCheckedModeBanner: false,
    theme: hongoyomiTheme(),
    home: AppShell(repository: repository, catalog: catalog),
  );
}

extension ReadingStatusX on ReadingStatus {
  String get label => switch (this) {
    ReadingStatus.wantToRead => '読みたい',
    ReadingStatus.unread => '積読',
    ReadingStatus.reading => '読書中',
    ReadingStatus.completed => '読了',
  };
  Color get color => switch (this) {
    ReadingStatus.wantToRead => C.sky,
    ReadingStatus.unread => C.moss,
    ReadingStatus.reading => C.apricot,
    ReadingStatus.completed => C.sage,
  };

  /// 同じ色みを薄く敷いた面。文字色には使わない。
  Color get soft => switch (this) {
    ReadingStatus.wantToRead => C.skySoft,
    ReadingStatus.unread => C.mossSoft,
    ReadingStatus.reading => C.apricotSoft,
    ReadingStatus.completed => C.sageSoft,
  };
}

enum ExportDestination { googleDrive, files, chooseEveryTime }

extension ExportDestinationX on ExportDestination {
  String get label => switch (this) {
    ExportDestination.googleDrive => 'Google Drive',
    ExportDestination.files => 'ファイル',
    ExportDestination.chooseEveryTime => '毎回選ぶ',
  };
}

/// 書き出しを手で行うか、記録の更新に合わせて自動で行うか。
/// 自動はGoogle Driveへ直接保存できるときだけ選べる。
enum ExportTiming { manual, automatic }

extension ExportTimingX on ExportTiming {
  String get label => this == ExportTiming.manual ? '手動' : '自動';
}

enum WeekStart { monday, sunday }

extension WeekStartX on WeekStart {
  String get label => this == WeekStart.monday ? '月曜日' : '日曜日';
}

enum AppTimeZone { asiaTokyo, device }

extension AppTimeZoneX on AppTimeZone {
  String get label => this == AppTimeZone.asiaTokyo ? 'Asia/Tokyo' : '端末の設定';
}

List<BookRecord> demoBooks() => [
  BookRecord(
    id: '1',
    title: '夜は短し歩けよ乙女',
    author: '森見 登美彦',
    status: ReadingStatus.completed,
    coverColor: const Color(0xFF2F5245),
    coverAccent: const Color(0xFFE4C878),
    registeredAt: DateTime(2026, 5, 20),
    startedAt: DateTime(2026, 8, 3),
    completedDates: [DateTime(2026, 8, 8)],
    publisher: 'KADOKAWA',
    isbn: '9784043878024',
  ),
  BookRecord(
    id: '2',
    title: 'コンビニ人間',
    author: '村田 沙耶香',
    status: ReadingStatus.completed,
    coverColor: const Color(0xFFE9E3D3),
    coverAccent: const Color(0xFFC04D35),
    registeredAt: DateTime(2026, 4, 9),
    startedAt: DateTime(2026, 8, 9),
    completedDates: [DateTime(2025, 12, 12), DateTime(2026, 8, 14)],
    publisher: '文藝春秋',
    isbn: '9784167911300',
  ),
  BookRecord(
    id: '3',
    title: '海辺のカフカ',
    author: '村上 春樹',
    status: ReadingStatus.reading,
    coverColor: const Color(0xFF435C6D),
    coverAccent: const Color(0xFFD9C69A),
    registeredAt: DateTime(2026, 7, 2),
    startedAt: DateTime(2026, 8, 17),
    publisher: '新潮社',
    isbn: '9784101001548',
  ),
  BookRecord(
    id: '4',
    title: '暇と退屈の倫理学',
    author: '國分 功一郎',
    status: ReadingStatus.reading,
    coverColor: const Color(0xFFC65C3D),
    coverAccent: const Color(0xFFF0E5D1),
    registeredAt: DateTime(2026, 6, 14),
    startedAt: DateTime(2026, 8, 20),
    publisher: '新潮社',
    isbn: '9784101035413',
  ),
  BookRecord(
    id: '5',
    title: '百年の孤独',
    author: 'G・ガルシア＝マルケス',
    status: ReadingStatus.completed,
    coverColor: const Color(0xFF8A432F),
    coverAccent: const Color(0xFFE1B95B),
    registeredAt: DateTime(2026, 2, 11),
    startedAt: DateTime(2026, 7, 19),
    completedDates: [DateTime(2026, 8, 19)],
    publisher: '新潮社',
    isbn: '9784102052129',
  ),
  BookRecord(
    id: '6',
    title: '方舟',
    author: '夕木 春央',
    status: ReadingStatus.completed,
    coverColor: const Color(0xFF3D4148),
    coverAccent: const Color(0xFFE8E2D3),
    registeredAt: DateTime(2026, 7, 18),
    startedAt: DateTime(2026, 8, 19),
    completedDates: [DateTime(2026, 8, 21)],
    publisher: '講談社',
    isbn: '9784065292686',
  ),
  BookRecord(
    id: '7',
    title: '木曜日にはココアを',
    author: '青山 美智子',
    status: ReadingStatus.unread,
    coverColor: const Color(0xFFB9C6BC),
    coverAccent: const Color(0xFF7B4C38),
    registeredAt: DateTime(2026, 8, 1),
    publisher: '宝島社',
    isbn: '9784800297129',
  ),
  BookRecord(
    id: '8',
    title: '成瀬は天下を取りにいく',
    author: '宮島 未奈',
    status: ReadingStatus.unread,
    coverColor: const Color(0xFFE2C667),
    coverAccent: const Color(0xFF294A54),
    registeredAt: DateTime(2026, 8, 16),
    publisher: '新潮社',
    isbn: '9784103549512',
  ),
];

List<BookRecord> demoSearchCatalog() => [
  ...demoBooks(),
  BookRecord(
    id: 'catalog-1',
    title: '博士の愛した数式',
    author: '小川 洋子',
    status: ReadingStatus.unread,
    coverColor: const Color(0xFFDED8C9),
    coverAccent: const Color(0xFF85563E),
    registeredAt: DateTime.now(),
    publisher: '新潮社',
    isbn: '9784101215235',
  ),
  BookRecord(
    id: 'catalog-2',
    title: '人間失格',
    author: '太宰 治',
    status: ReadingStatus.unread,
    coverColor: const Color(0xFF52504A),
    coverAccent: const Color(0xFFD8C9A0),
    registeredAt: DateTime.now(),
    publisher: '新潮社',
    isbn: '9784101006055',
  ),
  BookRecord(
    id: 'catalog-3',
    title: '火車',
    author: '宮部 みゆき',
    status: ReadingStatus.unread,
    coverColor: const Color(0xFF7E372C),
    coverAccent: const Color(0xFFE1C46D),
    registeredAt: DateTime.now(),
    publisher: '新潮社',
    isbn: '9784101369181',
  ),
  BookRecord(
    id: 'catalog-4',
    title: 'そして、バトンは渡された',
    author: '瀬尾 まいこ',
    status: ReadingStatus.unread,
    coverColor: const Color(0xFFCAD6CB),
    coverAccent: const Color(0xFFB3593F),
    registeredAt: DateTime.now(),
    publisher: '文藝春秋',
    isbn: '9784167915544',
  ),
];

class AppShell extends StatefulWidget {
  const AppShell({super.key, this.repository, this.catalog});

  final ReadingRepository? repository;
  final BookCatalog? catalog;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  late final ReadingRepository repository;
  late final BookCatalog catalog;
  late final List<BookRecord> books;
  final exportService = const ExportService();
  final googleDriveExportService = GoogleDriveExportService();
  int selected = 0;
  late ExportDestination exportDestination;
  late ExportTiming exportTiming;
  String? googleDriveAccount;
  DateTime? lastExportedAt;
  bool exporting = false;
  bool exportDirty = false;
  late WeekStart weekStart;
  late AppTimeZone appTimeZone;
  bool fetchingCovers = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    repository = widget.repository ?? MemoryReadingRepository(demoBooks());
    catalog = widget.catalog ?? MemoryBookCatalog(demoSearchCatalog());
    books = repository.loadBooks();
    final preferences = repository.loadPreferences();
    exportDestination = ExportDestination.values.firstWhere(
      (value) => value.name == preferences['export_destination'],
      orElse: () => ExportDestination.chooseEveryTime,
    );
    exportTiming = ExportTiming.values.firstWhere(
      (value) => value.name == preferences['export_timing'],
      orElse: () => ExportTiming.manual,
    );
    if (exportDestination != ExportDestination.googleDrive) {
      exportTiming = ExportTiming.manual;
    }
    lastExportedAt = DateTime.tryParse(
      preferences['last_exported_at']?.toString() ?? '',
    );
    exportDirty = preferences['export_dirty'] == true;
    weekStart = WeekStart.values.firstWhere(
      (value) => value.name == preferences['week_start'],
      orElse: () => WeekStart.monday,
    );
    appTimeZone = AppTimeZone.values.firstWhere(
      (value) => value.name == preferences['time_zone'],
      orElse: () => AppTimeZone.asiaTokyo,
    );
    if (repository.loadPreferences()['cover_backfill_v1'] != true) {
      fetchMissingCovers(
        books,
      ).then((_) => repository.savePreference('cover_backfill_v1', true));
    }
    _restoreGoogleDriveConnection();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _runAutomaticExport();
  }

  Future<void> _restoreGoogleDriveConnection() async {
    try {
      final email = await googleDriveExportService.restoreConnection();
      if (!mounted) return;
      setState(() => googleDriveAccount = email);
      await _runAutomaticExport();
    } catch (_) {
      // Googleの設定が済んでいない端末でも、設定画面はそのまま使える。
    }
  }

  /// 記録が変わったことを覚えておき、自動書き出しの対象にする。
  void _markDataChanged() {
    exportDirty = true;
    repository.savePreference('export_dirty', true);
    _runAutomaticExport();
  }

  Future<void> _runAutomaticExport() async {
    if (exportTiming != ExportTiming.automatic ||
        exportDestination != ExportDestination.googleDrive ||
        googleDriveAccount == null ||
        exporting ||
        !exportDirty) {
      return;
    }
    await _uploadToGoogleDrive(interactive: false, showResult: false);
  }

  /// ISBNはあるが表紙がない本の書影を、1冊ずつ取りに行く。
  /// 取れたそばから画面に反映するので、冊数が多くても待たせない。
  Future<void> fetchMissingCovers(List<BookRecord> targets) async {
    if (fetchingCovers) return;
    fetchingCovers = true;
    try {
      for (final book in targets) {
        final isbn = normalizeIsbn(book.isbn);
        if (isbn == null || book.coverImageUrl?.isNotEmpty == true) continue;
        final matches = await catalog.search(isbn);
        final match = matches.cast<BookRecord?>().firstWhere(
          (item) =>
              normalizeIsbn(item?.isbn) == isbn &&
              item?.coverImageUrl?.isNotEmpty == true,
          orElse: () => null,
        );
        if (match == null) continue;
        book.coverImageUrl = match.coverImageUrl;
        await repository.saveBook(book);
        if (!mounted) return;
        setState(() {});
      }
    } finally {
      fetchingCovers = false;
    }
  }

  void openBook(BookRecord book) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 720),
    builder: (_) => BookDetailSheet(
      book: book,
      onChanged: () {
        repository.saveBook(book);
        _markDataChanged();
        setState(() {});
      },
      onDelete: () {
        repository.deleteBook(book.id);
        _markDataChanged();
        setState(() => books.removeWhere((item) => item.id == book.id));
      },
    ),
  );

  void addBook() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 720),
    builder: (_) => AddBookSheet(
      catalog: catalog,
      onAdd: (book) {
        final isbn = normalizeIsbn(book.isbn);
        final duplicate = isbn == null
            ? null
            : books.cast<BookRecord?>().firstWhere(
                (item) => normalizeIsbn(item?.isbn) == isbn,
                orElse: () => null,
              );
        if (duplicate != null) {
          if ((duplicate.coverImageUrl == null ||
                  duplicate.coverImageUrl!.isEmpty) &&
              book.coverImageUrl?.isNotEmpty == true) {
            duplicate.coverImageUrl = book.coverImageUrl;
            repository.saveBook(duplicate);
          }
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('「${duplicate.title}」はすでに本棚にあります')),
          );
          return;
        }
        repository.saveBook(book);
        _markDataChanged();
        setState(() => books.insert(0, book));
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('「${book.title}」を${book.status.label}で追加しました'),
          ),
        );
      },
    ),
  );

  Future<void> exportData() async {
    if (exportDestination == ExportDestination.googleDrive) {
      await _uploadToGoogleDrive(interactive: true, showResult: true);
      return;
    }
    try {
      final result = await exportService.share(
        context,
        books,
        destinationLabel: exportDestination.label,
      );
      if (!mounted || result.status == ShareResultStatus.dismissed) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('CSV・JSONを書き出しました')));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('書き出しに失敗しました。もう一度お試しください。')));
    }
  }

  void notify(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  /// ブクログの本棚エクスポート（CSV）を読み込んで本棚に足す。
  Future<void> importFromBooklog() async {
    final proceed = await showDialog<bool>(
      context: context,
      builder: (_) => const BooklogImportIntroDialog(),
    );
    if (proceed != true || !mounted) return;

    final PlatformFile? file;
    try {
      file = await FilePicker.pickFile(dialogTitle: 'ブクログのCSVを選ぶ');
    } catch (_) {
      notify('ファイルを開けませんでした。もう一度お試しください。');
      return;
    }
    if (file == null || !mounted) return;

    final BooklogImportPlan plan;
    try {
      const importer = BooklogImporter();
      plan = importer.plan(importer.decode(await file.readAsBytes()), books);
    } catch (_) {
      notify('CSVを読み取れませんでした。ブクログから書き出したファイルか確認してください。');
      return;
    }
    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => BooklogImportDialog(plan: plan, fileName: file!.name),
    );
    if (confirmed != true || !mounted) return;

    for (final book in plan.books) {
      await repository.saveBook(book);
    }
    if (!mounted) return;
    _markDataChanged();
    setState(() {
      books
        ..addAll(plan.books)
        ..sort((a, b) => b.registeredAt.compareTo(a.registeredAt));
    });
    notify('${plan.books.length}冊を取り込みました。表紙を順番に探しています。');
    unawaited(fetchMissingCovers(plan.books));
  }

  Future<void> _uploadToGoogleDrive({
    required bool interactive,
    required bool showResult,
  }) async {
    if (exporting) return;
    if (mounted) setState(() => exporting = true);
    try {
      final email = await googleDriveExportService.upload(
        books,
        interactive: interactive,
      );
      final exportedAt = DateTime.now();
      await repository.savePreference('export_dirty', false);
      await repository.savePreference(
        'last_exported_at',
        exportedAt.toIso8601String(),
      );
      if (!mounted) return;
      setState(() {
        googleDriveAccount = email;
        lastExportedAt = exportedAt;
        exportDirty = false;
      });
      if (showResult) notify('Google Driveの「本ごよみ」へ書き出しました');
    } on GoogleDriveNotConnectedException {
      if (showResult) notify('Google Driveに接続してください');
    } catch (_) {
      if (showResult) notify('Google Driveへの書き出しに失敗しました');
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  Future<void> connectGoogleDrive() async {
    try {
      final email = await googleDriveExportService.connect();
      if (!mounted) return;
      setState(() => googleDriveAccount = email);
      notify('$email でGoogle Driveに接続しました');
      await _runAutomaticExport();
    } catch (_) {
      notify('Google Driveと接続できませんでした');
    }
  }

  void changeExportDestination(ExportDestination value) {
    repository.savePreference('export_destination', value.name);
    setState(() {
      exportDestination = value;
      // 自動書き出しはDriveへ直接保存できるときだけ成立する。
      if (value != ExportDestination.googleDrive) {
        exportTiming = ExportTiming.manual;
        repository.savePreference('export_timing', ExportTiming.manual.name);
      }
    });
  }

  void changeExportTiming(ExportTiming value) {
    if (value == ExportTiming.automatic &&
        exportDestination != ExportDestination.googleDrive) {
      notify('自動書き出しはGoogle Driveを選んだときに使えます');
      return;
    }
    repository.savePreference('export_timing', value.name);
    setState(() {
      exportTiming = value;
      if (value == ExportTiming.automatic) exportDirty = true;
    });
    if (value == ExportTiming.automatic) {
      repository.savePreference('export_dirty', true);
      _runAutomaticExport();
    }
  }

  void changeWeekStart(WeekStart value) {
    repository.savePreference('week_start', value.name);
    setState(() => weekStart = value);
  }

  void changeTimeZone(AppTimeZone value) {
    repository.savePreference('time_zone', value.name);
    setState(() => appTimeZone = value);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, size) {
      final desktop = size.maxWidth >= 900;
      final pages = [
        DashboardScreen(
          books: books,
          onBookTap: openBook,
          onSearch: () => setState(() => selected = 1),
        ),
        BookshelfScreen(books: books, onBookTap: openBook),
        CalendarScreen(books: books, onBookTap: openBook, weekStart: weekStart),
        SettingsScreen(
          books: books,
          onExport: exportData,
          onImport: importFromBooklog,
          exportDestination: exportDestination,
          onExportDestinationChanged: changeExportDestination,
          exportTiming: exportTiming,
          onExportTimingChanged: changeExportTiming,
          googleDriveAccount: googleDriveAccount,
          onConnectGoogleDrive: connectGoogleDrive,
          lastExportedAt: lastExportedAt,
          exporting: exporting,
          weekStart: weekStart,
          onWeekStartChanged: changeWeekStart,
          appTimeZone: appTimeZone,
          onTimeZoneChanged: changeTimeZone,
        ),
      ];
      if (desktop) {
        return Scaffold(
          body: Row(
            children: [
              DesktopNav(
                selected: selected,
                onSelected: (v) => setState(() => selected = v),
                onAdd: addBook,
              ),
              const VerticalDivider(width: 1),
              Expanded(child: pages[selected]),
            ],
          ),
        );
      }
      return Scaffold(
        body: pages[selected],
        floatingActionButton: selected == 3
            ? null
            : DecoratedBox(
                // 影は板の縁ではなく、下にふわりと落とす。
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: softShadow(blur: 22, y: 10, opacity: .22),
                ),
                child: FloatingActionButton(
                  onPressed: addBook,
                  tooltip: '本を追加',
                  elevation: 0,
                  focusElevation: 0,
                  hoverElevation: 0,
                  highlightElevation: 0,
                  backgroundColor: C.sage,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Icon(Icons.add, size: 27),
                ),
              ),
        bottomNavigationBar: NavigationBar(
          height: 78,
          selectedIndex: selected,
          onDestinationSelected: (v) => setState(() => selected = v),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.space_dashboard_outlined),
              selectedIcon: Icon(Icons.space_dashboard),
              label: 'ホーム',
            ),
            NavigationDestination(
              icon: Icon(Icons.auto_stories_outlined),
              selectedIcon: Icon(Icons.auto_stories),
              label: '本棚',
            ),
            NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined),
              selectedIcon: Icon(Icons.calendar_month),
              label: '暦',
            ),
            NavigationDestination(
              icon: Icon(Icons.tune_outlined),
              selectedIcon: Icon(Icons.tune),
              label: '設定',
            ),
          ],
        ),
      );
    },
  );
}

class DesktopNav extends StatelessWidget {
  const DesktopNav({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.onAdd,
  });
  final int selected;
  final ValueChanged<int> onSelected;
  final VoidCallback onAdd;
  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.space_dashboard_outlined, 'ホーム'),
      (Icons.auto_stories_outlined, '本棚'),
      (Icons.calendar_month_outlined, '読書カレンダー'),
      (Icons.tune_outlined, '設定'),
    ];
    return SafeArea(
      child: SizedBox(
        width: 244,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Brand(compact: false),
              const SizedBox(height: 40),
              for (var index = 0; index < items.length; index++)
                _NavItem(
                  icon: items[index].$1,
                  label: items[index].$2,
                  active: selected == index,
                  onTap: () => onSelected(index),
                ),
              const SizedBox(height: 28),
              FilledButton.icon(
                onPressed: onAdd,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                ),
                icon: const Icon(Icons.add, size: 20),
                label: const Text('本を追加'),
              ),
              const Spacer(),
              const Row(
                children: [
                  Icon(Icons.cloud_done_outlined, size: 17, color: C.moss),
                  SizedBox(width: 8),
                  Text(
                    '端末に保存済み',
                    style: TextStyle(color: C.muted, fontSize: 11),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Material(
      color: active ? C.sageSoft : Colors.transparent,
      shape: const StadiumBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          child: Row(
            children: [
              Icon(icon, size: 21, color: active ? C.sage : C.muted),
              const SizedBox(width: 13),
              Text(
                label,
                style: TextStyle(
                  color: active ? C.sage : C.ink,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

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
          style: serif(compact ? 21 : 24).copyWith(letterSpacing: 1.2),
        ),
        if (!compact) ...[
          const SizedBox(width: 8),
          const Text(
            '読書記録',
            style: TextStyle(color: C.muted, fontSize: 11, letterSpacing: .6),
          ),
        ],
      ],
    ),
  );
}

class BookmarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // 角を落とし、裾の切り込みもゆるい曲線にした栞。
    final left = 3.0;
    final right = size.width - 3;
    final bottom = size.height - 2;
    final path = Path()
      ..moveTo(left, 8)
      ..quadraticBezierTo(left, 1, left + 7, 1)
      ..lineTo(right - 7, 1)
      ..quadraticBezierTo(right, 1, right, 8)
      ..lineTo(right, bottom - 2)
      ..quadraticBezierTo(right, bottom + 1, right - 3, bottom - 1)
      ..quadraticBezierTo(size.width / 2, bottom - 10, left + 3, bottom - 1)
      ..quadraticBezierTo(left, bottom + 1, left, bottom - 2)
      ..close();
    canvas.drawPath(path, Paint()..color = C.apricot);
    canvas.drawLine(
      Offset(left + 6, 9),
      Offset(right - 6, 9),
      Paint()
        ..color = C.paper.withValues(alpha: .75)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.books,
    required this.onBookTap,
    required this.onSearch,
  });
  final List<BookRecord> books;
  final ValueChanged<BookRecord> onBookTap;
  final VoidCallback onSearch;
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final unread = books.where((b) => b.status == ReadingStatus.unread).length;
    final wantToRead = books
        .where((b) => b.status == ReadingStatus.wantToRead)
        .length;
    final reading = books
        .where((b) => b.status == ReadingStatus.reading)
        .length;
    final completed = books.where((b) => b.completedDates.isNotEmpty).length;
    final readCount = books.fold(0, (n, b) => n + b.readCount);
    final current = books
        .where((b) => b.status == ReadingStatus.reading)
        .toList();
    final thisMonthReads = <(BookRecord, DateTime)>[
      for (final book in books)
        for (final date in book.completedDates)
          if (date.year == now.year && date.month == now.month) (book, date),
    ];
    final thisMonthBooks =
        thisMonthReads.map((read) => read.$1).toSet().toList()
          ..sort((a, b) => b.latestCompletion!.compareTo(a.latestCompletion!));
    final previousMonth = DateTime(now.year, now.month - 1);
    final previousMonthCount = books.fold<int>(
      0,
      (count, book) =>
          count +
          book.completedDates
              .where(
                (date) =>
                    date.year == previousMonth.year &&
                    date.month == previousMonth.month,
              )
              .length,
    );
    final difference = thisMonthReads.length - previousMonthCount;
    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: PageHeader(onSearch: onSearch)),
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                  child: LayoutBuilder(
                    builder: (_, size) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${now.year}年${now.month}月',
                            style: const TextStyle(
                              color: C.muted,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              letterSpacing: .6,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '今月は',
                                      style: serif(28, weight: FontWeight.w500),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: C.apricotSoft,
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        '${thisMonthReads.length}',
                                        style: serif(
                                          44,
                                          color: C.apricot,
                                          height: 1.2,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 2),
                                      child: Text(
                                        '回',
                                        style: serif(
                                          28,
                                          weight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '本を読み終えました。',
                                style: serif(28, weight: FontWeight.w500),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            difference == 0
                                ? '先月と同じペースです。'
                                : difference > 0
                                ? '先月より$difference回多いペースです。'
                                : '先月より${difference.abs()}回少ないペースです。',
                            style: const TextStyle(
                              color: C.muted,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 28),
                          ReadingLedger(
                            values: [
                              ('本棚', '${books.length}', '', C.paperDeep),
                              (
                                '読みたい',
                                '$wantToRead',
                                '',
                                ReadingStatus.wantToRead.soft,
                              ),
                              ('積読', '$unread', '', ReadingStatus.unread.soft),
                              (
                                '読書中',
                                '$reading',
                                '',
                                ReadingStatus.reading.soft,
                              ),
                              (
                                '読了した本',
                                '$completed',
                                '全$readCount回',
                                ReadingStatus.completed.soft,
                              ),
                            ],
                          ),
                          const SizedBox(height: 44),
                          MonthlyPanel(
                            books: thisMonthBooks,
                            allBooks: books,
                            onBookTap: onBookTap,
                          ),
                          const SizedBox(height: 44),
                          const SectionTitle(
                            title: 'いま読んでいる本',
                            note: '栞をはさんだままの本',
                          ),
                          const SizedBox(height: 18),
                          LayoutBuilder(
                            builder: (_, box) {
                              final two = box.maxWidth >= 700;
                              return Wrap(
                                spacing: 16,
                                runSpacing: 14,
                                children: current
                                    .map(
                                      (b) => SizedBox(
                                        width: two
                                            ? (box.maxWidth - 16) / 2
                                            : box.maxWidth,
                                        child: CurrentBookTile(
                                          book: b,
                                          onTap: () => onBookTap(b),
                                        ),
                                      ),
                                    )
                                    .toList(),
                              );
                            },
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ScreenTitle extends StatelessWidget {
  const ScreenTitle({
    super.key,
    required this.title,
    required this.note,
    this.compact = false,
  });
  final String title;
  final String note;

  /// 横に並ぶ要素があって幅が足りないとき、見出しを1行に収める。
  final bool compact;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: serif(compact ? 24 : 30),
      ),
      const SizedBox(height: 3),
      Text(
        note,
        maxLines: compact ? 1 : 2,
        overflow: TextOverflow.ellipsis,
        style: noteStyle,
      ),
    ],
  );
}

class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.onSearch});

  final VoidCallback onSearch;
  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1180),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 19, 20, 20),
        child: Row(
          children: [
            const Brand(compact: true),
            const Spacer(),
            IconButton(
              onPressed: onSearch,
              tooltip: '検索',
              icon: const Icon(Icons.search, size: 22),
            ),
          ],
        ),
      ),
    ),
  );
}

class ReadingLedger extends StatelessWidget {
  const ReadingLedger({super.key, required this.values});

  /// 数値・ラベル・添え書き・地色の組。
  final List<(String, String, String, Color)> values;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 0; i < values.length; i++) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 6),
            decoration: BoxDecoration(
              color: values[i].$4,
              borderRadius: BorderRadius.circular(R.card),
            ),
            child: Column(
              children: [
                Text(values[i].$2, style: serif(26, height: 1)),
                const SizedBox(height: 8),
                FittedBox(
                  child: Text(
                    values[i].$1,
                    style: const TextStyle(
                      color: C.muted,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (values[i].$3.isNotEmpty)
                  FittedBox(
                    child: Text(
                      values[i].$3,
                      style: const TextStyle(color: C.muted, fontSize: 9),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    ],
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle({super.key, required this.title, this.note});
  final String title;
  final String? note;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: serif(20)),
      if (note case final note?) ...[
        const SizedBox(height: 2),
        Text(note, style: noteStyle),
      ],
    ],
  );
}

class MonthlyPanel extends StatelessWidget {
  const MonthlyPanel({
    super.key,
    required this.books,
    required this.allBooks,
    required this.onBookTap,
  });
  final List<BookRecord> books;
  final List<BookRecord> allBooks;
  final ValueChanged<BookRecord> onBookTap;
  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle(title: '月ごとの読了', note: '直近6か月の読み終えた回数'),
        const SizedBox(height: 24),
        MonthlyBars(books: allBooks),
        const SizedBox(height: 24),
        const Divider(),
        const SizedBox(height: 17),
        const Text(
          '今月読み終えた本',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 134,
          child: books.isEmpty
              ? const Align(
                  alignment: Alignment.topLeft,
                  child: Text(
                    '今月の読了記録はまだありません。',
                    style: TextStyle(color: C.muted, fontSize: 12),
                  ),
                )
              : ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: math.min(books.length, 4),
                  separatorBuilder: (_, _) => const SizedBox(width: 14),
                  itemBuilder: (_, i) => GestureDetector(
                    onTap: () => onBookTap(books[i]),
                    child: BookCover(book: books[i], width: 82, height: 124),
                  ),
                ),
        ),
      ],
    ),
  );
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = 24});
  final Widget child;
  final double padding;
  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(padding),
    decoration: BoxDecoration(
      color: C.surface,
      borderRadius: R.panelRadius,
      boxShadow: softShadow(),
    ),
    child: child,
  );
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
      height: 148,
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
                        color: i == 5 ? C.apricot : C.muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    // うすい下地を敷いた上に、丸い棒を重ねる。
                    Expanded(
                      child: Container(
                        width: 26,
                        decoration: BoxDecoration(
                          color: C.paper,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: FractionallySizedBox(
                          heightFactor: values[i] / maxValue,
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            decoration: BoxDecoration(
                              color: i == 5
                                  ? C.apricot
                                  : C.sage.withValues(alpha: .7),
                              borderRadius: BorderRadius.circular(13),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 9),
                    Text(
                      '${targets[i].month}月',
                      style: const TextStyle(color: C.muted, fontSize: 10),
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

class ReadingCalendar extends StatelessWidget {
  const ReadingCalendar({
    super.key,
    required this.month,
    required this.reads,
    required this.weekStart,
  });

  final DateTime month;
  final List<(BookRecord, DateTime)> reads;
  final WeekStart weekStart;

  @override
  Widget build(BuildContext context) {
    final readCounts = <int, int>{};
    for (final read in reads) {
      readCounts.update(read.$2.day, (count) => count + 1, ifAbsent: () => 1);
    }
    final firstWeekday = DateTime(month.year, month.month, 1).weekday;
    final firstWeekdayOffset = weekStart == WeekStart.monday
        ? firstWeekday - 1
        : firstWeekday % 7;
    final weekdayLabels = weekStart == WeekStart.monday
        ? const ['月', '火', '水', '木', '金', '土', '日']
        : const ['日', '月', '火', '水', '木', '金', '土'];
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final today = DateTime.now();
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: SectionTitle(title: '読了カレンダー', note: '読み終えた日に印がつきます'),
              ),
              Text(
                '${month.year}.${month.month.toString().padLeft(2, '0')}',
                style: const TextStyle(
                  color: C.muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: .4,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              for (final d in weekdayLabels)
                Expanded(
                  child: Center(
                    child: Text(
                      d,
                      style: const TextStyle(
                        color: C.muted,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
            ),
            itemCount: 42,
            itemBuilder: (_, i) {
              final day = i - firstWeekdayOffset + 1;
              if (day < 1 || day > daysInMonth) return const SizedBox();
              final count = readCounts[day] ?? 0;
              final read = count > 0;
              final isToday =
                  today.year == month.year &&
                  today.month == month.month &&
                  today.day == day;
              return Center(
                child: Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: read
                        ? (isToday ? C.apricotSoft : C.sageSoft)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: isToday && !read
                        ? Border.all(color: C.apricotSoft, width: 2)
                        : null,
                  ),
                  child: Text(
                    '$day',
                    style: TextStyle(
                      color: read
                          ? (isToday ? C.apricot : C.sage)
                          : C.ink.withValues(alpha: .75),
                      fontSize: 12,
                      fontWeight: read || isToday
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: C.paperDeep,
              borderRadius: BorderRadius.circular(R.small),
            ),
            child: Row(
              children: [
                Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: C.sageSoft,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: C.sage.withValues(alpha: .35),
                      width: 1.4,
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    reads.isEmpty
                        ? 'この月の読了記録はありません'
                        : '${reads.length}回の読了記録があります',
                    style: const TextStyle(color: C.muted, fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({
    super.key,
    required this.books,
    required this.onBookTap,
    required this.weekStart,
  });

  final List<BookRecord> books;
  final ValueChanged<BookRecord> onBookTap;
  final WeekStart weekStart;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime selectedMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    selectedMonth = DateTime(now.year, now.month);
  }

  void changeMonth(int offset) {
    setState(() {
      selectedMonth = DateTime(
        selectedMonth.year,
        selectedMonth.month + offset,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final reads = <(BookRecord, DateTime)>[
      for (final book in widget.books)
        for (final date in book.completedDates)
          if (date.year == selectedMonth.year &&
              date.month == selectedMonth.month)
            (book, date),
    ]..sort((a, b) => b.$2.compareTo(a.$2));

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                  child: LayoutBuilder(
                    builder: (_, size) {
                      // iPhoneの幅では見出しと月送りが並びきらないので詰める。
                      final compact = size.maxWidth < 520;
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: ScreenTitle(
                              title: '読書カレンダー',
                              note: '読み終えた日を、月ごとに。',
                              compact: compact,
                            ),
                          ),
                          IconButton(
                            onPressed: () => changeMonth(-1),
                            tooltip: '前の月',
                            padding: EdgeInsets.zero,
                            constraints: BoxConstraints.tightFor(
                              width: compact ? 32 : 44,
                              height: 40,
                            ),
                            icon: const Icon(Icons.chevron_left),
                          ),
                          Text(
                            '${selectedMonth.year}年${selectedMonth.month}月',
                            maxLines: 1,
                            style: serif(
                              compact ? 14 : 16,
                              weight: FontWeight.w600,
                              height: 1,
                            ),
                          ),
                          IconButton(
                            onPressed: () => changeMonth(1),
                            tooltip: '次の月',
                            padding: EdgeInsets.zero,
                            constraints: BoxConstraints.tightFor(
                              width: compact ? 32 : 44,
                              height: 40,
                            ),
                            icon: const Icon(Icons.chevron_right),
                          ),
                        ],
                      );
                    },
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
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 110),
                  child: LayoutBuilder(
                    builder: (_, size) {
                      final wide = size.maxWidth >= 760;
                      final history = CalendarReadList(
                        reads: reads,
                        month: selectedMonth,
                        onBookTap: widget.onBookTap,
                      );
                      if (wide) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 6,
                              child: ReadingCalendar(
                                month: selectedMonth,
                                reads: reads,
                                weekStart: widget.weekStart,
                              ),
                            ),
                            const SizedBox(width: 28),
                            Expanded(flex: 5, child: history),
                          ],
                        );
                      }
                      return Column(
                        children: [
                          ReadingCalendar(
                            month: selectedMonth,
                            reads: reads,
                            weekStart: widget.weekStart,
                          ),
                          const SizedBox(height: 24),
                          history,
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CalendarReadList extends StatelessWidget {
  const CalendarReadList({
    super.key,
    required this.reads,
    required this.month,
    required this.onBookTap,
  });

  final List<(BookRecord, DateTime)> reads;
  final DateTime month;
  final ValueChanged<BookRecord> onBookTap;

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(
          title: '${month.month}月に読んだ本',
          note: '${reads.length}回の読了記録',
        ),
        const SizedBox(height: 14),
        for (var index = 0; index < reads.length; index++) ...[
          InkWell(
            onTap: () => onBookTap(reads[index].$1),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  BookCover(book: reads[index].$1, width: 44, height: 66),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          reads[index].$1.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          reads[index].$1.author,
                          style: const TextStyle(color: C.muted, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${reads[index].$2.day}日',
                    style: const TextStyle(
                      color: C.sage,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (index != reads.length - 1) const Divider(),
        ],
      ],
    ),
  );
}

class CurrentBookTile extends StatelessWidget {
  const CurrentBookTile({super.key, required this.book, required this.onTap});
  final BookRecord book;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: R.cardRadius,
      boxShadow: softShadow(blur: 20, y: 8),
    ),
    child: Material(
      color: C.surface,
      shape: RoundedRectangleBorder(borderRadius: R.cardRadius),
      child: InkWell(
        onTap: onTap,
        borderRadius: R.cardRadius,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              BookCover(book: book, width: 58, height: 86),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      book.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      book.author,
                      style: const TextStyle(color: C.muted, fontSize: 12),
                    ),
                    const SizedBox(height: 13),
                    if (book.startedAt case final started?)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: C.apricotSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${started.month}月${started.day}日から読書中',
                          style: const TextStyle(
                            color: C.apricot,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: C.muted),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 本棚の並べ方。著者別・出版社別では、まとまりごとに一覧で見せる。
enum ShelfGrouping { books, author, publisher }

extension ShelfGroupingX on ShelfGrouping {
  String get label => switch (this) {
    ShelfGrouping.books => '本',
    ShelfGrouping.author => '著者',
    ShelfGrouping.publisher => '出版社',
  };
}

class BookshelfScreen extends StatefulWidget {
  const BookshelfScreen({
    super.key,
    required this.books,
    required this.onBookTap,
  });
  final List<BookRecord> books;
  final ValueChanged<BookRecord> onBookTap;
  @override
  State<BookshelfScreen> createState() => _BookshelfScreenState();
}

class _BookshelfScreenState extends State<BookshelfScreen> {
  ReadingStatus? filter;
  ShelfGrouping grouping = ShelfGrouping.books;
  String query = '';
  @override
  Widget build(BuildContext context) {
    final shown = widget.books
        .where(
          (b) =>
              (filter == null || b.status == filter) &&
              (query.isEmpty ||
                  b.title.toLowerCase().contains(query.toLowerCase()) ||
                  b.author.toLowerCase().contains(query.toLowerCase()) ||
                  (b.isbn?.contains(query) ?? false)),
        )
        .toList();
    final grouped = <String, List<BookRecord>>{};
    if (grouping != ShelfGrouping.books) {
      for (final book in shown) {
        final raw = grouping == ShelfGrouping.author
            ? book.author
            : (book.publisher ?? '');
        final key = raw.trim().isEmpty
            ? (grouping == ShelfGrouping.author ? '著者不明' : '出版社不明')
            : raw.trim();
        grouped.putIfAbsent(key, () => []).add(book);
      }
    }
    final groupEntries = grouped.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 18),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: ScreenTitle(
                          title: '本棚',
                          note: '読んだ本も、これから読む本も。',
                        ),
                      ),
                      Text(
                        '${shown.length}冊',
                        style: const TextStyle(color: C.muted),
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
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: FilterButton(
                              label: 'すべて',
                              count: widget.books.length,
                              active: filter == null,
                              onTap: () => setState(() => filter = null),
                            ),
                          ),
                          for (final s in ReadingStatus.values)
                            Expanded(
                              child: FilterButton(
                                label: s.label,
                                count: widget.books
                                    .where((b) => b.status == s)
                                    .length,
                                active: filter == s,
                                accent: s.color,
                                accentSoft: s.soft,
                                onTap: () => setState(() => filter = s),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ShelfGroupingBar(
                        value: grouping,
                        onChanged: (value) => setState(() => grouping = value),
                      ),
                      const SizedBox(height: 22),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 110),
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
                if (grouping != ShelfGrouping.books) {
                  return SliverList.separated(
                    itemCount: groupEntries.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 16),
                    itemBuilder: (_, index) => BookshelfGroup(
                      title: groupEntries[index].key,
                      books: groupEntries[index].value,
                      onBookTap: widget.onBookTap,
                    ),
                  );
                }
                return SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    mainAxisSpacing: 26,
                    crossAxisSpacing: 16,
                    childAspectRatio: .52,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (_, i) => ShelfBook(
                      book: shown[i],
                      onTap: () => widget.onBookTap(shown[i]),
                    ),
                    childCount: shown.length,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class FilterButton extends StatelessWidget {
  const FilterButton({
    super.key,
    required this.label,
    required this.count,
    required this.active,
    required this.onTap,
    this.accent = C.sage,
    this.accentSoft = C.sageSoft,
  });
  final String label;
  final int count;
  final bool active;
  final VoidCallback onTap;
  final Color accent;
  final Color accentSoft;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 3),
    child: Material(
      color: active ? accentSoft : C.paperDeep,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
          child: Column(
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: active ? accent : C.muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '$count',
                style: TextStyle(
                  color: active ? accent : C.muted,
                  fontSize: 15,
                  height: 1,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 本／著者別／出版社別の切り替え。やわらかい面のまま3つを等分に並べる。
class ShelfGroupingBar extends StatelessWidget {
  const ShelfGroupingBar({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final ShelfGrouping value;
  final ValueChanged<ShelfGrouping> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: C.paperDeep,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      children: [
        for (final item in ShelfGrouping.values)
          Expanded(
            child: Semantics(
              button: true,
              selected: value == item,
              child: Material(
                color: value == item ? C.surface : Colors.transparent,
                shape: const StadiumBorder(),
                child: InkWell(
                  onTap: () => onChanged(item),
                  customBorder: const StadiumBorder(),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      '${item.label}別',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: value == item ? C.sage : C.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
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

/// 著者別・出版社別に並べたときの、ひとまとまり分の一覧。
class BookshelfGroup extends StatelessWidget {
  const BookshelfGroup({
    super.key,
    required this.title,
    required this.books,
    required this.onBookTap,
  });

  final String title;
  final List<BookRecord> books;
  final ValueChanged<BookRecord> onBookTap;

  @override
  Widget build(BuildContext context) => Panel(
    padding: 20,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(title, style: serif(18))),
            Text(
              '${books.length}冊',
              style: const TextStyle(color: C.muted, fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final book in books)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Material(
              color: C.paperDeep,
              borderRadius: BorderRadius.circular(R.small),
              child: InkWell(
                onTap: () => onBookTap(book),
                borderRadius: BorderRadius.circular(R.small),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      BookCover(book: book, width: 40, height: 60),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              book.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              detailOf(book),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: C.muted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusBadge(status: book.status),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  /// まとまりの見出しに出ている名前は繰り返さない。
  /// 著者別なら出版社だけ、出版社別なら著者だけが残る。
  String detailOf(BookRecord book) => [book.author, book.publisher]
      .whereType<String>()
      .map((value) => value.trim())
      .where((value) => value.isNotEmpty && value != title)
      .toSet()
      .join(' / ');
}

class ShelfBook extends StatelessWidget {
  const ShelfBook({super.key, required this.book, required this.onTap});
  final BookRecord book;
  final VoidCallback onTap;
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
              builder: (_, box) => BookCover(
                book: book,
                width: box.maxWidth,
                height: box.maxHeight,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            book.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              height: 1.35,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            book.author,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: C.muted, fontSize: 11),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: book.status.color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                book.status.label,
                style: TextStyle(
                  color: book.status.color,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (book.readCount > 1) ...[
                const Spacer(),
                Text(
                  '${book.readCount}回読了',
                  style: const TextStyle(color: C.muted, fontSize: 9),
                ),
              ],
            ],
          ),
        ],
      ),
    ),
  );
}

class BookCover extends StatelessWidget {
  const BookCover({
    super.key,
    required this.book,
    required this.width,
    required this.height,
  });
  final BookRecord book;
  final double width;
  final double height;
  @override
  Widget build(BuildContext context) {
    final imageUrl = book.coverImageUrl;
    final radius = BorderRadius.circular(
      math.min(R.cover, math.max(6, width * .11)),
    );
    if (imageUrl != null && imageUrl.isNotEmpty) {
      return Container(
        width: width,
        height: height,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: C.paperDeep,
          borderRadius: radius,
          boxShadow: softShadow(blur: 18, y: 7, opacity: .13),
        ),
        child: Image.network(
          imageUrl,
          // 表紙は縦横比がまちまちなので、切り取らずに収める。
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, _, _) =>
              _FallbackBookCover(book: book, width: width, height: height),
        ),
      );
    }
    return _FallbackBookCover(book: book, width: width, height: height);
  }
}

class _FallbackBookCover extends StatelessWidget {
  const _FallbackBookCover({
    required this.book,
    required this.width,
    required this.height,
  });

  final BookRecord book;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final dark =
        ThemeData.estimateBrightnessForColor(book.coverColor) ==
        Brightness.dark;
    final fg = dark ? const Color(0xFFF8F3E8) : C.ink;
    final compact = height < 80 || width < 50;
    return Container(
      width: width,
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        // 一色べたではなく、上から下へごくわずかに明度を落とす。
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(book.coverColor, Colors.white, .1)!,
            book.coverColor,
          ],
        ),
        borderRadius: BorderRadius.circular(
          math.min(R.cover, math.max(6, width * .11)),
        ),
        boxShadow: softShadow(blur: 18, y: 7, opacity: .13),
      ),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: math.max(4, width * .05),
            child: ColoredBox(color: Colors.black.withValues(alpha: .09)),
          ),
          Positioned(
            top: height * .12,
            left: width * .15,
            right: width * .12,
            child: Container(height: 2, color: book.coverAccent),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              width * .16,
              height * (compact ? .18 : .24),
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
                    height: 1.35,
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
                      fontSize: math.max(6, width * .07),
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
              width: math.max(8, width * .11),
              height: math.max(8, width * .11),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: book.coverAccent, width: 1.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class BookDetailSheet extends StatefulWidget {
  const BookDetailSheet({
    super.key,
    required this.book,
    required this.onChanged,
    required this.onDelete,
  });
  final BookRecord book;
  final VoidCallback onChanged;
  final VoidCallback onDelete;
  @override
  State<BookDetailSheet> createState() => _BookDetailSheetState();
}

class _BookDetailSheetState extends State<BookDetailSheet> {
  Future<void> chooseStatus() async {
    final selected = await showDialog<ReadingStatus>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text('ステータスを変更', style: serif(21)),
        children: [
          RadioGroup<ReadingStatus>(
            groupValue: widget.book.status,
            onChanged: (value) => Navigator.pop(dialogContext, value),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final status in ReadingStatus.values)
                  RadioListTile<ReadingStatus>(
                    value: status,
                    title: Text(status.label),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (selected == null || selected == widget.book.status || !mounted) return;
    setState(() => widget.book.changeStatus(selected, DateTime.now()));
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
        title: const Text('本棚から削除しますか？'),
        content: Text('「${widget.book.title}」の読書履歴もこの端末から削除されます。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('キャンセル'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: C.apricot),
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
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: .9,
      minChildSize: .6,
      maxChildSize: .96,
      builder: (_, controller) => Column(
        children: [
          const SheetHandle(),
          Expanded(
            child: ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 36),
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BookCover(book: b, width: 112, height: 168),
                    const SizedBox(width: 22),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          StatusBadge(status: b.status),
                          const SizedBox(height: 12),
                          Text(b.title, style: serif(25)),
                          const SizedBox(height: 6),
                          Text(
                            b.author,
                            style: const TextStyle(color: C.muted),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            b.readCount == 0
                                ? 'まだ読了記録はありません'
                                : '${b.readCount}回読み終えました',
                            style: const TextStyle(
                              color: C.sage,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                Material(
                  color: b.status.soft,
                  shape: RoundedRectangleBorder(borderRadius: R.cardRadius),
                  child: ListTile(
                    onTap: chooseStatus,
                    shape: RoundedRectangleBorder(borderRadius: R.cardRadius),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 6,
                    ),
                    leading: Icon(Icons.swap_horiz, color: b.status.color),
                    title: const Text(
                      'ステータスを変更',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text('現在：${b.status.label}'),
                    trailing: const Icon(Icons.chevron_right),
                  ),
                ),
                const SizedBox(height: 30),
                Text('記録', style: serif(18)),
                DetailRow(
                  label: '本棚に登録',
                  value: fullDate(b.registeredAt),
                  icon: Icons.bookmark_added_outlined,
                ),
                if (b.status == ReadingStatus.reading &&
                    b.currentStartedAt != null)
                  DetailRow(
                    label: b.readCount > 0 ? '今回の開始日' : '開始日',
                    value: fullDate(b.currentStartedAt!),
                    icon: Icons.play_circle_outline,
                  ),
                for (final session in b.sessions.reversed) ...[
                  if (session.startedAt != null)
                    DetailRow(
                      label: '${session.sequenceNumber}回目の開始',
                      value: fullDate(session.startedAt!),
                      icon: Icons.play_circle_outline,
                    ),
                  if (session.finishedAt != null)
                    DetailRow(
                      label: '${session.sequenceNumber}回目の読了',
                      value: fullDate(session.finishedAt!),
                      icon: Icons.check_circle_outline,
                    ),
                ],
                const SizedBox(height: 26),
                Text('書誌情報', style: serif(18)),
                if (b.publisher != null)
                  DetailRow(
                    label: '出版社',
                    value: b.publisher!,
                    icon: Icons.apartment_outlined,
                  ),
                if (b.isbn != null)
                  DetailRow(label: 'ISBN', value: b.isbn!, icon: Icons.numbers),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: edit,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  icon: const Icon(Icons.edit_outlined, size: 19),
                  label: const Text('本の情報と日付を編集'),
                ),
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: deleteBook,
                  style: TextButton.styleFrom(
                    foregroundColor: C.apricot,
                    minimumSize: const Size.fromHeight(50),
                  ),
                  icon: const Icon(Icons.delete_outline, size: 19),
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
    title: Text('本の情報と日付を編集', style: serif(21)),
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
                  color: C.sage,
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

class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status});
  final ReadingStatus status;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: status.soft,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
      child: Text(
        status.label,
        style: TextStyle(
          color: status.color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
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
    margin: const EdgeInsets.only(top: 8),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
    decoration: BoxDecoration(
      color: C.paperDeep,
      borderRadius: BorderRadius.circular(R.small),
    ),
    child: Row(
      children: [
        Icon(icon, size: 19, color: C.muted),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: C.muted, fontSize: 13),
          ),
        ),
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
      ],
    ),
  );
}

class AddBookSheet extends StatefulWidget {
  const AddBookSheet({super.key, required this.onAdd, required this.catalog});
  final ValueChanged<BookRecord> onAdd;
  final BookCatalog catalog;
  @override
  State<AddBookSheet> createState() => _AddBookSheetState();
}

class _AddBookSheetState extends State<AddBookSheet> {
  final searchController = TextEditingController();
  List<BookRecord> searchResults = [];
  bool searched = false;
  bool searching = false;
  String? searchError;

  Future<void> search() async {
    final query = searchController.text.trim();
    if (query.isEmpty) return;
    setState(() {
      searching = true;
      searchError = null;
    });
    try {
      final results = await widget.catalog.search(query);
      if (!mounted) return;
      setState(() {
        searched = true;
        searchResults = results;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        searched = true;
        searchResults = [];
        searchError = '検索に失敗しました。通信環境を確認してもう一度お試しください。';
      });
    } finally {
      if (mounted) setState(() => searching = false);
    }
  }

  Future<void> addManually() async {
    final book = await showDialog<BookRecord>(
      context: context,
      builder: (_) => const ManualBookDialog(),
    );
    if (book != null && mounted) await confirmAdd(book);
  }

  Future<void> confirmAdd(BookRecord book) async {
    final status = await showDialog<ReadingStatus>(
      context: context,
      builder: (_) => AddBookConfirmationDialog(book: book),
    );
    if (status == null || !mounted) return;
    widget.onAdd(book.asShelfCopy(status: status));
  }

  Future<void> scanIsbn() async {
    final isbn = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const IsbnScannerPage()),
    );
    if (isbn == null || !mounted) return;
    searchController.text = isbn;
    await search();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: .84,
    minChildSize: .5,
    maxChildSize: .96,
    builder: (_, controller) => Column(
      children: [
        const SheetHandle(),
        Expanded(
          child: ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(24, 6, 24, 36),
            children: [
              Text('本を追加', style: serif(28)),
              const SizedBox(height: 5),
              const Text(
                'バーコードかキーワードから探せます。',
                style: TextStyle(color: C.muted),
              ),
              const SizedBox(height: 24),
              Material(
                color: C.sage,
                borderRadius: R.cardRadius,
                child: InkWell(
                  onTap: scanIsbn,
                  borderRadius: R.cardRadius,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                    child: Row(
                      children: [
                        Icon(
                          Icons.document_scanner_outlined,
                          color: Colors.white,
                        ),
                        SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'ISBNバーコードを読み取る',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                '本の裏表紙をカメラに映します',
                                style: TextStyle(
                                  color: Color(0xFFDDE7E2),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.arrow_forward,
                          color: Colors.white,
                          size: 19,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              const Row(
                children: [
                  Expanded(child: Divider()),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'または',
                      style: TextStyle(color: C.muted, fontSize: 11),
                    ),
                  ),
                  Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: 22),
              TextField(
                controller: searchController,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => search(),
                decoration: InputDecoration(
                  labelText: 'タイトル・著者・ISBN',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: searching
                      ? const Padding(
                          padding: EdgeInsets.all(14),
                          child: SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : IconButton(
                          onPressed: search,
                          tooltip: '検索',
                          icon: const Icon(Icons.arrow_forward),
                        ),
                ),
              ),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: addManually,
                  icon: const Icon(Icons.edit_note_outlined),
                  label: const Text('見つからない本を手入力'),
                ),
              ),
              if (searched) ...[
                const SizedBox(height: 24),
                Text('検索結果', style: serif(18)),
                const SizedBox(height: 8),
                if (searchError != null)
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: C.paperDeep,
                      borderRadius: R.cardRadius,
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.cloud_off_outlined, color: C.apricot),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            searchError!,
                            style: const TextStyle(
                              color: C.muted,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else if (searchResults.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: C.paperDeep,
                      borderRadius: R.cardRadius,
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.search_off, color: C.muted),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '該当する本はありません。手入力で登録できます。',
                            style: TextStyle(color: C.muted, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  for (final book in searchResults) ...[
                    SearchResult(book: book, onAdd: confirmAdd),
                    const SizedBox(height: 10),
                  ],
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

class IsbnScannerPage extends StatefulWidget {
  const IsbnScannerPage({super.key});

  @override
  State<IsbnScannerPage> createState() => _IsbnScannerPageState();
}

class _IsbnScannerPageState extends State<IsbnScannerPage> {
  final controller = MobileScannerController(
    formats: const [BarcodeFormat.ean13, BarcodeFormat.ean8],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool completed = false;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void detected(BarcodeCapture capture) {
    if (completed || capture.barcodes.isEmpty) return;
    final value = capture.barcodes.first.rawValue?.replaceAll(
      RegExp(r'[^0-9Xx]'),
      '',
    );
    if (value == null || (value.length != 10 && value.length != 13)) return;
    completed = true;
    controller.stop();
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      title: const Text('ISBNを読み取る'),
    ),
    body: Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(controller: controller, onDetect: detected),
        Center(
          child: Container(
            width: 300,
            height: 170,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.white, width: 2),
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        const Positioned(
          left: 24,
          right: 24,
          bottom: 44,
          child: Text(
            '本の裏表紙にあるISBNバーコードを枠の中に入れてください',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

class ManualBookDialog extends StatefulWidget {
  const ManualBookDialog({super.key});

  @override
  State<ManualBookDialog> createState() => _ManualBookDialogState();
}

class _ManualBookDialogState extends State<ManualBookDialog> {
  final titleController = TextEditingController();
  final authorController = TextEditingController();
  final isbnController = TextEditingController();
  final publisherController = TextEditingController();

  @override
  void dispose() {
    titleController.dispose();
    authorController.dispose();
    isbnController.dispose();
    publisherController.dispose();
    super.dispose();
  }

  void submit() {
    final title = titleController.text.trim();
    if (title.isEmpty) return;
    Navigator.pop(
      context,
      BookRecord(
        id: 'manual-${DateTime.now().microsecondsSinceEpoch}',
        title: title,
        author: authorController.text.trim().isEmpty
            ? '著者不明'
            : authorController.text.trim(),
        status: ReadingStatus.unread,
        coverColor: C.sage,
        coverAccent: const Color(0xFFE4C878),
        registeredAt: DateTime.now(),
        publisher: publisherController.text.trim().isEmpty
            ? null
            : publisherController.text.trim(),
        isbn: isbnController.text.trim().isEmpty
            ? null
            : isbnController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('本を手入力', style: serif(21)),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'タイトル（必須）'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: authorController,
              decoration: const InputDecoration(labelText: '著者'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: isbnController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'ISBN'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: publisherController,
              decoration: const InputDecoration(labelText: '出版社'),
              onSubmitted: (_) => submit(),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('キャンセル'),
      ),
      FilledButton(onPressed: submit, child: const Text('次へ')),
    ],
  );
}

class AddBookConfirmationDialog extends StatefulWidget {
  const AddBookConfirmationDialog({super.key, required this.book});

  final BookRecord book;

  @override
  State<AddBookConfirmationDialog> createState() =>
      _AddBookConfirmationDialogState();
}

class _AddBookConfirmationDialogState extends State<AddBookConfirmationDialog> {
  ReadingStatus status = ReadingStatus.unread;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('ステータスを選択', style: serif(21)),
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              BookCover(book: widget.book, width: 48, height: 72),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.book.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      widget.book.author,
                      style: const TextStyle(color: C.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Text('追加時の状態', style: TextStyle(color: C.muted, fontSize: 11)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final value in ReadingStatus.values)
                ChoiceChip(
                  label: Text(value.label),
                  selected: status == value,
                  onSelected: (_) => setState(() => status = value),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(switch (status) {
            ReadingStatus.wantToRead => 'まだ手元にない、これから読みたい本として追加します。',
            ReadingStatus.unread => '登録日を今日として、積読に追加します。',
            ReadingStatus.reading => '登録日と開始日を今日として追加します。',
            ReadingStatus.completed => 'すでに読了した本として追加します。今月の完読回数には含めません。',
          }, style: const TextStyle(color: C.muted, fontSize: 11)),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('キャンセル'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, status),
        child: const Text('本棚に追加'),
      ),
    ],
  );
}

class SearchResult extends StatelessWidget {
  const SearchResult({super.key, required this.book, required this.onAdd});
  final BookRecord book;
  final Future<void> Function(BookRecord) onAdd;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: C.paperDeep, borderRadius: R.cardRadius),
      child: Row(
        children: [
          BookCover(book: book, width: 54, height: 82),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  book.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Text(
                  book.author,
                  style: const TextStyle(color: C.muted, fontSize: 12),
                ),
                const SizedBox(height: 4),
                Text(
                  book.isbn ?? 'ISBNなし',
                  style: const TextStyle(color: C.muted, fontSize: 10),
                ),
              ],
            ),
          ),
          IconButton.filledTonal(
            onPressed: () => onAdd(book),
            tooltip: '本棚に追加',
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}

class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 11),
    child: Container(
      width: 44,
      height: 5,
      decoration: BoxDecoration(
        color: C.line,
        borderRadius: BorderRadius.circular(3),
      ),
    ),
  );
}

/// 取り込みを始める前に、どのファイルを選ぶのかを伝える。
class BooklogImportIntroDialog extends StatelessWidget {
  const BooklogImportIntroDialog({super.key});

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('ブクログから取り込む', style: serif(21)),
    content: SizedBox(
      width: 460,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('ブクログ（パソコンのWeb版）の本棚からエクスポートしたCSVファイルを選んでください。'),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: C.paperDeep,
              borderRadius: R.cardRadius,
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'CSVの書き出し方',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                SizedBox(height: 6),
                Text(
                  'ブクログの本棚を開き、スパナのマークから「エクスポート」を選ぶとCSVを保存できます。',
                  style: TextStyle(color: C.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'タイトル・著者・出版社・ISBN・読書状況・登録日・読了日を取り込みます。'
            '評価とレビュー、タグは取り込みません。すでに本棚にある本は追加しません。',
            style: TextStyle(color: C.muted, fontSize: 12),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('キャンセル'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, true),
        child: const Text('CSVを選ぶ'),
      ),
    ],
  );
}

/// 読み取った内訳を見せて、取り込むかどうかを決めてもらう。
class BooklogImportDialog extends StatelessWidget {
  const BooklogImportDialog({
    super.key,
    required this.plan,
    required this.fileName,
  });

  final BooklogImportPlan plan;
  final String fileName;

  @override
  Widget build(BuildContext context) {
    final preview = plan.books.take(4).toList();
    return AlertDialog(
      title: Text(plan.isEmpty ? '取り込む本がありません' : '取り込む内容', style: serif(21)),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                fileName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: C.muted, fontSize: 12),
              ),
              const SizedBox(height: 16),
              if (plan.isEmpty)
                const Text(
                  'このCSVから新しく追加できる本はありませんでした。'
                  'すでに本棚にある本は取り込みません。',
                )
              else ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${plan.books.length}',
                      style: serif(40, color: C.sage, height: 1),
                    ),
                    const SizedBox(width: 6),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text('冊を追加します', style: serif(17)),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final status in ReadingStatus.values)
                      if (plan.countOf(status) > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: status.soft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${status.label} ${plan.countOf(status)}',
                            style: TextStyle(
                              color: status.color,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                  ],
                ),
                const SizedBox(height: 18),
                for (final book in preview)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        BookCover(book: book, width: 34, height: 51),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                book.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                book.author,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: C.muted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                if (plan.books.length > preview.length)
                  Text(
                    'ほか${plan.books.length - preview.length}冊',
                    style: const TextStyle(color: C.muted, fontSize: 12),
                  ),
              ],
              if (plan.duplicates > 0 || plan.unreadableRows > 0) ...[
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: C.paperDeep,
                    borderRadius: R.cardRadius,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (plan.duplicates > 0)
                        Text(
                          'すでに本棚にある本${plan.duplicates}冊は追加しません。',
                          style: const TextStyle(color: C.muted, fontSize: 12),
                        ),
                      if (plan.unreadableRows > 0)
                        Text(
                          'タイトルもISBNもない${plan.unreadableRows}行は読み取れませんでした。',
                          style: const TextStyle(color: C.muted, fontSize: 12),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(plan.isEmpty ? '閉じる' : 'キャンセル'),
        ),
        if (!plan.isEmpty)
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('${plan.books.length}冊を取り込む'),
          ),
      ],
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.books,
    required this.onExport,
    required this.onImport,
    required this.exportDestination,
    required this.onExportDestinationChanged,
    required this.exportTiming,
    required this.onExportTimingChanged,
    required this.googleDriveAccount,
    required this.onConnectGoogleDrive,
    required this.lastExportedAt,
    required this.exporting,
    required this.weekStart,
    required this.onWeekStartChanged,
    required this.appTimeZone,
    required this.onTimeZoneChanged,
  });

  final List<BookRecord> books;
  final Future<void> Function() onExport;
  final Future<void> Function() onImport;
  final ExportDestination exportDestination;
  final ValueChanged<ExportDestination> onExportDestinationChanged;
  final ExportTiming exportTiming;
  final ValueChanged<ExportTiming> onExportTimingChanged;
  final String? googleDriveAccount;
  final Future<void> Function() onConnectGoogleDrive;
  final DateTime? lastExportedAt;
  final bool exporting;
  final WeekStart weekStart;
  final ValueChanged<WeekStart> onWeekStartChanged;
  final AppTimeZone appTimeZone;
  final ValueChanged<AppTimeZone> onTimeZoneChanged;

  Future<void> chooseExportDestination(BuildContext context) async {
    final value = await showDialog<ExportDestination>(
      context: context,
      builder: (_) => SimpleDialog(
        title: Text('書き出し先', style: serif(21)),
        children: [
          RadioGroup<ExportDestination>(
            groupValue: exportDestination,
            onChanged: (selected) => Navigator.pop(context, selected),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final destination in ExportDestination.values)
                  RadioListTile<ExportDestination>(
                    value: destination,
                    title: Text(destination.label),
                    subtitle: Text(switch (destination) {
                      ExportDestination.googleDrive => '専用フォルダへ直接保存',
                      ExportDestination.files => 'iPhoneの共有画面からファイルに保存',
                      ExportDestination.chooseEveryTime => '書き出すたびに保存先を選択',
                    }),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (value != null) onExportDestinationChanged(value);
  }

  Future<void> chooseExportTiming(BuildContext context) async {
    final value = await showDialog<ExportTiming>(
      context: context,
      builder: (_) => SimpleDialog(
        title: Text('書き出しタイミング', style: serif(21)),
        children: [
          RadioGroup<ExportTiming>(
            groupValue: exportTiming,
            onChanged: (selected) => Navigator.pop(context, selected),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const RadioListTile<ExportTiming>(
                  value: ExportTiming.manual,
                  title: Text('手動'),
                  subtitle: Text('「データを書き出す」を押したとき'),
                ),
                RadioListTile<ExportTiming>(
                  value: ExportTiming.automatic,
                  enabled: exportDestination == ExportDestination.googleDrive,
                  title: const Text('自動'),
                  subtitle: Text(
                    exportDestination == ExportDestination.googleDrive
                        ? '記録の更新後・アプリを再開したとき'
                        : 'Google Driveを書き出し先に選ぶと使えます',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (value != null) onExportTimingChanged(value);
  }

  Future<void> chooseWeekStart(BuildContext context) async {
    final value = await showDialog<WeekStart>(
      context: context,
      builder: (_) => SimpleDialog(
        title: Text('週の始まり', style: serif(21)),
        children: [
          RadioGroup<WeekStart>(
            groupValue: weekStart,
            onChanged: (selected) => Navigator.pop(context, selected),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final item in WeekStart.values)
                  RadioListTile<WeekStart>(
                    value: item,
                    title: Text(item.label),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (value != null) onWeekStartChanged(value);
  }

  Future<void> chooseTimeZone(BuildContext context) async {
    final value = await showDialog<AppTimeZone>(
      context: context,
      builder: (_) => SimpleDialog(
        title: Text('タイムゾーン', style: serif(21)),
        children: [
          RadioGroup<AppTimeZone>(
            groupValue: appTimeZone,
            onChanged: (selected) => Navigator.pop(context, selected),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final item in AppTimeZone.values)
                  RadioListTile<AppTimeZone>(
                    value: item,
                    title: Text(item.label),
                    subtitle: Text(
                      item == AppTimeZone.asiaTokyo
                          ? '日本時間で日付を扱います'
                          : 'iPhoneのタイムゾーン設定を使います',
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (value != null) onTimeZoneChanged(value);
  }

  void showAbout(BuildContext context) => showAboutDialog(
    context: context,
    applicationName: '本ごよみ',
    applicationVersion: '0.5.0',
    applicationLegalese: '読書記録はこの端末内に保存されます。',
    children: const [
      SizedBox(height: 8),
      Text('登録日・開始日・読了日と、再読の記録を管理する読書アプリです。'),
    ],
  );

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 110),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ScreenTitle(title: '設定', note: 'データの持ち出しと、表示のきまり。'),
                const SizedBox(height: 26),
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: C.sageSoft,
                    borderRadius: R.panelRadius,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          color: C.surface,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.cloud_done_outlined,
                          color: C.sage,
                          size: 23,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('この端末に保存されています', style: serif(16)),
                            const SizedBox(height: 2),
                            Text(
                              '${books.length}冊のデータを端末内に保存',
                              style: const TextStyle(
                                color: C.muted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 30),
                SettingsGroup(
                  title: 'データ',
                  items: [
                    (
                      Icons.folder_outlined,
                      '書き出し先',
                      exportDestination.label,
                      () => chooseExportDestination(context),
                    ),
                    (
                      Icons.schedule_outlined,
                      '書き出しタイミング',
                      exportTiming == ExportTiming.automatic
                          ? '自動（更新後・再開時）'
                          : '手動',
                      () => chooseExportTiming(context),
                    ),
                    if (exportDestination == ExportDestination.googleDrive)
                      (
                        googleDriveAccount == null
                            ? Icons.add_link
                            : Icons.cloud_done_outlined,
                        'Google Drive接続',
                        googleDriveAccount ?? 'アカウントを接続',
                        onConnectGoogleDrive.call,
                      ),
                    (
                      Icons.file_upload_outlined,
                      'データを書き出す',
                      exporting
                          ? '書き出し中…'
                          : lastExportedAt == null
                          ? '${exportDestination.label}へ・CSV／JSON'
                          : '最終 ${lastExportedAt!.month}/${lastExportedAt!.day} '
                                '${lastExportedAt!.hour.toString().padLeft(2, '0')}:'
                                '${lastExportedAt!.minute.toString().padLeft(2, '0')}',
                      onExport.call,
                    ),
                    (
                      Icons.file_download_outlined,
                      'ブクログから取り込む',
                      'エクスポートしたCSVを読み込む',
                      onImport.call,
                    ),
                  ],
                ),
                const SizedBox(height: 30),
                SettingsGroup(
                  title: '表示',
                  items: [
                    (
                      Icons.calendar_today_outlined,
                      '週の始まり',
                      weekStart.label,
                      () => chooseWeekStart(context),
                    ),
                    (
                      Icons.public_outlined,
                      'タイムゾーン',
                      appTimeZone.label,
                      () => chooseTimeZone(context),
                    ),
                  ],
                ),
                const SizedBox(height: 30),
                SettingsGroup(
                  title: 'このアプリについて',
                  items: [
                    (
                      Icons.info_outline,
                      '本ごよみ',
                      'バージョン 0.5.0',
                      () => showAbout(context),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// 設定の1行。アイコン・見出し・現在値と、押したときの動作。
typedef SettingsRow = (IconData, String, String, VoidCallback?);

class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, required this.title, required this.items});
  final String title;
  final List<SettingsRow> items;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(left: 2, bottom: 10),
        child: Text(
          title,
          style: const TextStyle(
            color: C.muted,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: C.surface,
          borderRadius: R.cardRadius,
          boxShadow: softShadow(blur: 20, y: 8),
        ),
        child: Column(
          children: [
            for (var index = 0; index < items.length; index++)
              InkWell(
                onTap: items[index].$4,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 15,
                  ),
                  decoration: BoxDecoration(
                    border: index == items.length - 1
                        ? null
                        : const Border(bottom: BorderSide(color: C.line)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: C.sageSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(items[index].$1, color: C.sage, size: 19),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              items[index].$2,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              items[index].$3,
                              style: const TextStyle(
                                color: C.muted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: C.muted, size: 20),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

String fullDate(DateTime d) => '${d.year}年${d.month}月${d.day}日';
