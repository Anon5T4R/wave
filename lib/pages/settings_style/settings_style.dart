// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:file_picker/file_picker.dart';
import 'package:fluffychat/config/setting_keys.dart';
import 'package:fluffychat/config/temas_da_casa.dart';
import 'package:fluffychat/utils/account_config.dart';
import 'package:fluffychat/utils/file_selector.dart';
import 'package:fluffychat/widgets/future_loading_dialog.dart';
import 'package:fluffychat/widgets/theme_builder.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../widgets/matrix.dart';
import 'settings_style_view.dart';

class SettingsStyle extends StatefulWidget {
  const SettingsStyle({super.key});

  @override
  SettingsStyleController createState() => SettingsStyleController();
}

class SettingsStyleController extends State<SettingsStyle> {
  void setChatColor(Color? color) {
    AppSettings.colorSchemeSeedInt.setItem(
      color?.toARGB32() ?? AppSettings.colorSchemeSeedInt.defaultValue,
    );
    ThemeController.of(context).setPrimaryColor(color);
  }

  /// Aplica um tema pronto: cor, claro/escuro e fundo das conversas. O fundo
  /// vai para a conta, então vale em todos os aparelhos da pessoa.
  Future<void> aplicaTema(TemaDaCasa tema) async {
    final client = Matrix.of(context).client;
    final result = await showFutureLoadingDialog(
      context: context,
      future: () async {
        final fundo = tema.fundo;
        if (fundo == null) {
          await client.setApplicationAccountConfig(
            const ApplicationAccountConfig(),
          );
          return;
        }
        final bytes = await rootBundle.load(fundo);
        final url = await client.uploadContent(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
          filename: fundo.split('/').last,
        );
        await client.setApplicationAccountConfig(
          ApplicationAccountConfig(
            wallpaperUrl: url,
            wallpaperOpacity: tema.opacidade,
            wallpaperBlur: 0.0,
          ),
        );
      },
    );
    if (result.error != null || !mounted) return;
    setChatColor(tema.cor);
    switchTheme(tema.modo);
    setState(() {
      _wallpaperOpacity = null;
      _wallpaperBlur = null;
    });
  }

  Future<void> escolheCor() async {
    final cor = await showDialog<Color>(
      context: context,
      builder: (_) => EscolheCorDialog(
        inicial: currentColor ?? Theme.of(context).colorScheme.primary,
      ),
    );
    if (cor == null || !mounted) return;
    setChatColor(cor);
    setState(() {});
  }

  Future<void> setWallpaper() async {
    final client = Matrix.of(context).client;
    final picked = await selectFiles(context, type: FileType.image);
    final pickedFile = picked.firstOrNull;
    if (pickedFile == null) return;
    if (!mounted) return;

    await showFutureLoadingDialog(
      context: context,
      future: () async {
        final url = await client.uploadContent(
          await pickedFile.readAsBytes(),
          filename: pickedFile.name,
        );
        await client.updateApplicationAccountConfig(
          ApplicationAccountConfig(wallpaperUrl: url),
        );
      },
    );
  }

  double get wallpaperOpacity =>
      _wallpaperOpacity ??
      Matrix.of(context).client.applicationAccountConfig.wallpaperOpacity ??
      0.5;

  double? _wallpaperOpacity;

  Future<void> saveWallpaperOpacity(double opacity) async {
    final client = Matrix.of(context).client;
    final result = await showFutureLoadingDialog(
      context: context,
      future: () => client.updateApplicationAccountConfig(
        ApplicationAccountConfig(wallpaperOpacity: opacity),
      ),
    );
    if (result.isValue) return;

    setState(() {
      _wallpaperOpacity = client.applicationAccountConfig.wallpaperOpacity;
    });
  }

  void updateWallpaperOpacity(double opacity) {
    setState(() {
      _wallpaperOpacity = opacity;
    });
  }

  double get wallpaperBlur =>
      _wallpaperBlur ??
      Matrix.of(context).client.applicationAccountConfig.wallpaperBlur ??
      0.5;
  double? _wallpaperBlur;

  Future<void> saveWallpaperBlur(double blur) async {
    final client = Matrix.of(context).client;
    final result = await showFutureLoadingDialog(
      context: context,
      future: () => client.updateApplicationAccountConfig(
        ApplicationAccountConfig(wallpaperBlur: blur),
      ),
    );
    if (result.isValue) return;

    setState(() {
      _wallpaperBlur = client.applicationAccountConfig.wallpaperBlur;
    });
  }

  void updateWallpaperBlur(double blur) {
    setState(() {
      _wallpaperBlur = blur;
    });
  }

  void deleteChatWallpaper() => showFutureLoadingDialog(
    context: context,
    future: () {
      final client = Matrix.of(context).client;
      return client.setApplicationAccountConfig(
        ApplicationAccountConfig(
          listWallpaperUrl: client.applicationAccountConfig.listWallpaperUrl,
        ),
      );
    },
  );

  /// Wave: fundo próprio da lista de conversas.
  Future<void> setListWallpaper() async {
    final client = Matrix.of(context).client;
    final picked = await selectFiles(context, type: FileType.image);
    final pickedFile = picked.firstOrNull;
    if (pickedFile == null) return;
    if (!mounted) return;

    await showFutureLoadingDialog(
      context: context,
      future: () async {
        final url = await client.uploadContent(
          await pickedFile.readAsBytes(),
          filename: pickedFile.name,
        );
        await client.updateApplicationAccountConfig(
          ApplicationAccountConfig(listWallpaperUrl: url),
        );
      },
    );
  }

  void deleteListWallpaper() => showFutureLoadingDialog(
    context: context,
    future: () {
      final client = Matrix.of(context).client;
      final atual = client.applicationAccountConfig;
      return client.setApplicationAccountConfig(
        ApplicationAccountConfig(
          wallpaperUrl: atual.wallpaperUrl,
          wallpaperOpacity: atual.wallpaperOpacity,
          wallpaperBlur: atual.wallpaperBlur,
        ),
      );
    },
  );

  ThemeMode get currentTheme => ThemeController.of(context).themeMode;
  Color? get currentColor => ThemeController.of(context).primaryColor;

  void switchTheme(ThemeMode? newTheme) {
    if (newTheme == null) return;
    switch (newTheme) {
      case ThemeMode.light:
        ThemeController.of(context).setThemeMode(ThemeMode.light);
        break;
      case ThemeMode.dark:
        ThemeController.of(context).setThemeMode(ThemeMode.dark);
        break;
      case ThemeMode.system:
        ThemeController.of(context).setThemeMode(ThemeMode.system);
        break;
    }
    setState(() {});
  }

  Future<void> changeFontSizeFactor(double d) async {
    await AppSettings.fontSizeFactor.setItem(d);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => SettingsStyleView(this);
}
