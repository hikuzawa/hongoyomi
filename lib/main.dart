import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'data/reading_repository.dart';
import 'models/book_record.dart';
import 'screens/add_book_sheet.dart';
import 'screens/book_detail_sheet.dart';
import 'screens/bookshelf_screen.dart';
import 'screens/calendar_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/plus_sheet.dart';
import 'screens/settings_screen.dart';
import 'screens/widget_guide_sheet.dart';
import 'screens/yearly_summary_sheet.dart';
import 'services/book_catalog.dart';
import 'services/deep_link_parser.dart';
import 'services/export_service.dart';
import 'services/hon_no_ura_service.dart';
import 'services/plus_controller.dart';
import 'services/widget_sync_service.dart';
import 'theme/app_theme.dart';
import 'widgets/library_widgets.dart';

export 'theme/app_theme.dart' show AppPaperTheme, C, ReadingStatusX, serif;

const bool _kScreenshotMode = bool.fromEnvironment('SCREENSHOT_MODE');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (_kScreenshotMode) {
    final screen = Uri.base.queryParameters['screen'] ?? 'home';
    final initialTab = switch (screen) {
      'bookshelf' || 'detail' => 1,
      'calendar' => 2,
      'settings' || 'plus' => 3,
      _ => 0,
    };
    runApp(
      ReadingLogApp(
        repository: MemoryReadingRepository(screenshotDemoBooks()),
        catalog: MemoryBookCatalog(demoSearchCatalog()),
        honNoUraCatalog: DefaultHonNoUraCatalog(),
        enableStoreListener: false,
        initialTab: initialTab,
        openFirstBookOnStart: screen == 'detail',
        openPlusOnStart: screen == 'plus',
      ),
    );
    return;
  }
  final repository = await HiveReadingRepository.open();
  runApp(
    ReadingLogApp(
      repository: repository,
      catalog: HttpBookCatalog(),
      honNoUraCatalog: DefaultHonNoUraCatalog(),
      enableStoreListener: true,
    ),
  );
}

class ReadingLogApp extends StatefulWidget {
  const ReadingLogApp({
    super.key,
    this.repository,
    this.catalog,
    this.honNoUraCatalog,
    this.plusController,
    this.enableStoreListener = false,
    this.initialTab = 0,
    this.openFirstBookOnStart = false,
    this.openPlusOnStart = false,
    this.onOpenUrl,
    this.onPickCsvContent,
    this.onShareSummaryBytes,
    this.initialDeepLink,
  });

  final ReadingRepository? repository;
  final BookCatalog? catalog;
  final HonNoUraCatalog? honNoUraCatalog;
  final PlusController? plusController;
  final bool enableStoreListener;
  final int initialTab;
  final bool openFirstBookOnStart;
  final bool openPlusOnStart;
  final Future<void> Function(Uri uri)? onOpenUrl;
  final Future<String?> Function()? onPickCsvContent;
  final Future<void> Function(Uint8List bytes, int year)? onShareSummaryBytes;
  final Uri? initialDeepLink;

  @override
  State<ReadingLogApp> createState() => _ReadingLogAppState();
}

class _ReadingLogAppState extends State<ReadingLogApp> {
  late final ReadingRepository _repository;
  late final PlusController _plusController;
  late final bool _ownsPlusController;
  late AppPaperTheme _paperTheme;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? MemoryReadingRepository(demoBooks());
    _ownsPlusController = widget.plusController == null;
    _plusController =
        widget.plusController ??
        PlusController(
          repository: _repository,
          enableStoreListener: widget.enableStoreListener,
        );
    final savedThemeName = _repository.loadPreferences()['paper_theme'];
    final loadedTheme = AppPaperTheme.values.firstWhere(
      (t) => t.name == savedThemeName,
      orElse: () => AppPaperTheme.washi,
    );
    _paperTheme = loadedTheme.isPlusOnly && !_plusController.isPlus
        ? AppPaperTheme.washi
        : loadedTheme;
    _plusController.addListener(_onPlusChanged);
    _plusController.init();
  }

  void _onPlusChanged() {
    if (!mounted) return;
    setState(() {
      if (_paperTheme.isPlusOnly && !_plusController.isPlus) {
        _paperTheme = AppPaperTheme.washi;
      }
    });
  }

  Future<void> _setPaperTheme(AppPaperTheme next) async {
    await _repository.savePreference('paper_theme', next.name);
    if (mounted) setState(() => _paperTheme = next);
  }

  @override
  void dispose() {
    _plusController.removeListener(_onPlusChanged);
    if (_ownsPlusController) {
      _plusController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '本ごよみ — 読書記録',
    debugShowCheckedModeBanner: false,
    theme: buildHongoyomiTheme(paperTheme: _paperTheme),
    home: AppShell(
      repository: _repository,
      catalog: widget.catalog,
      honNoUraCatalog: widget.honNoUraCatalog,
      plusController: _plusController,
      paperTheme: _paperTheme,
      onPaperThemeChanged: _setPaperTheme,
      initialTab: widget.initialTab,
      openFirstBookOnStart: widget.openFirstBookOnStart,
      openPlusOnStart: widget.openPlusOnStart,
      onOpenUrl: widget.onOpenUrl,
      onPickCsvContent: widget.onPickCsvContent,
      onShareSummaryBytes: widget.onShareSummaryBytes,
      initialDeepLink: widget.initialDeepLink,
    ),
  );
}

enum ExportDestination { googleDrive, files, chooseEveryTime }

extension ExportDestinationX on ExportDestination {
  String get label => switch (this) {
    ExportDestination.googleDrive => 'Google Drive',
    ExportDestination.files => 'ファイル',
    ExportDestination.chooseEveryTime => '毎回選ぶ',
  };

  String get instruction => switch (this) {
    ExportDestination.googleDrive => '次のiPhone共有画面で「Google Drive」を選んで保存してください。',
    ExportDestination.files => '次のiPhone共有画面で「“ファイル”に保存」を選んでください。',
    ExportDestination.chooseEveryTime => '次のiPhone共有画面から保存先を選んでください。',
  };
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
    coverColor: const Color(0xFF203F38),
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
    coverColor: const Color(0xFF282A30),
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
    coverColor: const Color(0xFF45423D),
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

List<BookRecord> screenshotDemoBooks([DateTime? now]) {
  final ref = now ?? DateTime.now();
  DateTime curDay(int d) =>
      DateTime(ref.year, ref.month, math.max(1, math.min(d, ref.day)));
  DateTime prevMonth(int offset, int d) {
    final base = DateTime(ref.year, ref.month - offset, 1);
    final lastDay = DateTime(base.year, base.month + 1, 0).day;
    return DateTime(base.year, base.month, math.min(d, lastDay));
  }

  return [
    BookRecord(
      id: 'ss-1',
      title: '夜は短し歩けよ乙女',
      author: '森見 登美彦',
      status: ReadingStatus.completed,
      coverColor: const Color(0xFF203F38),
      coverAccent: const Color(0xFFE4C878),
      registeredAt: prevMonth(2, 10),
      startedAt: curDay(1),
      completedDates: [prevMonth(3, 14), curDay(3)],
      publisher: 'KADOKAWA',
      isbn: '9784043878024',
    ),
    BookRecord(
      id: 'ss-2',
      title: 'コンビニ人間',
      author: '村田 沙耶香',
      status: ReadingStatus.completed,
      coverColor: const Color(0xFFE9E3D3),
      coverAccent: const Color(0xFFC04D35),
      registeredAt: prevMonth(4, 9),
      startedAt: curDay(5),
      completedDates: [prevMonth(4, 18), curDay(9)],
      publisher: '文藝春秋',
      isbn: '9784167911300',
      note: '静かな違和感とユーモアが忘れられない一冊。再読で細部の言葉遣いに気づけました。',
    ),
    BookRecord(
      id: 'ss-3',
      title: '海辺のカフカ',
      author: '村上 春樹',
      status: ReadingStatus.reading,
      coverColor: const Color(0xFF435C6D),
      coverAccent: const Color(0xFFD9C69A),
      registeredAt: prevMonth(1, 2),
      startedAt: curDay(math.max(1, ref.day - 4)),
      publisher: '新潮社',
      isbn: '9784101001548',
      note: '図書館の描写がとても心地よい。',
    ),
    BookRecord(
      id: 'ss-4',
      title: '暇と退屈の倫理学',
      author: '國分 功一郎',
      status: ReadingStatus.reading,
      coverColor: const Color(0xFFC65C3D),
      coverAccent: const Color(0xFFF0E5D1),
      registeredAt: prevMonth(1, 14),
      startedAt: curDay(math.max(1, ref.day - 2)),
      publisher: '新潮社',
      isbn: '9784101035413',
    ),
    BookRecord(
      id: 'ss-5',
      title: '百年の孤独',
      author: 'G・ガルシア＝マルケス',
      status: ReadingStatus.completed,
      coverColor: const Color(0xFF8A432F),
      coverAccent: const Color(0xFFE1B95B),
      registeredAt: prevMonth(5, 11),
      startedAt: prevMonth(1, 20),
      completedDates: [prevMonth(5, 22), prevMonth(2, 19), curDay(14)],
      publisher: '新潮社',
      isbn: '9784102052129',
    ),
    BookRecord(
      id: 'ss-6',
      title: '方舟',
      author: '夕木 春央',
      status: ReadingStatus.completed,
      coverColor: const Color(0xFF282A30),
      coverAccent: const Color(0xFFE8E2D3),
      registeredAt: prevMonth(2, 18),
      startedAt: curDay(16),
      completedDates: [prevMonth(1, 8), curDay(21)],
      publisher: '講談社',
      isbn: '9784065292686',
    ),
    BookRecord(
      id: 'ss-7',
      title: '木曜日にはココアを',
      author: '青山 美智子',
      status: ReadingStatus.unread,
      coverColor: const Color(0xFFB9C6BC),
      coverAccent: const Color(0xFF7B4C38),
      registeredAt: prevMonth(1, 1),
      publisher: '宝島社',
      isbn: '9784800297129',
    ),
    BookRecord(
      id: 'ss-8',
      title: '成瀬は天下を取りにいく',
      author: '宮島 未奈',
      status: ReadingStatus.wantToRead,
      coverColor: const Color(0xFFE2C667),
      coverAccent: const Color(0xFF294A54),
      registeredAt: prevMonth(1, 16),
      publisher: '新潮社',
      isbn: '9784103549512',
    ),
  ];
}

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    this.repository,
    this.catalog,
    this.honNoUraCatalog,
    this.plusController,
    this.paperTheme = AppPaperTheme.washi,
    this.onPaperThemeChanged,
    this.initialTab = 0,
    this.openFirstBookOnStart = false,
    this.openPlusOnStart = false,
    this.onOpenUrl,
    this.onPickCsvContent,
    this.onShareSummaryBytes,
    this.initialDeepLink,
  });

  final ReadingRepository? repository;
  final BookCatalog? catalog;
  final HonNoUraCatalog? honNoUraCatalog;
  final PlusController? plusController;
  final AppPaperTheme paperTheme;
  final Future<void> Function(AppPaperTheme theme)? onPaperThemeChanged;
  final int initialTab;
  final bool openFirstBookOnStart;
  final bool openPlusOnStart;
  final Future<void> Function(Uri uri)? onOpenUrl;
  final Future<String?> Function()? onPickCsvContent;
  final Future<void> Function(Uint8List bytes, int year)? onShareSummaryBytes;
  final Uri? initialDeepLink;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  late final ReadingRepository repository;
  late final BookCatalog catalog;
  late final HonNoUraCatalog honNoUraCatalog;
  late final PlusController plusController;
  late final bool _ownsPlusController;
  late List<BookRecord> books;
  final exportService = const ExportService();
  int selected = 0;
  ReadingStatus? shelfFilter;
  late ExportDestination exportDestination;
  late WeekStart weekStart;
  late AppTimeZone appTimeZone;
  late bool showHonNoUraLinks;

  @override
  void initState() {
    super.initState();
    selected = widget.initialTab;
    repository = widget.repository ?? MemoryReadingRepository(demoBooks());
    catalog = widget.catalog ?? MemoryBookCatalog(demoSearchCatalog());
    honNoUraCatalog = widget.honNoUraCatalog ?? DefaultHonNoUraCatalog();
    _ownsPlusController = widget.plusController == null;
    plusController =
        widget.plusController ??
        PlusController(repository: repository, enableStoreListener: false);
    books = repository.loadBooks();
    final preferences = repository.loadPreferences();
    exportDestination = ExportDestination.values.firstWhere(
      (value) => value.name == preferences['export_destination'],
      orElse: () => ExportDestination.chooseEveryTime,
    );
    weekStart = WeekStart.values.firstWhere(
      (value) => value.name == preferences['week_start'],
      orElse: () => WeekStart.monday,
    );
    appTimeZone = AppTimeZone.values.firstWhere(
      (value) => value.name == preferences['time_zone'],
      orElse: () => AppTimeZone.asiaTokyo,
    );
    showHonNoUraLinks = preferences['show_hon_no_ura_links'] as bool? ?? true;
    WidgetsBinding.instance.addObserver(this);
    WidgetSyncService.sync(books);
    _backfillMissingCovers();
    if (widget.honNoUraCatalog != null) {
      honNoUraCatalog.refresh().then((_) {
        if (mounted) setState(() {});
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final uri =
          widget.initialDeepLink ??
          Uri.tryParse(
            WidgetsBinding.instance.platformDispatcher.defaultRouteName,
          );
      if (uri != null) _handleIncomingUri(uri);
      if (widget.openFirstBookOnStart && books.isNotEmpty) {
        final target = books.firstWhere(
          (b) => b.readCount > 1 && b.note != null && b.note!.isNotEmpty,
          orElse: () => books.first,
        );
        openBook(target);
      } else if (widget.openPlusOnStart) {
        openPlusSheet();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_ownsPlusController) {
      plusController.dispose();
    }
    super.dispose();
  }

  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) async {
    return _handleIncomingUri(routeInformation.uri);
  }

  bool _handleIncomingUri(Uri uri) {
    final parsed = parseHongoyomiAddUri(uri);
    if (parsed == null) return false;
    _addBookRecord(parsed);
    setState(() {
      shelfFilter = parsed.status;
      selected = 1;
    });
    return true;
  }

  Future<void> _backfillMissingCovers() async {
    final preferences = repository.loadPreferences();
    if (preferences['cover_backfill_v1'] == true) return;
    var changed = false;
    for (final book in List<BookRecord>.of(books)) {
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
      changed = true;
    }
    await repository.savePreference('cover_backfill_v1', true);
    if (changed && mounted) setState(() {});
  }

  Future<void> _openUrl(Uri uri) async {
    if (widget.onOpenUrl != null) {
      await widget.onOpenUrl!(uri);
      return;
    }
    final launched = await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
    if (!launched && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('ページを開けませんでした')));
    }
  }

  Future<String?> _pickCsvContent() async {
    if (widget.onPickCsvContent != null) {
      return widget.onPickCsvContent!();
    }
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['csv'],
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    return utf8.decode(bytes, allowMalformed: true);
  }

  bool _isAlreadyOnShelf(BookRecord candidate) {
    final isbn = normalizeIsbn(candidate.isbn);
    if (isbn != null) {
      return books.any((item) => normalizeIsbn(item.isbn) == isbn);
    }
    return books.any(
      (item) =>
          item.title.trim().toLowerCase() ==
              candidate.title.trim().toLowerCase() &&
          item.author.trim().toLowerCase() ==
              candidate.author.trim().toLowerCase(),
    );
  }

  AddBookOutcome _addBookRecord(BookRecord book, {bool showFeedback = true}) {
    final isbn = normalizeIsbn(book.isbn);
    final duplicate = isbn != null
        ? books.cast<BookRecord?>().firstWhere(
            (item) => normalizeIsbn(item?.isbn) == isbn,
            orElse: () => null,
          )
        : books.cast<BookRecord?>().firstWhere(
            (item) =>
                item != null &&
                normalizeBookKey(item.title) == normalizeBookKey(book.title) &&
                normalizeBookKey(item.author) == normalizeBookKey(book.author),
            orElse: () => null,
          );
    if (duplicate != null) {
      if ((duplicate.coverImageUrl == null ||
              duplicate.coverImageUrl!.isEmpty) &&
          book.coverImageUrl?.isNotEmpty == true) {
        duplicate.coverImageUrl = book.coverImageUrl;
        repository.saveBook(duplicate);
      }
      if (showFeedback) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('「${duplicate.title}」はすでに本棚にあります')));
      }
      return AddBookOutcome.duplicate;
    }
    repository.saveBook(book);
    setState(() => books.insert(0, book));
    WidgetSyncService.sync(books);
    if (showFeedback) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('「${book.title}」を${book.status.label}で追加しました')),
      );
    }
    return AddBookOutcome.added;
  }

  void _quickComplete(BookRecord book) {
    final previousStatus = book.status;
    final previousStart = book.currentStartedAt;
    setState(() => book.finishReading(DateTime.now()));
    repository.saveBook(book);
    WidgetSyncService.sync(books);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('「${book.title}」を読了にしました'),
        action: SnackBarAction(
          label: '取り消す',
          textColor: C.forestSoft,
          onPressed: () {
            setState(() => book.undoLastFinish(previousStatus, previousStart));
            repository.saveBook(book);
            WidgetSyncService.sync(books);
          },
        ),
      ),
    );
  }

  void _quickAddFromHonNoUra(HonNoUraWork work) {
    final exists = books.any(
      (b) => normalizeBookKey(b.title) == normalizeBookKey(work.title),
    );
    if (exists) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('「${work.title}」はすでに本棚にあります')));
      return;
    }
    final record = BookRecord(
      id: 'hon-${DateTime.now().microsecondsSinceEpoch}',
      title: work.title,
      author: work.author,
      status: ReadingStatus.wantToRead,
      coverColor: C.forest,
      coverAccent: const Color(0xFFE7D9AE),
      registeredAt: DateTime.now(),
    );
    _addBookRecord(record);
  }

  void openBook(BookRecord book) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 720),
    builder: (_) => BookDetailSheet(
      book: book,
      honNoUraCatalog: honNoUraCatalog,
      showHonNoUraLinks: showHonNoUraLinks,
      onOpenUrl: _openUrl,
      onQuickAddRelated: _quickAddFromHonNoUra,
      onChanged: () {
        repository.saveBook(book);
        setState(() {});
        WidgetSyncService.sync(books);
      },
      onDelete: () {
        repository.deleteBook(book.id);
        setState(() => books.removeWhere((item) => item.id == book.id));
        WidgetSyncService.sync(books);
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
      isAlreadyOnShelf: _isAlreadyOnShelf,
      onAdd: (book) => _addBookRecord(book),
    ),
  );

  Future<void> exportCsvData() async {
    final proceed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: C.surface,
        title: Text('${exportDestination.label}へ書き出します', style: serif(20)),
        content: Text(
          '${exportDestination.instruction}\n\n本棚CSVと読書履歴CSVの2ファイルを書き出します。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('キャンセル'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('共有画面へ'),
          ),
        ],
      ),
    );
    if (proceed != true || !mounted) return;
    try {
      final result = await exportService.share(
        context,
        books,
        destinationLabel: exportDestination.label,
      );
      if (!mounted || result.status == ShareResultStatus.dismissed) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('CSVバックアップを書き出しました')));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('書き出しに失敗しました。もう一度お試しください。')));
    }
  }

  Future<void> importCsvData() async {
    try {
      final text = await _pickCsvContent();
      if (text == null || text.trim().isEmpty || !mounted) return;
      final result = exportService.importFromCsv(text, existingBooks: books);
      for (final book in result.books) {
        await repository.saveBook(book);
      }
      if (!mounted) return;
      setState(() => books = result.books);
      WidgetSyncService.sync(books);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'CSVを復元しました（新規${result.addedCount}冊・更新${result.updatedCount}冊・履歴${result.sessionsRestoredCount}件）',
          ),
        ),
      );
    } on FormatException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('CSVの読み込みに失敗しました。')));
    }
  }

  Future<void> chooseExportDestination() async {
    final value = await showDialog<ExportDestination>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        backgroundColor: C.surface,
        title: Text('書き出し先', style: serif(20)),
        children: [
          RadioGroup<ExportDestination>(
            groupValue: exportDestination,
            onChanged: (selected) => Navigator.pop(dialogContext, selected),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final destination in ExportDestination.values)
                  RadioListTile<ExportDestination>(
                    value: destination,
                    title: Text(destination.label),
                    subtitle: Text(switch (destination) {
                      ExportDestination.googleDrive => '共有画面でGoogle Driveを選択',
                      ExportDestination.files => 'iPhoneの「ファイル」に保存',
                      ExportDestination.chooseEveryTime => '書き出すたびに保存先を選択',
                    }),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (value != null) {
      await repository.savePreference('export_destination', value.name);
      if (mounted) setState(() => exportDestination = value);
    }
  }

  Future<void> chooseWeekStart() async {
    final value = await showDialog<WeekStart>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        backgroundColor: C.surface,
        title: Text('週の始まり', style: serif(20)),
        children: [
          RadioGroup<WeekStart>(
            groupValue: weekStart,
            onChanged: (selected) => Navigator.pop(dialogContext, selected),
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
    if (value != null) {
      await repository.savePreference('week_start', value.name);
      if (mounted) setState(() => weekStart = value);
    }
  }

  Future<void> chooseTimeZone() async {
    final value = await showDialog<AppTimeZone>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        backgroundColor: C.surface,
        title: Text('タイムゾーン', style: serif(20)),
        children: [
          RadioGroup<AppTimeZone>(
            groupValue: appTimeZone,
            onChanged: (selected) => Navigator.pop(dialogContext, selected),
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
    if (value != null) {
      await repository.savePreference('time_zone', value.name);
      if (mounted) setState(() => appTimeZone = value);
    }
  }

  void openPlusSheet() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 720),
    builder: (_) => PlusSheet(controller: plusController),
  );

  void openYearlySummarySheet({int? year}) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 720),
    builder: (_) => YearlySummarySheet(
      books: books,
      initialYear: year ?? DateTime.now().year,
      plusController: plusController,
      onOpenPlus: openPlusSheet,
      onShareImageBytes: widget.onShareSummaryBytes,
    ),
  );

  void openWidgetGuideSheet() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 720),
    builder: (_) => WidgetGuideSheet(books: books),
  );

  Future<void> choosePaperTheme() async {
    final value = await showDialog<AppPaperTheme>(
      context: context,
      builder: (dialogContext) {
        final palette = HongoyomiPaperColors.of(dialogContext);
        return SimpleDialog(
          backgroundColor: palette.surface,
          title: Text('紙の質感テーマ', style: serif(20)),
          children: [
            RadioGroup<AppPaperTheme>(
              groupValue: widget.paperTheme,
              onChanged: (selected) => Navigator.pop(dialogContext, selected),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final item in AppPaperTheme.values)
                    RadioListTile<AppPaperTheme>(
                      value: item,
                      title: Row(
                        children: [
                          Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              color: HongoyomiPaperColors.fromTheme(item).paper,
                              border: Border.all(
                                color: HongoyomiPaperColors.fromTheme(
                                  item,
                                ).line,
                              ),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(child: Text(item.label)),
                          if (item.isPlusOnly && !plusController.isPlus) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: palette.forestSoft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                'Plus',
                                style: TextStyle(
                                  color: C.forest,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      subtitle: Text(item.description),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
    if (value == null || !mounted) return;
    if (value.isPlusOnly && !plusController.isPlus) {
      openPlusSheet();
      return;
    }
    await widget.onPaperThemeChanged?.call(value);
  }

  void toggleHonNoUraLinks(bool enabled) {
    repository.savePreference('show_hon_no_ura_links', enabled);
    setState(() => showHonNoUraLinks = enabled);
  }

  void openShelfWithFilter(ReadingStatus? filter) {
    setState(() {
      shelfFilter = filter;
      selected = 1;
    });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, size) {
      final desktop = size.maxWidth >= 900;
      final pages = [
        DashboardScreen(
          books: books,
          onBookTap: openBook,
          onQuickComplete: _quickComplete,
          onOpenShelf: openShelfWithFilter,
          onSearch: () => setState(() => selected = 1),
        ),
        BookshelfScreen(
          books: books,
          initialFilter: shelfFilter,
          onFilterChanged: (next) => shelfFilter = next,
          onBookTap: openBook,
          honNoUraCatalog: honNoUraCatalog,
          showHonNoUraLinks: showHonNoUraLinks,
          onOpenUrl: _openUrl,
        ),
        CalendarScreen(
          books: books,
          onBookTap: openBook,
          weekStartMonday: weekStart == WeekStart.monday,
          onOpenYearlySummary: openYearlySummarySheet,
        ),
        SettingsScreen(
          books: books,
          onExportCsv: exportCsvData,
          onImportCsv: importCsvData,
          exportDestinationLabel: exportDestination.label,
          onChooseExportDestination: chooseExportDestination,
          weekStartLabel: weekStart.label,
          onChooseWeekStart: chooseWeekStart,
          timeZoneLabel: appTimeZone.label,
          onChooseTimeZone: chooseTimeZone,
          showHonNoUraLinks: showHonNoUraLinks,
          onToggleHonNoUraLinks: toggleHonNoUraLinks,
          onOpenUrl: _openUrl,
          plusController: plusController,
          paperTheme: widget.paperTheme,
          onOpenPlus: openPlusSheet,
          onChoosePaperTheme: choosePaperTheme,
          onOpenYearlySummary: openYearlySummarySheet,
          onOpenWidgetGuide: openWidgetGuideSheet,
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
            : FloatingActionButton.extended(
                onPressed: addBook,
                tooltip: '本を追加',
                elevation: 0,
                highlightElevation: 1,
                backgroundColor: C.forest,
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
                icon: const Icon(Icons.add, size: 20),
                label: const Text(
                  '本を追加',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
              ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: HongoyomiPaperColors.of(context).line),
            ),
          ),
          child: NavigationBar(
            height: 70,
            elevation: 0,
            backgroundColor: HongoyomiPaperColors.of(context).surface,
            indicatorColor: HongoyomiPaperColors.of(context).forestSoft,
            selectedIndex: selected,
            onDestinationSelected: (v) => setState(() => selected = v),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.space_dashboard_outlined),
                selectedIcon: Icon(Icons.space_dashboard, color: C.forest),
                label: 'ホーム',
              ),
              NavigationDestination(
                icon: Icon(Icons.auto_stories_outlined),
                selectedIcon: Icon(Icons.auto_stories, color: C.forest),
                label: '本棚',
              ),
              NavigationDestination(
                icon: Icon(Icons.calendar_month_outlined),
                selectedIcon: Icon(Icons.calendar_month, color: C.forest),
                label: '暦',
              ),
              NavigationDestination(
                icon: Icon(Icons.tune_outlined),
                selectedIcon: Icon(Icons.tune, color: C.forest),
                label: '設定',
              ),
            ],
          ),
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
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                icon: const Icon(Icons.add, size: 20),
                label: const Text('本を追加'),
              ),
              const Spacer(),
              const Row(
                children: [
                  Icon(Icons.phone_iphone_outlined, size: 17, color: C.moss),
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
      color: active ? C.forestSoft : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 21, color: active ? C.forest : C.muted),
              const SizedBox(width: 13),
              Text(
                label,
                style: TextStyle(
                  color: active ? C.forest : C.ink,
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
