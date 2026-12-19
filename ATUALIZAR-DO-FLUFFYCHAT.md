# Puxar uma versão nova do FluffyChat

O Wave é o FluffyChat com mudanças nossas por cima. Este arquivo diz o que é nosso, para saber o que conferir quando uma versão nova do FluffyChat for trazida.

## Quando puxar

Só quando interessa: correção de segurança, falha que nos atinge (mensagem que não chega, criptografia, perda de dado) ou recurso que alguém da família pediu. Versão nova por ser nova não é motivo. Antes de decidir, ler o `CHANGELOG.md` da versão no repositório deles.

## Como puxar

1. Base atual: tag `v2.11.6` (commit `6bad490`). O nosso trabalho está no ramo `familia`. O remoto `origin` é o FluffyChat, só para buscar; nada é enviado para lá.
2. `git fetch origin --tags`, criar um ramo de teste a partir de `familia` e fazer `git rebase` (ou `merge`) sobre a tag nova.
3. Resolver os conflitos com a lista abaixo.
4. Atualizar neste arquivo a tag e o commit da base.
5. Conferir a versão do Flutter que a versão nova pede (`pubspec.yaml`, `environment`) e trocar a de `C:\ServidorHame\ferramentas\flutter` se for preciso.
6. `flutter pub get`, `flutter gen-l10n`, `flutter analyze` sem nenhum aviso.
7. Fazer o roteiro de teste do fim deste arquivo.
8. Soltar a versão pela receita do `REFAZER-PC-HAME.md` (seção Chat da família).

## O que é nosso

### Arquivos só nossos (não conflitam; conferir se ainda compilam)

| Arquivo | O que faz |
|---|---|
| `lib/config/temas_da_casa.dart` | Temas Hame, Ryuu e personalizado, e o papel de parede (`FundoDoTema`) |
| `lib/config/versao_wave.dart` | `numeroDaVersao`, o número que o atualizador compara |
| `lib/utils/atualizacao.dart` | Atualização pelo próprio app (lê `versao.json`, baixa, confere, instala) |
| `lib/utils/ligacao_propria.dart` | Ligação própria com o servidor para avisar sem Google |
| `lib/config/themes.dart` | Barra de botões do Android transparente (`systemNavigationBarColor`, `systemNavigationBarContrastEnforced: false`) |
| `android/app/src/main/res/values*/styles.xml` | `navigationBarColor` transparente e `enforceNavigationBarContrast` falso |
| `lib/pages/chat_list/chat_list_item.dart` | Prévia vazia quando a última mensagem foi apagada e "ocultar apagadas" está ligado |
| `lib/utils/account_config.dart` | Campo `listWallpaperUrl` (`wave_list_wallpaper_url`): fundo próprio da lista de conversas |
| `lib/pages/settings_style/*` | Botão "Fundo da lista de conversas" (`setListWallpaper`, `deleteListWallpaper`); apagar o fundo da conversa preserva o da lista |
| `windows/runner/flutter_window.cpp` | Bandeja: `WM_CLOSE` esconde a janela, ícone ao lado do relógio abre ou sai, `WM_ENDSESSION` encerra (instalador, desligar) |
| `windows/runner/main.cpp` | Uma janela só: mutex `WaveUmaJanelaSo`; abrir de novo mostra a janela existente |
| `lib/utils/atalho_de_casa.dart` | Atalho de casa: em casa liga direto no servidor pelo endereço local (`HttpOverrides` global) |
| `lib/pages/settings_notifications/avisos_no_celular.dart` | Guia de notificações, bateria e início automático |
| `android/.../LigacaoService.kt`, `LigacaoCanal.kt`, `Instalador.kt` | Serviço em primeiro plano, canal com o Dart, instalador do APK |
| `assets/temas/` | Imagens dos temas |
| `scripts/publica.sh` | Publica a versão em `/srv/servidor/chat-app/app/` |
| `.github/workflows/wave.yml` | Fluxo nosso (os deles foram apagados; se voltarem no merge, apagar de novo) |

### Arquivos deles que mudamos (aqui é que dá conflito)

| Arquivo | Mudança nossa |
|---|---|
| `android/app/build.gradle.kts` | `applicationId = br.com.taylorserver.chat`; `abiFilters` só sem `split-per-abi` |
| `android/app/src/main/AndroidManifest.xml` | Nome Wave; 7 permissões novas; `LigacaoService`, `LigacaoReceiver`, `InstaladorReceiver` |
| `android/.../MainActivity.kt` | Uma linha: `LigacaoCanal.registra(...)` |
| `lib/config/app_config.dart` | `pushNotificationsAppId` e o identificador do canal |
| `lib/config/setting_keys.dart` | Nome Wave, servidor da família como padrão e fixo, texto de boas-vindas, relatório de erro e busca de atualização deles desligados; chaves `wave.*` dos temas, avisos e atualização |
| `lib/main.dart` | Sobe `LigacaoPropria` no lugar do serviço de push deles; liga o `AtalhoDeCasa` logo depois de `AppSettings.init()` |
| `lib/utils/background_push.dart` | Se a ligação própria está ativa, usa ela e abre o guia; não mostra o aviso de "sem Google" |
| `lib/widgets/matrix.dart` | Uma linha: `LigacaoPropria.mudaTela(foreground)` |
| `lib/pages/chat_list/chat_list.dart` | Chama `Atualizacao.confere` no lugar do `UpdateNotifier` deles |
| `lib/pages/chat_list/chat_list_view.dart` | `FundoDoTema` em volta da lista |
| `lib/pages/chat_list/client_chooser_button.dart` | Tirado o item "apoie o FluffyChat" |
| `lib/pages/login/login_view.dart` | Campo "Login" simples; sem "esqueci a senha" (o servidor não manda e-mail) |
| `lib/pages/settings/settings_view.dart` | Item "Procurar atualização" |
| `lib/pages/settings_notifications/settings_notifications_view.dart` | Mostra `AvisosNoCelular` |
| `lib/pages/settings_style/settings_style*.dart` | Escolha dos temas da casa |
| `lib/pages/bootstrap/view_model/bootstrap_view_model.dart` | Senha de segurança: 8 caracteres, qualquer símbolo |
| `lib/l10n/intl_*.arb` (40) | "FluffyChat" virou "Wave" nos textos; `intl_pt_BR.arb` tem a tradução completa nossa |
| `pubspec.yaml` | Dependência `crypto`, pasta `assets/temas/`, número da versão |
| `linux/CMakeLists.txt`, `linux/my_application.cc` | Nome `wave` e identificador |
| `windows/CMakeLists.txt`, `windows/runner/*`, `windows/installer.iss`, `scripts/package-windows.ps1` | Nome `wave`, ícone, instalador de um arquivo só |
| Ícones e logos (`android/.../res/`, `assets/logo/`, `app_icon.ico`) | Marca nossa; no conflito, fica sempre a nossa |

Apagado por nós: `lib/utils/show_update_snackbar.dart` (o atualizador deles). Se a versão nova mexer nele, o conflito se resolve apagando.

### Cuidados que não aparecem como conflito

- **Textos novos deles** chegam em inglês e com "FluffyChat". Rodar de novo a troca do nome nos `.arb` e traduzir as chaves novas em `intl_pt_BR.arb`.
- **O pacote Kotlin continua `chat.fluffy.fluffychat`** de propósito (só o `applicationId` mudou). Se eles moverem o `MainActivity.kt`, os nossos três arquivos Kotlin vão junto para a pasta nova.
- **Push deles**: se mexerem em `background_push.dart` ou no início do app em `main.dart`, conferir que `LigacaoPropria` continua sendo chamada nos mesmos três pontos (início em segundo plano, início com tela, mudança de tela).
- **Subir `numeroDaVersao`** (`versao_wave.dart`) e o `version` do `pubspec.yaml` em toda versão solta; sem isso ninguém recebe a atualização.
- **A chave de assinatura** (`C:\ServidorHame\chaves-wave`) tem de ser a mesma; com outra, o Android recusa instalar por cima.
- **Licença AGPL**: o código que roda na casa precisa estar disponível para quem usa o app.

## Roteiro de teste depois de puxar

No emulador (`pixel9-a16`) com um servidor Tuwunel descartável:

1. Entrar com uma conta de teste; o guia de avisos abre e os dois botões funcionam.
2. Mensagem chega como notificação com o app em segundo plano, fora dos recentes e em repouso (`dumpsys deviceidle force-idle`).
3. Com `versao.json` de número maior, o app oferece a atualização, baixa, confere e instala; depois disso os avisos continuam chegando.
4. Os três temas aplicam e o papel de parede cobre a lista de conversas.
5. Conversa criptografada entre duas contas: enviar texto, foto e áudio.
6. No Windows: instalar por cima da versão anterior e abrir.
