import 'package:flutter/material.dart';

import '../services/plus_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/library_widgets.dart';

class PlusSheet extends StatelessWidget {
  const PlusSheet({super.key, required this.controller});

  final PlusController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final palette = HongoyomiPaperColors.of(context);
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Center(child: SheetHandle()),
            const SizedBox(height: 12),
            const Text(
              'HONGOYOMI PLUS · 買い切り',
              style: TextStyle(
                color: C.clay,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.8,
              ),
            ),
            const SizedBox(height: 6),
            Text('書庫を、ずっと手元に。', style: serif(24)),
            const SizedBox(height: 8),
            const Text(
              '月額課金やアプリ内広告はありません。一度きりの購入で、ずっとお使いいただけます。',
              style: TextStyle(color: C.muted, fontSize: 13, height: 1.6),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: palette.paper,
                border: Border.all(color: palette.line),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ずっと無料（無制限）',
                    style: TextStyle(
                      color: C.muted,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 8),
                  _FeatureRow(
                    icon: Icons.check_circle_outline,
                    color: C.moss,
                    text: '読書記録（冊数無制限・4状態・再読管理）',
                  ),
                  _FeatureRow(
                    icon: Icons.check_circle_outline,
                    color: C.moss,
                    text: '書影入り読書カレンダー（月・年表示）',
                  ),
                  _FeatureRow(
                    icon: Icons.check_circle_outline,
                    color: C.moss,
                    text: 'CSVバックアップの書き出しと復元・広告なし',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: palette.surface,
                border: Border.all(color: C.forest),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          '本ごよみ Plus（買い切り）',
                          style: TextStyle(
                            color: C.forest,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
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
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const _FeatureRow(
                    icon: Icons.palette_outlined,
                    color: C.forest,
                    text: '紙の質感テーマ（生成り文庫・薄藍和紙）',
                  ),
                  const _FeatureRow(
                    icon: Icons.image_outlined,
                    color: C.forest,
                    text: '年間読書まとめカード（PNG画像書き出し）',
                  ),
                  const _FeatureRow(
                    icon: Icons.favorite_border,
                    color: C.clay,
                    text: '個人開発の継続・改善への応援',
                  ),
                ],
              ),
            ),
            if (controller.statusMessage != null) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: C.clay.withValues(alpha: .08),
                  border: Border.all(color: C.clay.withValues(alpha: .35)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  controller.statusMessage!,
                  style: const TextStyle(
                    color: C.ink,
                    fontSize: 12.5,
                    height: 1.5,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            if (controller.isPlus) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: palette.forestSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.verified_outlined, color: C.forest, size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '本ごよみ Plus をご利用中です（応援ありがとうございます）',
                        style: TextStyle(
                          color: C.forest,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                style: FilledButton.styleFrom(
                  backgroundColor: C.forest,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text('閉じる'),
              ),
            ] else ...[
              FilledButton(
                onPressed: controller.isBusy ? null : controller.buyPlus,
                style: FilledButton.styleFrom(
                  backgroundColor: C.forest,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: controller.isBusy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        '購入する（${controller.priceLabel}・買い切り）',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed:
                    controller.isBusy ? null : controller.restorePurchases,
                style: OutlinedButton.styleFrom(
                  foregroundColor: C.ink,
                  side: BorderSide(color: palette.line),
                  minimumSize: const Size.fromHeight(44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text(
                  '購入を復元する',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ],
        ),
      );
    },
  );
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 15, color: color),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: C.ink, fontSize: 12.5, height: 1.45),
          ),
        ),
      ],
    ),
  );
}
