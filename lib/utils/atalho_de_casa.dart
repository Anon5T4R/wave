// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';

/// Atalho de casa: quando o aparelho está na mesma rede do servidor, o Wave
/// fala direto com ele pelo endereço local, sem passar pela internet. O nome
/// e o certificado continuam os mesmos, então nada muda na conta; se o
/// endereço local não responder (fora de casa), segue pelo caminho normal.
///
/// Vale para toda ligação https do app com [servidor]: basta
/// `HttpOverrides.global = AtalhoDeCasa()` no começo do main.
class AtalhoDeCasa extends HttpOverrides {
  static const servidor = 'chat.taylorserver.com.br';

  /// Endereços do servidor na rede de casa, "ip:porta". O versao.json do
  /// servidor pode trazer a lista atual (campo `casa`).
  static List<String> enderecos = ['192.168.0.3:8448'];

  /// Verdadeiro quando a última ligação saiu pelo endereço de casa.
  static bool emCasa = false;

  static const _esperaDeCasa = Duration(milliseconds: 400);
  static const _descanso = Duration(minutes: 2);
  static DateTime _falhou = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final cliente = super.createHttpClient(context);
    cliente.connectionFactory = (uri, proxyHost, proxyPort) {
      if (proxyHost != null) return Socket.startConnect(proxyHost, proxyPort!);
      // Num WebSocket (as ligações usam um) o endereço chega aqui com porta 0:
      // o dart:io só troca pela porta padrão depois deste ponto.
      final seguro = uri.isScheme('https');
      final porta = uri.port != 0 ? uri.port : (seguro ? 443 : 80);
      if (!seguro) {
        return Socket.startConnect(uri.host, porta);
      }
      final tentaCasa =
          uri.host == servidor &&
          porta == 443 &&
          enderecos.isNotEmpty &&
          DateTime.now().difference(_falhou) > _descanso;
      if (!tentaCasa) {
        return SecureSocket.startConnect(uri.host, porta, context: context);
      }
      return Future.value(
        ConnectionTask.fromSocket<Socket>(
          _casaOuFora(uri.host, porta, context),
          () {},
        ),
      );
    };
    return cliente;
  }

  static Future<Socket> _casaOuFora(
    String nome,
    int porta,
    SecurityContext? context,
  ) async {
    for (final endereco in enderecos) {
      final partes = endereco.split(':');
      Socket? cru;
      try {
        cru = await Socket.connect(
          partes[0],
          int.parse(partes[1]),
          timeout: _esperaDeCasa,
        );
        // O certificado é conferido contra o nome de verdade: outro aparelho
        // que tenha esse IP numa rede qualquer não passa daqui.
        final seguro = await SecureSocket.secure(
          cru,
          host: servidor,
          context: context,
        ).timeout(const Duration(seconds: 4));
        emCasa = true;
        return seguro;
      } catch (_) {
        cru?.destroy();
      }
    }
    emCasa = false;
    _falhou = DateTime.now();
    try {
      return await SecureSocket.connect(nome, porta, context: context);
    } catch (_) {
      // Sem internet também: na próxima tentativa olha de novo para casa.
      _falhou = DateTime.fromMillisecondsSinceEpoch(0);
      rethrow;
    }
  }
}
