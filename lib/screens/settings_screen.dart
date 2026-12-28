import 'package:flutter/material.dart';

import '../models/book_record.dart';
import '../services/hon_no_ura_service.dart';
import '../services/plus_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/library_widgets.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.books,
    required this.onExportCsv,
    required this.onImportCsv,
    required this.exportDestinationLabel,
    required this.onChooseExportDestination,
    required this.weekStartLabel,
    required this.onChooseWeekStart,
    required this.timeZoneLabel,
    required this.onChooseTimeZone,
    required this.showHonNoUraLinks,
    required this.onToggleHonNoUraLinks,
    required this.onOpenUrl,
    required this.plusController,
    required this.paperTheme,
    required this.onOpenPlus,
    required this.onChoosePaperTheme,
    required this.onOpenYearlySummary,
    required this.onOpenWidgetGuide,
  });

  final List<BookRecord> books;
  final Future<void> Function() onExportCsv;
  final Future<void> Function() onImportCsv;
  final String exportDestinationLabel;
  final VoidCallback onChooseExportDestination;
  final String weekStartLabel;
  final VoidCallback onChooseWeekStart;
  final String timeZoneLabel;
  final VoidCallback onChooseTimeZone;
  final bool showHonNoUraLinks;
  final ValueChanged<bool> onToggleHonNoUraLinks;
  final Future<void> Function(Uri uri) onOpenUrl;
  final PlusController plusController;
  final AppPaperTheme paperTheme;
  final VoidCallback onOpenPlus;
  final VoidCallback onChoosePaperTheme;
  final VoidCallback onOpenYearlySummary;
  final VoidCallback onOpenWidgetGuide;

  void _showAbout(BuildContext context) => showAboutDialog(
    context: context,
    applicationName: '本ごよみ',
    applicationVersion: '0.6.0',
    applicationLegalese: '読書記録はこの端末内に保存されます。',
    children: const [
      SizedBox(height: 8),
      Text('登録日・開始日・読了日と、再読の記録を静かに管理する読書アプリです。'),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final totalReads = books.fold<int>(0, (sum, b) => sum + b.readCount);
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 64),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'PREFERENCES & DATA',
                    style: TextStyle(
                      color: C.clay,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text('設定', style: serif(30)),
                  const SizedBox(height: 22),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: C.forest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.phone_iphone_outlined,
                          color: Colors.white,
                          size: 25,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'この端末に保存されています',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${books.length}冊・$totalReads件の読書記録を端末内に保存',
                                style: const TextStyle(
                                  color: C.forestSoft,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.check_circle_outline,
                          color: Colors.white70,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  _PlusBannerCard(
                    controller: plusController,
                    onTap: onOpenPlus,
                  ),
                  const SizedBox(height: 26),
                  SettingsGroup(
                    title: 'データ',
                    items: [
                      SettingsGroupItem(
                        icon: Icons.folder_outlined,
                        title: '書き出し先',
                        subtitle: exportDestinationLabel,
                        onTap: onChooseExportDestination,
                      ),
                      SettingsGroupItem(
                        icon: Icons.file_download_outlined,
                        title: 'CSVバックアップを書き出す',
                        subtitle: '本棚CSV・読書履歴CSVを書き出し（$exportDestinationLabel）',
                        onTap: onExportCsv,
                      ),
                      SettingsGroupItem(
                        icon: Icons.restore_outlined,
                        title: 'CSVバックアップから復元',
                        subtitle: 'CSVファイルを取り込む',
                        badge: 'CSV',
                        onTap: onImportCsv,
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  SettingsGroup(
                    title: '表示',
                    items: [
                      SettingsGroupItem(
                        icon: Icons.palette_outlined,
                        title: '紙の質感テーマ',
                        subtitle: paperTheme.label,
                        badge: plusController.isPlus ? null : 'Plus',
                        onTap: onChoosePaperTheme,
                      ),
                      SettingsGroupItem(
                        icon: Icons.image_outlined,
                        title: '年間読書まとめカード',
                        subtitle: '1年の読書記録を画像でふり返る',
                        onTap: onOpenYearlySummary,
                      ),
                      SettingsGroupItem(
                        icon: Icons.widgets_outlined,
                        title: 'ホーム画面ウィジェット',
                        subtitle: 'iPhoneのホーム画面に今月の読了数を表示',
                        onTap: onOpenWidgetGuide,
                      ),
                      SettingsGroupItem(
                        icon: Icons.calendar_today_outlined,
                        title: '週の始まり',
                        subtitle: weekStartLabel,
                        onTap: onChooseWeekStart,
                      ),
                      SettingsGroupItem(
                        icon: Icons.public_outlined,
                        title: 'タイムゾーン',
                        subtitle: timeZoneLabel,
                        onTap: onChooseTimeZone,
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  SettingsGroup(
                    title: '姉妹メディア連携',
                    items: [
                      SettingsGroupItem(
                        icon: Icons.menu_book_outlined,
                        iconColor: C.honIndigo,
                        title: '賞と裏話の本棚（HON-NO-URA）',
                        subtitle: '全69の文学賞・漫画賞と執筆の裏話を収録',
                        trailing: const Icon(
                          Icons.open_in_new,
                          size: 18,
                          color: C.honIndigo,
                        ),
                        onTap: () => onOpenUrl(Uri.parse(HonNoUraWork.baseUrl)),
                      ),
                      SettingsGroupItem(
                        icon: Icons.auto_awesome_outlined,
                        iconColor: C.honIndigo,
                        title: '受賞作の裏話リンクを表示',
                        subtitle: '本棚・詳細画面で hon-no-ura.pages.dev と自動照合',
                        trailing: Switch(
                          value: showHonNoUraLinks,
                          activeTrackColor: C.forest,
                          onChanged: onToggleHonNoUraLinks,
                        ),
                        onTap: () => onToggleHonNoUraLinks(!showHonNoUraLinks),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  SettingsGroup(
                    title: 'このアプリについて',
                    items: [
                      SettingsGroupItem(
                        icon: Icons.bookmark_border,
                        title: '本ごよみ',
                        subtitle: 'バージョン 0.6.0 · アカウント不要・端末内完結',
                        onTap: () => _showAbout(context),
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
}

class _PlusBannerCard extends StatelessWidget {
  const _PlusBannerCard({required this.controller, required this.onTap});
  final PlusController controller;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final palette = HongoyomiPaperColors.of(context);
      if (controller.isPlus) {
        return Material(
          color: C.forest,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.verified_outlined, color: Colors.white, size: 22),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'HONGOYOMI PLUS',
                          style: TextStyle(
                            color: C.forestSoft,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.6,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          '本ごよみ Plus 利用中 · ご支援ありがとうございます',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: Colors.white70, size: 20),
                ],
              ),
            ),
          ),
        );
      }

      return Container(
        decoration: BoxDecoration(
          color: palette.surface,
          border: Border.all(color: C.forest),
          borderRadius: BorderRadius.circular(12),
        ),
        clipBehavior: Clip.antiAlias,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 3.5, color: C.clay),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'HONGOYOMI PLUS · 買い切り',
                              style: TextStyle(
                                color: C.clay,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.6,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: palette.forestSoft,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              controller.priceLabel,
                              style: const TextStyle(
                                color: C.forest,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text('書庫を、ずっと手元に。', style: serif(18)),
                      const SizedBox(height: 10),
                      const _PlusBullet('紙の質感テーマ（生成り文庫・薄藍和紙）'),
                      const _PlusBullet('年間読書まとめカード（PNG画像書き出し）'),
                      const _PlusBullet('広告なし・個人開発の応援（基本記録・CSVは無料）'),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: onTap,
                        style: FilledButton.styleFrom(
                          backgroundColor: C.forest,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(42),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: Text(
                          '本ごよみ Plus を見る（買い切り ${controller.priceLabel}）',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Center(
                        child: Text(
                          '月額なし・基本の読書記録はずっと無料無制限',
                          style: TextStyle(color: C.muted, fontSize: 10.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _PlusBullet extends StatelessWidget {
  const _PlusBullet(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      children: [
        const Icon(Icons.check, size: 14, color: C.forest),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: C.ink, fontSize: 12.5),
          ),
        ),
      ],
    ),
  );
}
