# Puxar uma versão nova do FluffyChat

O Wave é o FluffyChat com mudanças nossas por cima. Este arquivo diz o que é nosso e como recolocar cada mudança quando uma versão nova do FluffyChat for trazida.

## Quando puxar

Só quando interessa: correção de segurança, falha que nos atinge (mensagem que não chega, criptografia, perda de dado) ou recurso que alguém da família pediu. Versão nova por ser nova não é motivo. Antes de decidir, ler o `CHANGELOG.md` da versão no repositório deles.

## Como puxar

1. Base atual: tag `v2.11.6` (commit `6bad490`). O nosso trabalho está no ramo `familia`. O remoto `origin` é o FluffyChat, só para buscar; nada é enviado para lá. O remoto `wave` é o nosso repositório público.
2. `git fetch origin --tags`, criar um ramo de teste a partir de `familia` e fazer `git rebase` (ou `merge`) sobre a tag nova.
3. Resolver os conflitos com as tabelas abaixo. Em cada arquivo deles que mudamos, a regra é: ficar com a versão nova deles e recolocar só a nossa mudança descrita na tabela.
4. Conferir que nada nosso se perdeu (seção "Conferir depois do merge").
5. Atualizar neste arquivo a tag e o commit da base.
6. Conferir a versão do Flutter que a versão nova pede (`pubspec.yaml`, `environment`) e trocar a de `C:\ServidorHame\ferramentas\flutter` se for preciso. A do Linux fica no `--branch` do `git clone` do Flutter, na receita do Docker, e tem de ser a mesma (hoje `3.47.9`).
7. `flutter pub get`, `flutter gen-l10n`, `flutter analyze` sem nenhum aviso.
8. Fazer o roteiro de teste do fim deste arquivo.
9. Soltar a versão pela receita do `REFAZER-PC-HAME.md` (seção Chat da família).

## O que é nosso

### Arquivos só nossos (não conflitam; conferir se ainda compilam)

| Arquivo | O que faz |
|---|---|
| `lib/config/temas_da_casa.dart` | Temas Hame, Ryuu e personalizado, e o papel de parede da lista (`FundoDoTema`: usa o fundo próprio da lista ou, sem ele, o da conversa) |
| `lib/config/versao_wave.dart` | `numeroDaVersao`, o número que o atualizador compara |
| `lib/utils/atualizacao.dart` | Atualização pelo próprio app (lê `versao.json`, baixa, confere, instala) e o item `ProcurarAtualizacao`; também lê o campo `casa` e passa para o atalho de casa |
| `lib/utils/atalho_de_casa.dart` | Atalho de casa: em casa liga direto no servidor pelo endereço local, com o mesmo nome e certificado (`HttpOverrides` global). Num WebSocket o `dart:io` entrega o endereço com porta 0: o atalho troca por 443/80 (sem isto as ligações não conectam; teste: `WebSocket.connect('wss://chat.taylorserver.com.br/livekit/sfu/rtc')` tem de dar 401, não erro de conexão) |
| `lib/utils/ligacao_propria.dart` | Ligação própria com o servidor para avisar sem Google |
| `lib/pages/settings_notifications/avisos_no_celular.dart` | Guia de notificações, bateria e início automático |
| `android/.../LigacaoService.kt`, `LigacaoCanal.kt`, `Instalador.kt` | Serviço em primeiro plano, canal com o Dart, instalador do APK |
| `assets/temas/` | Imagens dos temas |
| `scripts/publica.sh` | Publica a versão em `/srv/servidor/chat-app/app/` e grava o endereço de casa no `versao.json` |
| `.github/workflows/wave.yml` | Fluxo nosso (os seis deles foram apagados; se voltarem no merge, apagar de novo) |
| `ATUALIZAR-DO-FLUFFYCHAT.md` | Este guia |

### Arquivos deles que mudamos (aqui é que dá conflito)

As mudanças mais novas estão marcadas no código com um comentário `Wave:`. As mais antigas não têm marca: para essas, vale a descrição da tabela e o `git diff v2.11.6 familia -- <arquivo>`, que mostra exatamente o que é nosso.

**Marca, servidor e textos**

| Arquivo | Mudança nossa |
|---|---|
| `lib/config/setting_keys.dart` | Nome `Wave`; servidor `chat.taylorserver.com.br` como padrão e fixo; texto de boas-vindas; relatório de erro e busca de atualização deles desligados; `hideRedactedEvents` com padrão `true`; `website`, `privacyPolicy` e `tos` apontam para o nosso repositório; chaves `wave.*` (`ligacaoPropria`, `atualizacaoAdiada`, `guiaDeAvisosVisto`, `inicioAutomaticoVisto`, `casaDoServidor`) |
| `lib/config/app_config.dart` | `pushNotificationsAppId` e o identificador do canal; `sourceCodeUrl`, `supportUrl` e `newIssueUrl` apontam para o nosso repositório |
| `lib/l10n/intl_*.arb` (40) | "FluffyChat" virou "Wave" nos textos; `intl_pt_BR.arb` tem a tradução completa nossa |
| `lib/pages/login/login_view.dart` | Campo "Login" simples; sem "esqueci a senha" (o servidor não manda e-mail) |
| `lib/pages/bootstrap/view_model/bootstrap_view_model.dart` | Senha de segurança: 8 caracteres, qualquer símbolo |
| `lib/pages/chat_list/client_chooser_button.dart` | Tirado o item "apoie o FluffyChat" |
| `README.md` | Trecho nosso no começo |
| `lib/pages/settings/settings_view.dart`, `lib/pages/intro/intro_page.dart` | Tirado o item "Privacidade", que abria o site do FluffyChat |
| `lib/widgets/layouts/login_scaffold.dart` | Tirados "Site", "Ajuda" e "Privacidade" do rodapé da tela de entrada; fica só "Sobre" |
| `lib/pages/chat/sticker_picker_dialog.dart`, `lib/pages/chat_encryption_settings/chat_encryption_settings_view.dart` | Tirados os botões que abriam tutoriais do FluffyChat (figurinhas e criptografia) |
| `lib/utils/error_reporter.dart` | Tirado o botão "Reportar" da janela de erro (abria um chamado no GitHub deles) e a busca `_searchIssue`; fica "Copiar" |
| `lib/utils/fluffy_share.dart` | Link de convite sem `?client=im.fluffychat` |
| Ícones e logos (`android/.../res/`, `assets/logo/`, `app_icon.ico`; 40 arquivos) | Marca nossa; no conflito, fica sempre a nossa. Dois `drawable/ic_launcher_*.xml` deles foram apagados |

**Avisos sem Google e atualização**

| Arquivo | Mudança nossa |
|---|---|
| `lib/main.dart` | Sobe `LigacaoPropria` no lugar do serviço de push deles; logo depois de `AppSettings.init()`, fora da web, lê `casaDoServidor` e põe `HttpOverrides.global = AtalhoDeCasa()`; na partida em segundo plano, depois de `addObserver(AppStarter)`, confere o estado da tela na hora (senão abrir o app no meio da partida deixava a tela preta); em `startGui`, o carregamento prévio tem limite de 15 s e não impede o `runApp` |
| `lib/utils/background_push.dart` | Se a ligação própria está ativa, usa ela e abre o guia; não mostra o aviso de "sem Google" |
| `lib/widgets/matrix.dart` | Uma linha: `LigacaoPropria.mudaTela(foreground)` |
| `lib/pages/chat_list/chat_list.dart` | Chama `Atualizacao.confere` no lugar do `UpdateNotifier` deles |
| `lib/pages/settings/settings_view.dart` | Item `ProcurarAtualizacao` ("Procurar atualização") na lista das Configurações, e o import de `atualizacao.dart` |
| `lib/utils/matrix_live_kit_calls/matrix_live_kit_call.dart` | Em `getLiveKitServiceUrls`, o caminho do pedido vai sem `/_matrix` (o deles saía duplicado e sempre dava 404; conferir se já corrigiram) e lê primeiro `rtc_transports[].livekit_service_url` da resposta do Tuwunel. Sem isto o botão de ligar depende do well-known, que o app guarda por 3 dias. Se eles passarem a pedir o passe pelo endereço novo do Matrix (`/rtc/livekit/get_token`), ver a seção Ligações do Wave no REFAZER: o serviço de passe pode sair |
| `lib/pages/chat/chat.dart` | Depois de abrir a ligação pelo `action=call`, tira o `action` do endereço. Se ficar, a ligação reabre sozinha quando a tela da conversa é recriada, e num chat direto ela reconecta sem perguntar (nos registros do LiveKit aparece a pessoa entrando de novo segundos depois de sair, às vezes presa até `JOIN_TIMEOUT`, com o som do celular baixo) |
| `lib/utils/push_helper.dart` | Em `_showIncomingCall`, a conferência de "já está tocando" compara pela sala (`extra.roomId`), porque o id de cada aviso é sorteado e o deles nunca batia |
| `lib/pages/settings_notifications/settings_notifications_view.dart` | Mostra `AvisosNoCelular` |
| `android/app/src/main/AndroidManifest.xml` | Nome Wave; 7 permissões novas; `LigacaoService`, `LigacaoReceiver`, `InstaladorReceiver` |
| `android/.../MainActivity.kt` | `LigacaoCanal.registra(...)`; contador `telasAbertas` (em `onCreate`/`onDestroy`) e `reiniciaMotor()`, usados pelo `LigacaoService.onTaskRemoved` para reiniciar o app quando ele é fechado pelos recentes (derruba o processo se o app está sem restrição de bateria, senão troca só o motor) |
| `lib/widgets/mxc_image.dart` | Parâmetro opcional `decodeWidth`, passado como `cacheWidth` ao `Image.memory` |
| `lib/pages/chat/chat_view.dart` | No papel de parede da conversa, passa `decodeWidth` (largura da tela em pixels) ao `MxcImage` |
| `lib/pages/call/call_view_model.dart` | `_encerraAvisosDaSala()` no `dispose`: tira todo aviso de chamada da sala, mesmo quando a ligação falhou antes de conectar |
| `android/app/build.gradle.kts` | `applicationId = br.com.taylorserver.chat`; `abiFilters` só sem `split-per-abi` |

Apagado por nós: `lib/utils/show_update_snackbar.dart` (o atualizador deles). Se a versão nova mexer nele, o conflito se resolve apagando.

**Aparência**

| Arquivo | Mudança nossa |
|---|---|
| `lib/pages/chat_list/chat_list_view.dart` | `FundoDoTema` em volta da lista |
| `lib/pages/chat_list/chat_list_item.dart` | Se a última mensagem foi apagada e "ocultar apagadas" está ligado, a prévia fica vazia e sem risco (import de `setting_keys.dart`; dois trechos no `Text` da prévia) |
| `lib/utils/account_config.dart` | Campo `listWallpaperUrl`, gravado como `wave_list_wallpaper_url`, em quatro pontos: construtor, `fromJson`, `toJson` e `updateApplicationAccountConfig` |
| `lib/pages/settings_style/settings_style.dart` | Escolha dos temas da casa; `setListWallpaper` e `deleteListWallpaper`; `deleteChatWallpaper` preserva o fundo da lista |
| `lib/pages/settings_style/settings_style_view.dart` | Temas da casa; botão "Fundo da lista de conversas" logo depois do botão do fundo da conversa |
| `lib/config/themes.dart` | No `systemOverlayStyle` do `AppBarTheme`: `systemNavigationBarColor: Colors.transparent` e `systemNavigationBarContrastEnforced: false` |
| `android/app/src/main/res/values/styles.xml`, `values-night/styles.xml` | Em cada tema: `android:navigationBarColor` transparente e `android:enforceNavigationBarContrast` falso (com `xmlns:tools` no `<resources>`) |

**Nome, janela e instalador no computador**

| Arquivo | Mudança nossa |
|---|---|
| `windows/runner/flutter_window.cpp` | Bandeja. Três trechos: bloco `namespace` no topo (ícone, menu "Abrir o Wave"/"Sair"); `PoeIcone(GetHandle())` no fim do `OnCreate`; no começo do `MessageHandler`, antes do Flutter, `WM_CLOSE` esconde a janela, a mensagem do ícone abre ou mostra o menu, `WM_ENDSESSION` encerra (instalador, desligar) e `WM_DESTROY` tira o ícone |
| `windows/runner/main.cpp` | Uma janela só: mutex `WaveUmaJanelaSo` no começo do `wWinMain`; abrir de novo manda a mensagem `WaveMostrarJanela` e sai. Título da janela `Wave` |
| `windows/CMakeLists.txt`, `windows/runner/CMakeLists.txt`, `windows/runner/Runner.rc` | Nome `wave`, ícone e dados da versão |
| `windows/installer.iss`, `scripts/package-windows.ps1` | Instalador de um arquivo só, com o nome Wave; fecha o Wave aberto e reabre depois de instalar |
| `linux/CMakeLists.txt`, `linux/my_application.cc` | Nome `wave` e identificador |
| `pubspec.yaml`, `pubspec.lock` | Dependência `crypto`, pasta `assets/temas/`, número da versão. O `pubspec.lock` não se resolve na mão: ficar com o deles e rodar `flutter pub get` |

### Cuidados que não aparecem como conflito

- **Textos novos deles** chegam em inglês e com "FluffyChat". Rodar de novo a troca do nome nos `.arb` e traduzir as chaves novas em `intl_pt_BR.arb`.
- **Links deles que voltam**: toda versão nova pode trazer botão ou item novo que abre página do FluffyChat. Depois do merge, rodar `git grep -n -E "fluffychat\.im|ko-fi|krille" -- lib ':!lib/l10n'` e olhar cada uso. Hoje sobram só constantes sem uso ou fora de alcance em `app_config.dart` e `setting_keys.dart` (tutoriais, lista de servidores, gateway de push deles, que só valeria com Firebase), o caso `support` do `client_chooser_button.dart` (o item do menu foi tirado) e dois comentários.
- **Textos nossos fora dos `.arb`**: atualização, avisos no celular, fundo da lista e menu da bandeja têm o português e o inglês escritos direto no código. Não dependem de `flutter gen-l10n` e não se perdem quando eles mexem nas traduções.
- **O pacote Kotlin continua `chat.fluffy.fluffychat`** de propósito (só o `applicationId` mudou). Se eles moverem o `MainActivity.kt`, os nossos três arquivos Kotlin vão junto para a pasta nova.
- **Push deles**: se mexerem em `background_push.dart` ou no início do app em `main.dart`, conferir que `LigacaoPropria` continua sendo chamada nos mesmos três pontos (início em segundo plano, início com tela, mudança de tela).
- **Rede**: o atalho de casa vale para todo `HttpClient` do `dart:io`. Se eles trocarem a biblioteca de rede no Android por um cliente nativo, o atalho deixa de ser usado sem dar erro: o app funciona, mas volta a depender da internet em casa. Só o teste 8 do roteiro mostra isso.
- **Configuração da conta**: se eles mudarem `ApplicationAccountConfig` (campo novo, outro formato), recolocar `listWallpaperUrl` nos quatro pontos. O objeto é regravado inteiro ao salvar; sem o campo nosso no `toJson`, o fundo da lista some sempre que a pessoa mexe no fundo da conversa.
- **Barra de botões do Android**: se eles passarem a definir o `systemOverlayStyle` em outro lugar, a faixa clara atrás dos botões volta. As duas linhas do `themes.dart` e os itens dos `styles.xml` têm de continuar valendo.
- **Janela do Windows**: `flutter_window.cpp` e `main.cpp` vêm do modelo do Flutter e quase nunca mudam. Se mudarem, o nosso bloco do `MessageHandler` tem de ficar antes da chamada `HandleTopLevelWindowProc`. O `WM_ENDSESSION` não pode sair: sem ele o instalador não consegue fechar o Wave que está na bandeja e a atualização falha.
- **Subir `numeroDaVersao`** (`versao_wave.dart`) e o `version` do `pubspec.yaml` em toda versão solta; sem isso ninguém recebe a atualização.
- **A chave de assinatura** (`C:\ServidorHame\chaves-wave`) tem de ser a mesma; com outra, o Android recusa instalar por cima.
- **Licença AGPL**: o código que roda na casa precisa estar disponível para quem usa o app (remoto `wave`).

## Conferir depois do merge

Antes de compilar, três conferências rápidas dizem se alguma mudança nossa se perdeu:

1. `git diff --name-status <tag nova> HEAD` tem de listar todos os arquivos das tabelas acima. Arquivo das tabelas que não aparece voltou ao original deles.
2. `git grep -n "Wave:" -- lib windows android ':!lib/l10n'` tem de achar marcas em vinte e quatro arquivos: `mxc_image.dart`, `chat_view.dart`, `main.dart`, `call_view_model.dart`, `LigacaoService.kt`, `MainActivity.kt`, `matrix_live_kit_call.dart`, `chat.dart`, `push_helper.dart`, `settings_view.dart`, `intro_page.dart`, `login_scaffold.dart`, `sticker_picker_dialog.dart`, `chat_encryption_settings_view.dart`, `error_reporter.dart`, `themes.dart`, `chat_list_item.dart`, `account_config.dart`, `settings_style.dart`, `settings_style_view.dart`, os dois `styles.xml`, `flutter_window.cpp` e `main.cpp`.
3. `git grep -n "FluffyChat" -- lib/l10n/intl_pt_BR.arb lib/config/setting_keys.dart` não pode achar nada que apareça na tela. É normal achar a linha da licença no topo do `setting_keys.dart` e nomes de chave como `newMessageInFluffyChat`; o que vale é o texto à direita dos dois-pontos.

## Gerar os instaladores

A receita completa está no `REFAZER-PC-HAME.md`. O que já deu errado e vale lembrar:

- **Android**: a janela precisa de `C:\Android\ndk\<versão>`, `C:\Android\cmake\3.22.1\bin` e o NASM no `PATH`. Sem o NDK no `PATH`, o passo do `webcrypto` falha com "Bad state: No element".
- **Um de cada vez**, e o de Linux com a IA local desligada: juntos, travam o WSL por falta de memória.
- **Depois do Android**, encerrar o serviço do Gradle que fica de pé (`java.exe`, uns 3,5 GB). `gradlew --stop` nem sempre derruba; conferir e encerrar pelo número do processo.
- **Linux** compila do último commit (`git archive HEAD`): mudança sem commit não entra.

## Roteiro de teste depois de puxar

No emulador (`pixel9-a16`) com um servidor Tuwunel descartável:

1. Entrar com uma conta de teste; o guia de avisos abre e os dois botões funcionam.
2. Mensagem chega como notificação com o app em segundo plano, fora dos recentes e em repouso (`dumpsys deviceidle force-idle`).
3. Na tela de entrada, o rodapé só tem "Sobre"; nas Configurações não existe "Privacidade". Nenhum botão do app abre página do FluffyChat.
4. Com `versao.json` de número maior, o app oferece a atualização, baixa, confere e instala; depois disso os avisos continuam chegando. "Procurar atualização" aparece nas Configurações.
5. Os três temas aplicam e o papel de parede cobre a lista de conversas.
6. Na tela de estilo, escolher um fundo para a lista: a lista mostra o novo e a conversa mantém o dela. Apagar o da conversa não apaga o da lista, e o contrário também.
7. Conversa criptografada entre duas contas: enviar texto, foto e áudio. Apagar uma mensagem: ela some da conversa e a prévia na lista fica vazia, sem "Redacted by".
8. Atalho de casa: com o endereço do servidor de teste em `casa` no `versao.json`, o app conversa com a saída para a internet bloqueada; com um endereço que não responde, cai para o caminho normal.
9. A barra dos três botões do Android fica transparente, sem faixa clara, na lista e dentro da conversa.

No Windows:

10. Instalar por cima da versão anterior e abrir.
11. Fechar no X: o Wave some da tela e fica o ícone ao lado do relógio. Clique esquerdo abre; clique direito mostra "Abrir o Wave" e "Sair". Abrir pelo atalho de novo mostra a mesma janela, sem segundo processo.
12. Com o Wave na bandeja, a atualização pelo app instala e reabre.
