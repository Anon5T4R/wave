// SPDX-FileCopyrightText: 2026 Wave
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui';

import 'package:fluffychat/config/app_config.dart';
import 'package:fluffychat/utils/account_config.dart';
import 'package:fluffychat/widgets/matrix.dart';
import 'package:fluffychat/widgets/mxc_image.dart';
import 'package:material_ui/material_ui.dart';

/// Um tema pronto do app. `fundo` nulo quer dizer sem imagem nas conversas.
class TemaDaCasa {
  final String nome;
  final Color? cor;
  final ThemeMode modo;
  final String? fundo;
  final double opacidade;

  const TemaDaCasa({
    required this.nome,
    required this.cor,
    required this.modo,
    this.fundo,
    this.opacidade = 0.5,
  });
}

const temasDaCasa = [
  TemaDaCasa(nome: 'Padrão', cor: null, modo: ThemeMode.system),
  TemaDaCasa(
    nome: 'Hame',
    cor: Color(0xFF8E44D6),
    modo: ThemeMode.dark,
    fundo: 'assets/temas/hame.jpg',
  ),
  TemaDaCasa(
    nome: 'Ryuu',
    cor: Color(0xFF4F8A3C),
    modo: ThemeMode.dark,
    fundo: 'assets/temas/ryuu.jpg',
  ),
  TemaDaCasa(
    nome: 'Ryuu, chá',
    cor: Color(0xFF6BA84F),
    modo: ThemeMode.light,
    fundo: 'assets/temas/ryuu-cha.jpg',
  ),
];

class GradeDeTemas extends StatelessWidget {
  final void Function(TemaDaCasa) onEscolhe;

  const GradeDeTemas({required this.onEscolhe, super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          title: Text(
            'Temas prontos',
            style: TextStyle(
              color: theme.colorScheme.secondary,
              fontWeight: FontWeight.bold,
            ),
          ),
          subtitle: const Text(
            'Toque num tema para aplicar. Depois, mude abaixo a cor, o fundo e '
            'o que mais quiser.',
          ),
        ),
        SizedBox(
          height: 190,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            itemCount: temasDaCasa.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) => _Cartao(
              tema: temasDaCasa[i],
              onTap: () => onEscolhe(temasDaCasa[i]),
            ),
          ),
        ),
      ],
    );
  }
}

class _Cartao extends StatelessWidget {
  final TemaDaCasa tema;
  final VoidCallback onTap;

  const _Cartao({required this.tema, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final fundo = tema.fundo;
    final cores = ColorScheme.fromSeed(
      seedColor: tema.cor ?? AppConfig.chatColor,
      brightness: tema.modo == ThemeMode.dark
          ? Brightness.dark
          : Brightness.light,
    );
    return Semantics(
      button: true,
      label: 'Tema ${tema.nome}',
      child: Material(
        color: cores.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConfig.borderRadius),
          side: BorderSide(color: cores.primary, width: 2),
        ),
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 120,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: fundo == null
                      ? Icon(
                          Icons.forum_outlined,
                          size: 40,
                          color: cores.primary,
                        )
                      : Image.asset(fundo, fit: BoxFit.cover, cacheWidth: 360),
                ),
                Container(
                  color: cores.primaryContainer,
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    tema.nome,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: cores.onPrimaryContainer),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Escolha livre de cor, por matiz, força e brilho.
class EscolheCorDialog extends StatefulWidget {
  final Color inicial;

  const EscolheCorDialog({required this.inicial, super.key});

  @override
  State<EscolheCorDialog> createState() => _EscolheCorDialogState();
}

class _EscolheCorDialogState extends State<EscolheCorDialog> {
  late HSVColor _cor = HSVColor.fromColor(widget.inicial);

  @override
  Widget build(BuildContext context) => AlertDialog.adaptive(
    title: const Text('Escolher cor'),
    content: Material(
      type: MaterialType.transparency,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 56,
            decoration: BoxDecoration(
              color: _cor.toColor(),
              borderRadius: BorderRadius.circular(AppConfig.borderRadius),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Cor'),
          Slider(
            max: 360,
            value: _cor.hue,
            onChanged: (v) => setState(() => _cor = _cor.withHue(v)),
          ),
          const Text('Força'),
          Slider(
            value: _cor.saturation,
            onChanged: (v) => setState(() => _cor = _cor.withSaturation(v)),
          ),
          const Text('Brilho'),
          Slider(
            value: _cor.value,
            onChanged: (v) => setState(() => _cor = _cor.withValue(v)),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancelar'),
      ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(_cor.toColor()),
        child: const Text('Usar'),
      ),
    ],
  );
}

/// Põe o papel de parede escolhido atrás da lista de conversas, mais apagado
/// que dentro da conversa para os nomes continuarem fáceis de ler.
class FundoDoTema extends StatelessWidget {
  final Widget child;

  const FundoDoTema({required this.child, super.key});

  @override
  Widget build(BuildContext context) {
    final config = Matrix.of(context).client.applicationAccountConfig;
    final fundo = config.listWallpaperUrl ?? config.wallpaperUrl;
    if (fundo == null) return child;
    final desfoque = config.wallpaperBlur ?? 0.0;
    // A imagem só cobre a tela inteira se souber o tamanho dela.
    final Widget imagem = LayoutBuilder(
      builder: (context, espaco) => MxcImage(
        cacheKey: fundo.toString(),
        uri: fundo,
        fit: BoxFit.cover,
        width: espaco.maxWidth,
        height: espaco.maxHeight,
        isThumbnail: false,
        // Decodifica no tamanho da tela, não no da foto original.
        decodeWidth: (espaco.maxWidth * MediaQuery.devicePixelRatioOf(context))
            .ceil(),
        placeholder: (_) => const SizedBox.shrink(),
      ),
    );
    return Stack(
      children: [
        Positioned.fill(
          child: Opacity(
            opacity: (config.wallpaperOpacity ?? 0.5) * 0.6,
            // Sem desfoque, não cria a camada de filtro à toa: é a parte mais
            // pesada para o chip de vídeo e fica na primeira tela do app.
            child: desfoque <= 0
                ? imagem
                : ImageFiltered(
                    imageFilter: ImageFilter.blur(
                      sigmaX: desfoque,
                      sigmaY: desfoque,
                    ),
                    child: imagem,
                  ),
          ),
        ),
        child,
      ],
    );
  }
}
