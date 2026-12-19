#!/bin/bash
# Publica a versão nova do Wave para a atualização automática dos apps.
# Copia os instaladores de wave-apps para a pasta servida em
# https://chat.taylorserver.com.br/app/ e escreve o versao.json por último,
# para ninguém baixar arquivo pela metade.
#
# Uso, no Debian do PC Hame, como hame:
#   bash /mnt/c/ServidorHame/chat-familia/scripts/publica.sh "O que mudou, em uma frase"
#
# Antes: subir numeroDaVersao (lib/config/versao_wave.dart) e o número depois
# do + em pubspec.yaml, e gerar os três apps.
set -euo pipefail
aqui=$(cd "$(dirname "$0")/.." && pwd)
origem=${WAVE_APPS:-/mnt/c/ServidorHame/wave-apps}
destino=${WAVE_DESTINO:-/srv/servidor/chat-app/app}
notas=${1:-}
# endereço do servidor na rede de casa, para o atalho de casa do app (utils/atalho_de_casa.dart)
casa=${WAVE_CASA:-$(hostname -I | tr ' ' '\n' | grep -m1 '^192\.168\.'):8448}
numero=$(sed -n 's/^const numeroDaVersao = \([0-9]*\);.*/\1/p' "$aqui/lib/config/versao_wave.dart")
nome=$(sed -n 's/^version: \(.*\)+.*/\1/p' "$aqui/pubspec.yaml" | tr -d '\r')
[ -n "$numero" ] || { echo "não achei numeroDaVersao"; exit 1; }

# chave no versao.json = arquivo em wave-apps
declare -A arquivos=(
  [android-arm64-v8a]=Wave-android.apk
  [android-armeabi-v7a]=Wave-android-celular-antigo.apk
  [windows]=Wave-windows-setup.exe
  [linux]=Wave-linux.tar.gz
)
json=""
for chave in "${!arquivos[@]}"; do
  arq=${arquivos[$chave]}
  [ -f "$origem/$arq" ] || { echo "falta $origem/$arq"; exit 1; }
  publicado="v$numero-$arq"
  cp "$origem/$arq" "$destino/.$publicado.parte"
  mv "$destino/.$publicado.parte" "$destino/$publicado"
  chmod 644 "$destino/$publicado"
  soma=$(sha256sum "$destino/$publicado" | cut -d' ' -f1)
  tamanho=$(stat -c %s "$destino/$publicado")
  json+="${json:+,}\"$chave\":{\"nome\":\"$publicado\",\"sha256\":\"$soma\",\"tamanho\":$tamanho}"
done
python3 - "$destino/versao.json" "$numero" "$nome" "$notas" "{$json}" "$casa" <<'PY'
import json, os, sys
caminho, numero, nome, notas, arquivos, casa = sys.argv[1:]
dados = {"numero": int(numero), "nome": nome, "notas": notas, "casa": [casa], "arquivos": json.loads(arquivos)}
with open(caminho + ".parte", "w", encoding="utf-8") as f:
    json.dump(dados, f, ensure_ascii=False, indent=1)
os.replace(caminho + ".parte", caminho)
PY
chmod 644 "$destino/versao.json"
# Tira os instaladores das versões anteriores.
find "$destino" -maxdepth 1 -type f -name 'v*-*' ! -name "v$numero-*" -delete
echo "publicada a versão $numero ($nome):"; ls -la "$destino"
