// SPDX-FileCopyrightText: 2026 Wave
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/config/setting_keys.dart';
import 'package:fluffychat/utils/ligacao_propria.dart';
import 'package:material_ui/material_ui.dart';

String _t(BuildContext context, String pt, String en) =>
    Localizations.localeOf(context).languageCode == 'pt' ? pt : en;

/// Mostra o guia uma vez, na primeira entrada.
Future<void> mostraGuiaDeAvisos(BuildContext context) async {
  if (!LigacaoPropria.ativa || AppSettings.guiaDeAvisosVisto.value) return;
  await AppSettings.guiaDeAvisosVisto.setItem(true);
  final estado = await LigacaoPropria.estado();
  if (estado.avisos && estado.bateria && !estado.temInicio) return;
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AvisosNoCelular(guia: true),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(_t(context, 'Pronto', 'Done')),
          ),
        ],
      ),
    ),
  );
}

/// Passo a passo para os avisos chegarem com o app fechado.
class AvisosNoCelular extends StatefulWidget {
  final bool guia;

  const AvisosNoCelular({this.guia = false, super.key});

  @override
  State<AvisosNoCelular> createState() => _AvisosNoCelularState();
}

class _AvisosNoCelularState extends State<AvisosNoCelular> {
  late final AppLifecycleListener _volta;
  EstadoDosAvisos? _estado;

  @override
  void initState() {
    super.initState();
    // Confere de novo quando a pessoa volta dos ajustes do celular.
    _volta = AppLifecycleListener(onResume: _confere);
    _confere();
  }

  @override
  void dispose() {
    _volta.dispose();
    super.dispose();
  }

  Future<void> _confere() async {
    final estado = await LigacaoPropria.estado();
    if (mounted) setState(() => _estado = estado);
  }

  Future<void> _faz(Future<void> Function() acao) async {
    await acao();
    await _confere();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final estado = _estado;
    final ligada = LigacaoPropria.ativa;
    final inicioVisto = AppSettings.inicioAutomaticoVisto.value;
    if (estado == null) return const SizedBox.shrink();
    final faltam = [
      !estado.avisos,
      !estado.bateria,
      estado.temInicio && !inicioVisto,
    ].where((f) => f).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          title: Text(
            _t(
              context,
              'Avisos com o app fechado',
              'Alerts with the app closed',
            ),
            style: TextStyle(
              color: theme.colorScheme.secondary,
              fontWeight: FontWeight.bold,
            ),
          ),
          subtitle: Text(
            !ligada
                ? _t(
                    context,
                    'Desligado: você só vê mensagens novas ao abrir o Wave.',
                    'Off: you only see new messages when you open Wave.',
                  )
                : faltam == 0
                ? _t(
                    context,
                    'Tudo certo neste celular.',
                    'All set on this phone.',
                  )
                : _t(
                    context,
                    'Toque em cada item abaixo para liberar.',
                    'Tap each item below to allow it.',
                  ),
          ),
        ),
        if (!widget.guia)
          SwitchListTile.adaptive(
            value: ligada,
            title: Text(
              _t(
                context,
                'Receber com o app fechado',
                'Receive with the app closed',
              ),
            ),
            subtitle: Text(
              _t(
                context,
                'Direto do nosso servidor, sem Google. Mostra um aviso fixo e gasta um pouco de bateria.',
                'Straight from our server, no Google. Shows a fixed notification and uses a little battery.',
              ),
            ),
            onChanged: (ligar) => _faz(() => LigacaoPropria.muda(ligar)),
          ),
        if (ligada) ...[
          _Passo(
            feito: estado.avisos,
            titulo: _t(context, 'Permitir notificações', 'Allow notifications'),
            texto: _t(
              context,
              'Para as mensagens aparecerem na tela.',
              'So messages can show up on the screen.',
            ),
            onTap: () => _faz(LigacaoPropria.pedeAvisos),
          ),
          _Passo(
            feito: estado.bateria,
            titulo: _t(
              context,
              'Bateria sem restrição',
              'Unrestricted battery',
            ),
            texto: _t(
              context,
              'Toque e escolha Permitir, para o celular não desligar o Wave.',
              'Tap and choose Allow, so the phone does not shut Wave down.',
            ),
            onTap: () => _faz(LigacaoPropria.abreBateria),
          ),
          if (estado.temInicio)
            _Passo(
              feito: inicioVisto,
              titulo: estado.marca == 'samsung'
                  ? _t(
                      context,
                      'Tirar o Wave da suspensão',
                      'Never let Wave sleep',
                    )
                  : _t(context, 'Iniciar automaticamente', 'Autostart'),
              texto: estado.marca == 'samsung'
                  ? _t(
                      context,
                      'Em "Limites de uso em segundo plano", ponha o Wave em "Apps que nunca são suspensos".',
                      'In "Background usage limits", add Wave to "Never sleeping apps".',
                    )
                  : _t(
                      context,
                      'Na lista que abrir, ligue a chave do Wave.',
                      'In the list that opens, turn on the switch for Wave.',
                    ),
              onTap: () => _faz(() async {
                await LigacaoPropria.abreInicio();
                await AppSettings.inicioAutomaticoVisto.setItem(true);
              }),
            ),
          ListTile(
            leading: const Icon(Icons.notifications_active_outlined),
            title: Text(
              _t(context, 'Enviar um aviso de teste', 'Send a test alert'),
            ),
            onTap: () => LigacaoPropria.avisoDeTeste(
              'Wave',
              _t(
                context,
                'Os avisos estão funcionando.',
                'Alerts are working.',
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Passo extends StatelessWidget {
  final bool feito;
  final String titulo;
  final String texto;
  final VoidCallback onTap;

  const _Passo({
    required this.feito,
    required this.titulo,
    required this.texto,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(
        feito ? Icons.check_circle : Icons.error_outline,
        color: feito ? cores.primary : cores.error,
      ),
      title: Text(titulo),
      subtitle: Text(texto),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
