// SPDX-FileCopyrightText: 2026 Wave
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:fluffychat/config/app_config.dart';
import 'package:fluffychat/config/setting_keys.dart';
import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/utils/matrix_sdk_extensions/matrix_locals.dart';
import 'package:fluffychat/utils/platform_infos.dart';
import 'package:fluffychat/utils/push_helper.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:matrix/matrix.dart';

/// O que o celular já liberou para os avisos chegarem.
typedef EstadoDosAvisos = ({
  bool ligada,
  bool avisos,
  bool bateria,
  bool temInicio,
  String marca,
});

/// Recebe mensagens com o app fechado sem passar pelo Google: com a tela
/// fechada, espera por novidades no servidor da família e mostra o aviso aqui
/// mesmo. O serviço do Android (LigacaoService.kt) mantém o app vivo.
abstract class LigacaoPropria {
  static const _canal = MethodChannel('wave/ligacao');

  /// Quanto o servidor segura cada pergunta sem novidade. Esperas longas gastam
  /// menos bateria; a Cloudflare corta em 100 segundos.
  static const espera = Duration(seconds: 85);

  static final _avisos = FlutterLocalNotificationsPlugin();
  static final _escutas = <String, List<StreamSubscription>>{};
  static final _rodando = <String>{};

  static List<Client> Function() _clientes = () => [];
  static String? Function() _salaAberta = () => null;
  static bool _telaAberta = true;
  static Completer<void> _acordar = Completer();

  static bool get suportada => PlatformInfos.isAndroid;

  static bool get ativa => suportada && AppSettings.ligacaoPropria.value;

  /// Começa a cuidar das contas. Pode ser chamada de novo a qualquer momento.
  static Future<void> inicia({
    required List<Client> Function() clientes,
    String? Function()? salaAberta,
    bool? telaAberta,
  }) async {
    if (!suportada) return;
    _clientes = clientes;
    if (salaAberta != null) _salaAberta = salaAberta;
    if (telaAberta != null) _telaAberta = telaAberta;
    _canal.setMethodCallHandler((chamada) async {
      if (chamada.method == 'acorda') _acorda();
    });
    await _confere();
  }

  static Future<void> muda(bool ligar) async {
    await AppSettings.ligacaoPropria.setItem(ligar);
    await _confere();
  }

  /// Chamado quando o app vai para a frente ou sai dela.
  static void mudaTela(bool aberta) {
    _telaAberta = aberta;
    _confere();
  }

  static Future<void> _confere() async {
    final contas = _clientes().where((c) => c.isLogged()).toList();
    final nomes = contas.map((c) => c.clientName).toSet();
    for (final nome in _escutas.keys.toList()) {
      if (ativa && nomes.contains(nome)) continue;
      for (final escuta in _escutas.remove(nome)!) {
        escuta.cancel();
      }
    }
    if (!ativa || contas.isEmpty) {
      _acorda();
      await _chama('desliga');
      return;
    }
    for (final conta in contas) {
      _escutas[conta.clientName] ??= [
        conta.onNotification.stream.listen(_avisa),
        // Não deixa o celular dormir no meio do caminho.
        conta.onSyncStatus.stream
            .where((s) => !_telaAberta && s.status == SyncStatus.processing)
            .listen((_) => _chama('segura', {'ms': 15000})),
      ];
      if (!_telaAberta) unawaited(_vigia(conta));
    }
    await _chama('liga');
  }

  /// Laço de espera com a tela fechada. Com a tela aberta, quem cuida é o SDK.
  static Future<void> _vigia(Client conta) async {
    if (!_rodando.add(conta.clientName)) return;
    var pausa = const Duration(seconds: 5);
    try {
      while (ativa && !_telaAberta && conta.isLogged()) {
        await conta.oneShotSync(timeout: espera);
        if (conta.onSyncStatus.value?.status != SyncStatus.error) {
          pausa = const Duration(seconds: 5);
          continue;
        }
        // Sem internet ou servidor fora: tenta cada vez menos, até a rede
        // voltar ou o alarme do Android chamar.
        final acordou = _acordar.future;
        await Future.any([Future.delayed(pausa), acordou]);
        pausa = pausa * 2 > const Duration(minutes: 5)
            ? const Duration(minutes: 5)
            : pausa * 2;
      }
    } finally {
      _rodando.remove(conta.clientName);
    }
  }

  static void _acorda() {
    final antigo = _acordar;
    _acordar = Completer();
    antigo.complete();
  }

  static Future<void> _avisa(Event evento) async {
    try {
      if (evento.type == EventTypes.RoomMember) return await _convite(evento);
      await pushHelper(
        PushNotification(
          eventId: evento.eventId,
          roomId: evento.room.id,
          counts: PushNotificationCounts(
            unread: evento.room.client.rooms
                .where((sala) => sala.isUnreadOrInvited)
                .length,
          ),
          devices: [
            PushNotificationDevice.fromJson({
              'app_id': AppConfig.pushNotificationsAppId,
              'pushkey': '',
              'data': {'client_name': evento.room.client.clientName},
            }),
          ],
        ),
        clients: _clientes(),
        activeRoomId: _telaAberta ? _salaAberta() : null,
        flutterLocalNotificationsPlugin: _avisos,
      );
    } catch (e, s) {
      Logs().w('[Ligacao] Aviso com problema', e, s);
    }
  }

  static Future<void> _convite(Event evento) async {
    final l10n = await lookupL10n(PlatformDispatcher.instance.locale);
    final sala = evento.room;
    await _avisos.show(
      id: '${sala.client.clientName}_${sala.id}'.hashCode,
      title: sala.getLocalizedDisplayname(MatrixLocals(l10n)),
      body: l10n.youInvitedBy(
        evento.senderFromMemoryOrFallback.calcDisplayname(),
      ),
      notificationDetails: _detalhes(l10n, sala.client.clientName),
      payload: FluffyChatPushPayload(
        sala.client.clientName,
        sala.id,
        evento.eventId,
      ).toString(),
    );
  }

  static NotificationDetails _detalhes(L10n l10n, String? grupo) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          AppConfig.pushNotificationsChannelId,
          l10n.incomingMessages,
          importance: Importance.high,
          priority: Priority.max,
          category: AndroidNotificationCategory.message,
          groupKey: grupo,
        ),
      );

  static Future<void> avisoDeTeste(String titulo, String texto) async {
    final l10n = await lookupL10n(PlatformDispatcher.instance.locale);
    await _avisos.show(
      id: 7302,
      title: titulo,
      body: texto,
      notificationDetails: _detalhes(l10n, null),
    );
  }

  static Future<EstadoDosAvisos> estado() async {
    final r = await _canal.invokeMapMethod<String, Object?>('estado') ?? {};
    return (
      ligada: r['ligada'] == true,
      avisos: r['avisos'] == true,
      bateria: r['bateria'] == true,
      temInicio: r['temInicio'] == true,
      marca: r['marca'] as String? ?? '',
    );
  }

  /// Pede a permissão; se o Android não mostrar mais a pergunta, abre o ajuste.
  static Future<void> pedeAvisos() async {
    final ok = await _avisos
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    if (ok != true) await _chama('abreAvisos');
  }

  static Future<void> abreBateria() => _chama('abreBateria');

  static Future<void> abreInicio() => _chama('abreInicio');

  static Future<void> _chama(
    String metodo, [
    Map<String, Object>? dados,
  ]) async {
    try {
      await _canal.invokeMethod<void>(metodo, dados);
    } catch (e, s) {
      Logs().w('[Ligacao] "$metodo" falhou', e, s);
    }
  }
}
