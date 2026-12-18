import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dementia_care/features/cognitive_games/domain/game_catalog.dart';

void main() {
  tearDown(() => AppColors.dark = false);

  for (final dark in [false, true]) {
    test('every game picture stands out on cards (${dark ? 'dark' : 'light'})', () {
      AppColors.dark = dark;
      final colors = [
        for (final item in EverydayItems.all) item.color,
        ...EverydayItems.altColors,
      ];
      for (final c in colors) {
        expect(AppColors.contrast(AppColors.readableOn(c), AppColors.surface),
            greaterThanOrEqualTo(3.0),
            reason: 'colour $c');
      }
    });

    test('sleep colours reach 3:1 on the background (${dark ? 'dark' : 'light'})', () {
      AppColors.dark = dark;
      for (final c in [
        AppColors.sleepGreen,
        AppColors.sleepYellow,
        AppColors.sleepOrange,
        AppColors.sleepRed,
      ]) {
        expect(AppColors.contrast(c, AppColors.background), greaterThanOrEqualTo(3.0),
            reason: 'colour $c');
      }
    });
  }

  test('colours that already pass are left unchanged', () {
    const blue = Color(0xFF1565C0);
    expect(AppColors.readableOn(blue), blue);
  });
}
