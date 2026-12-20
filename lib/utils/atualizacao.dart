// SPDX-FileCopyrightText: 2026 Wave
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fluffychat/config/setting_keys.dart';
import 'package:fluffychat/config/versao_wave.dart';
import 'package:fluffychat/utils/atalho_de_casa.dart';
import 'package:fluffychat/utils/platform_infos.dart';
import 'package:fluffychat/widgets/adaptive_dialogs/show_ok_cancel_alert_dialog.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher_string.dart';

String _t(BuildContext context, String pt, String en) =>
    Localizations.localeOf(context).languageCode == 'pt' ? pt : en;

/// Atualização do próprio Wave, direto do servidor da família: confere o
/// versao.json, baixa o instalador desta plataforma, confere o sha256 e
/// instala.
abstract class Atualizacao {
  static const _canal = MethodChannel('wave/ligacao');
  static bool _ocupada = false;

  /// [pedida] é quando a pessoa tocou em "Procurar atualização": avisa mesmo
  /// sem novidade e ignora o "Depois".
  static Future<void> confere(
    BuildContext context, {
    bool pedida = false,
  }) async {
    if (kIsWeb || _ocupada) return;
    if (!(Platform.isAndroid || Platform.isWindows || Platform.isLinux)) return;
    _ocupada = true;
    try {
      await _confere(context, pedida);
    } catch (e, s) {
      Logs().w('[Atualizacao] Não deu para conferir', e, s);
      if (pedida && context.mounted) {
        _diz(
          context,
          _t(
            context,
            'Não deu para conferir agora. Tente mais tarde.',
            'Could not check right now. Try again later.',
          ),
        );
      }
    } finally {
      _ocupada = false;
    }
  }

  static Future<void> _confere(BuildContext context, bool pedida) async {
    final agora = DateTime.now().millisecondsSinceEpoch;
    final adiada = AppSettings.atualizacaoAdiada.value;
    if (!pedida && agora - adiada < const Duration(hours: 20).inMilliseconds) {
      return;
    }
    final resposta = await http
        .get(Uri.parse('${enderecoDasVersoes}versao.json'))
        .timeout(const Duration(seconds: 20));
    if (resposta.statusCode != 200) throw 'HTTP ${resposta.statusCode}';
    final versao =
        jsonDecode(utf8.decode(resposta.bodyBytes)) as Map<String, Object?>;
    final casa = versao['casa'];
    if (casa is List && casa.every((e) => e is String && e.contains(':'))) {
      AtalhoDeCasa.enderecos = casa.cast<String>();
      await AppSettings.casaDoServidor.setItem(casa.join(','));
    }
    if (!context.mounted) return;
    if ((versao['numero'] as int) <= numeroDaVersao) {
      if (pedida) {
        _diz(
          context,
          _t(
            context,
            'Você já tem a versão mais nova.',
            'You already have the latest version.',
          ),
        );
      }
      return;
    }
    final arquivo =
        (versao['arquivos'] as Map<String, Object?>)[await _plataforma()]
            as Map<String, Object?>?;
    if (arquivo == null || !context.mounted) return;

    final notas = versao['notas'] as String? ?? '';
    final resposta2 = await showOkCancelAlertDialog(
      context: context,
      title: _t(context, 'Tem versão nova do Wave', 'New Wave version'),
      message: notas.isEmpty
          ? _t(
              context,
              'Leva um minuto e as conversas continuam aqui.',
              'It takes a minute and your chats stay here.',
            )
          : notas,
      okLabel: _t(context, 'Atualizar', 'Update'),
      cancelLabel: _t(context, 'Depois', 'Later'),
    );
    if (resposta2 != OkCancelResult.ok) {
      await AppSettings.atualizacaoAdiada.setItem(agora);
      return;
    }
    if (!context.mounted) return;
    final endereco = '$enderecoDasVersoes${arquivo['nome']}';
    if (Platform.isLinux) {
      // No Linux o app é uma pasta: baixa o pacote novo pelo navegador.
      await launchUrlString(endereco);
      return;
    }

    if (Platform.isAndroid &&
        !(await _canal.invokeMethod<bool>('podeInstalar') ?? true)) {
      // Só na primeira vez: o Android pede para liberar o Wave a se atualizar.
      if (!context.mounted) return;
      final vai = await showOkCancelAlertDialog(
        context: context,
        title: _t(context, 'Só desta vez', 'Just this once'),
        message: _t(
          context,
          'Na próxima tela, ligue "Permitir desta fonte" e volte para o Wave.',
          'On the next screen, turn on "Allow from this source" and come back to Wave.',
        ),
        okLabel: _t(context, 'Abrir', 'Open'),
        cancelLabel: _t(context, 'Depois', 'Later'),
      );
      if (vai != OkCancelResult.ok) return;
      await _canal.invokeMethod<void>('abreInstalar');
      var liberado = false;
      for (var i = 0; i < 180 && !liberado; i++) {
        await Future<void>.delayed(const Duration(seconds: 1));
        liberado = await _canal.invokeMethod<bool>('podeInstalar') ?? false;
      }
      if (!liberado) return;
    }
    if (!context.mounted) return;

    final andamento = ValueNotifier<double?>(null);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: Text(_t(context, 'Baixando a versão nova', 'Downloading')),
          content: ValueListenableBuilder(
            valueListenable: andamento,
            builder: (context, valor, _) =>
                LinearProgressIndicator(value: valor),
          ),
        ),
      ),
    );
    File? baixado;
    Object? erro;
    try {
      baixado = await _baixa(endereco, arquivo, andamento);
    } catch (e, s) {
      Logs().w('[Atualizacao] Download falhou', e, s);
      erro = e;
    }
    if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
    if (baixado == null) {
      if (context.mounted) {
        _diz(
          context,
          _t(
            context,
            'Não deu para baixar a versão nova ($erro).',
            'Could not download the new version ($erro).',
          ),
        );
      }
      return;
    }
    if (Platform.isAndroid) {
      // O Android mostra a confirmação e troca o app.
      await _canal.invokeMethod<void>('instala', {'caminho': baixado.path});
    } else {
      // O instalador fecha, troca e abre o Wave de novo.
      await Process.start(baixado.path, [
        '/SILENT',
        '/SUPPRESSMSGBOXES',
      ], mode: ProcessStartMode.detached);
      exit(0);
    }
  }

  static Future<String> _plataforma() async {
    if (Platform.isWindows) return 'windows';
    if (Platform.isLinux) return 'linux';
    return 'android-${await _canal.invokeMethod<String>('abi')}';
  }

  static Future<File> _baixa(
    String endereco,
    Map<String, Object?> arquivo,
    ValueNotifier<double?> andamento,
  ) async {
    final pasta = Directory(
      '${(await getTemporaryDirectory()).path}/wave-nova',
    );
    if (pasta.existsSync()) pasta.deleteSync(recursive: true);
    pasta.createSync(recursive: true);
    final destino = File('${pasta.path}/${arquivo['nome']}');
    final cliente = http.Client();
    try {
      final resposta = await cliente.send(
        http.Request('GET', Uri.parse(endereco)),
      );
      if (resposta.statusCode != 200) throw 'HTTP ${resposta.statusCode}';
      final total = arquivo['tamanho'] as int;
      final saida = destino.openWrite();
      var recebido = 0;
      await for (final pedaco in resposta.stream) {
        saida.add(pedaco);
        recebido += pedaco.length;
        andamento.value = (recebido / total).clamp(0, 1).toDouble();
      }
      await saida.close();
      final soma = await sha256.bind(destino.openRead()).first;
      if (soma.toString() != arquivo['sha256']) {
        destino.deleteSync();
        throw 'arquivo não confere';
      }
      return destino;
    } finally {
      cliente.close();
    }
  }

  static void _diz(BuildContext context, String texto) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(texto)));
}

/// Para quem quiser olhar na hora, nos ajustes.
class ProcurarAtualizacao extends StatelessWidget {
  const ProcurarAtualizacao({super.key});

  @override
  Widget build(BuildContext context) {
    if (!(PlatformInfos.isAndroid ||
        PlatformInfos.isWindows ||
        PlatformInfos.isLinux)) {
      return const SizedBox.shrink();
    }
    return ListTile(
      leading: const Icon(Icons.system_update_outlined),
      title: Text(_t(context, 'Procurar atualização', 'Check for updates')),
      onTap: () => Atualizacao.confere(context, pedida: true),
    );
  }
}
