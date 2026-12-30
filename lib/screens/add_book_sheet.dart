import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../models/book_record.dart';
import '../services/book_catalog.dart';
import '../theme/app_theme.dart';
import '../widgets/library_widgets.dart';

/// Result returned when adding a book from [AddBookSheet].
enum AddBookOutcome { added, duplicate }

class AddBookSheet extends StatefulWidget {
  const AddBookSheet({
    super.key,
    required this.onAdd,
    required this.catalog,
    required this.isAlreadyOnShelf,
  });

  final AddBookOutcome Function(BookRecord book) onAdd;
  final BookCatalog catalog;
  final bool Function(BookRecord book) isAlreadyOnShelf;

  @override
  State<AddBookSheet> createState() => _AddBookSheetState();
}

class _AddBookSheetState extends State<AddBookSheet> {
  final searchController = TextEditingController();
  ReadingStatus selectedStatus = ReadingStatus.unread;
  bool continuousScan = true;
  List<BookRecord> searchResults = [];
  final Set<String> addedKeys = {};
  bool searched = false;
  bool searching = false;
  String? searchError;

  String _bookKey(BookRecord book) =>
      normalizeIsbn(book.isbn) ?? book.title.trim().toLowerCase();

  bool _isAdded(BookRecord book) =>
      addedKeys.contains(_bookKey(book)) || widget.isAlreadyOnShelf(book);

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

  void addDirectly(BookRecord book) {
    final copy = book.asShelfCopy(status: selectedStatus);
    final outcome = widget.onAdd(copy);
    if (outcome == AddBookOutcome.added) {
      setState(() => addedKeys.add(_bookKey(book)));
    }
  }

  Future<void> addManually() async {
    final book = await showDialog<BookRecord>(
      context: context,
      builder: (_) => const ManualBookDialog(),
    );
    if (book != null && mounted) addDirectly(book);
  }

  Future<void> scanIsbn() async {
    if (!continuousScan) {
      final isbn = await Navigator.push<String>(
        context,
        MaterialPageRoute(builder: (_) => const IsbnScannerPage()),
      );
      if (isbn == null || !mounted) return;
      searchController.text = isbn;
      await search();
      return;
    }

    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => IsbnScannerPage(
          continuous: true,
          statusLabel: selectedStatus.label,
          onIsbnScanned: (isbn) async {
            final results = await widget.catalog.search(isbn);
            if (results.isEmpty) return '「$isbn」が見つかりませんでした';
            final first = results.first;
            final outcome = widget.onAdd(
              first.asShelfCopy(status: selectedStatus),
            );
            if (mounted && outcome == AddBookOutcome.added) {
              setState(() => addedKeys.add(_bookKey(first)));
            }
            return outcome == AddBookOutcome.added
                ? '「${first.title}」を${selectedStatus.label}に追加しました'
                : '「${first.title}」はすでに本棚にあります';
          },
        ),
      ),
    );
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: .88,
    minChildSize: .55,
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
            padding: const EdgeInsets.fromLTRB(22, 4, 22, 36),
            children: [
              const Text(
                'ADD TO LIBRARY',
                style: TextStyle(
                  color: C.clay,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.8,
                ),
              ),
              const SizedBox(height: 4),
              Text('本を追加', style: serif(26)),
              const SizedBox(height: 4),
              const Text(
                'ステータスを選んで、1タップで本棚へ登録できます。',
                style: TextStyle(color: C.muted, fontSize: 12.5),
              ),
              const SizedBox(height: 18),
              const Text(
                '登録時のステータス',
                style: TextStyle(
                  color: C.muted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final status in ReadingStatus.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _PreSelectStatusChip(
                          status: status,
                          selected: selectedStatus == status,
                          onTap: () => setState(() => selectedStatus = status),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: C.line),
                  borderRadius: BorderRadius.circular(10),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    Material(
                      color: C.forest,
                      child: InkWell(
                        onTap: scanIsbn,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 16,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.document_scanner_outlined,
                                color: Colors.white,
                                size: 24,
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
                                        fontSize: 14.5,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      '本の裏表紙をカメラに映して登録',
                                      style: TextStyle(
                                        color: Color(0xFFDDE7E2),
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_right,
                                color: Colors.white,
                                size: 20,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Container(
                      color: C.paper,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '連続バーコード読取',
                                  style: TextStyle(
                                    color: C.ink,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '複数冊をまとめて連続登録',
                                  style: TextStyle(
                                    color: C.muted,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: continuousScan,
                            activeTrackColor: C.forest,
                            onChanged: (value) =>
                                setState(() => continuousScan = value),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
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
              const SizedBox(height: 18),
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
              const SizedBox(height: 6),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Apple Books・国会図書館・openBD から検索',
                      style: TextStyle(color: C.muted, fontSize: 10.5),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: addManually,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: const Size(0, 32),
                    ),
                    icon: const Icon(Icons.edit_note_outlined, size: 17),
                    label: const Text(
                      '見つからない本を手入力',
                      style: TextStyle(fontSize: 11.5),
                    ),
                  ),
                ],
              ),
              if (searched) ...[
                const SizedBox(height: 18),
                Row(
                  children: [
                    Text('検索結果', style: serif(18)),
                    const Spacer(),
                    if (searchError == null)
                      Text(
                        '${searchResults.length}件',
                        style: const TextStyle(color: C.muted, fontSize: 12),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (searchError != null)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: C.paper,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.cloud_off_outlined, color: C.clay),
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
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: C.paper,
                      borderRadius: BorderRadius.circular(8),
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
                    SearchResult(
                      book: book,
                      targetStatus: selectedStatus,
                      alreadyAdded: _isAdded(book),
                      onAdd: () => addDirectly(book),
                    ),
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

class _PreSelectStatusChip extends StatelessWidget {
  const _PreSelectStatusChip({
    required this.status,
    required this.selected,
    required this.onTap,
  });

  final ReadingStatus status;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: '${status.label}で登録',
    child: Material(
      color: selected ? C.forest : C.surface,
      shape: StadiumBorder(
        side: BorderSide(color: selected ? C.forest : C.line),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected)
                const Icon(Icons.check, size: 14, color: Colors.white)
              else
                StatusDot(color: status.color, size: 6.5),
              const SizedBox(width: 5),
              Text(
                status.label,
                style: TextStyle(
                  color: selected ? Colors.white : C.ink,
                  fontSize: 12,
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

class SearchResult extends StatelessWidget {
  const SearchResult({
    super.key,
    required this.book,
    required this.targetStatus,
    required this.alreadyAdded,
    required this.onAdd,
  });

  final BookRecord book;
  final ReadingStatus targetStatus;
  final bool alreadyAdded;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: C.surface,
      border: Border.all(color: C.line),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        BookCover(book: book, width: 48, height: 72),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                book.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: serif(14.5, height: 1.3),
              ),
              const SizedBox(height: 2),
              Text(
                book.publisher == null
                    ? book.author
                    : '${book.author} · ${book.publisher}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: C.muted, fontSize: 11.5),
              ),
              const SizedBox(height: 2),
              Text(
                book.isbn ?? 'ISBNなし',
                style: const TextStyle(color: C.muted, fontSize: 10),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        alreadyAdded
            ? Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: C.forestSoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check, size: 14, color: C.forest),
                    SizedBox(width: 4),
                    Text(
                      '追加済み',
                      style: TextStyle(
                        color: C.forest,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              )
            : FilledButton(
                onPressed: onAdd,
                style: FilledButton.styleFrom(
                  backgroundColor: C.forest,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  minimumSize: const Size(0, 34),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  '＋ ${targetStatus.label}に追加',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
      ],
    ),
  );
}

class IsbnScannerPage extends StatefulWidget {
  const IsbnScannerPage({
    super.key,
    this.continuous = false,
    this.statusLabel,
    this.onIsbnScanned,
  });

  final bool continuous;
  final String? statusLabel;
  final Future<String> Function(String isbn)? onIsbnScanned;

  @override
  State<IsbnScannerPage> createState() => _IsbnScannerPageState();
}

class _IsbnScannerPageState extends State<IsbnScannerPage> {
  final controller = MobileScannerController(
    formats: const [BarcodeFormat.ean13, BarcodeFormat.ean8],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool completed = false;
  bool busy = false;
  int scannedCount = 0;
  String? lastMessage;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> detected(BarcodeCapture capture) async {
    if (completed || busy || capture.barcodes.isEmpty) return;
    final value = capture.barcodes.first.rawValue?.replaceAll(
      RegExp(r'[^0-9Xx]'),
      '',
    );
    if (value == null || (value.length != 10 && value.length != 13)) return;

    if (!widget.continuous || widget.onIsbnScanned == null) {
      completed = true;
      controller.stop();
      if (mounted) Navigator.pop(context, value);
      return;
    }

    setState(() => busy = true);
    final message = await widget.onIsbnScanned!(value);
    if (!mounted) return;
    setState(() {
      busy = false;
      scannedCount++;
      lastMessage = message;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      title: Text(widget.continuous ? '連続スキャン' : 'ISBNを読み取る'),
      actions: [
        if (widget.continuous)
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              '完了',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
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
        Positioned(
          left: 24,
          right: 24,
          bottom: 40,
          child: Column(
            children: [
              if (lastMessage != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: C.forest,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    lastMessage!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
              Text(
                widget.continuous
                    ? '裏表紙のISBNを連続で映してください（${widget.statusLabel ?? '積読'}・$scannedCount件処理）'
                    : '本の裏表紙にあるISBNバーコードを枠の中に入れてください',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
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
        coverColor: C.forest,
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
    backgroundColor: C.surface,
    title: Text('本を手入力', style: serif(20)),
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
      FilledButton(onPressed: submit, child: const Text('本棚に追加')),
    ],
  );
}
