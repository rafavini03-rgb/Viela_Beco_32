#!/usr/bin/env bash
# Exporta para Windows e Android com os nomes que o Addes Launcher procura.
# Uso: montar.sh <godot> <pasta de saida>. Android precisa de CHAVE (base64) e SENHA no ambiente.
set -euo pipefail
GODOT="$1"; SAIDA="$(realpath -m "$2")"; cd "$(dirname "$0")/../viela--beco-32"
V="$(sed -n 's/^config\/version="\([0-9.]*\)"$/\1/p' project.godot)"
[ -n "$V" ] || { echo "::error::Falta config/version em project.godot"; exit 1; }
IFS=. read -r a b c <<<"$V"; CODIGO=$((10#$a * 10000 + 10#$b * 100 + 10#$c))
sed -i "s/^version\/code=.*/version\/code=$CODIGO/; s/^version\/name=.*/version\/name=\"$V\"/" export_presets.cfg
T="$(mktemp -d)"; trap 'rm -rf "${T:?}"' EXIT
mkdir -p "$SAIDA" "$T/Viela Beco 32"

exportar() {
  "$GODOT" --headless --path . --export-release "$1" "$2" > "$T/log" 2>&1 || { cat "$T/log"; exit 1; }
  [ -s "$2" ] || { cat "$T/log"; echo "::error::O Godot nao gerou $2"; exit 1; }
}
exportar Windows "$T/Viela Beco 32/Viela Beco 32.exe"
(cd "$T" && zip -qr "$SAIDA/Viela-Beco-32-$V-windows.zip" "Viela Beco 32")

[ -n "${CHAVE:-}" ] && [ -n "${SENHA:-}" ] || { echo "::error::Faltam os segredos ANDROID_CHAVE_BASE64 e ANDROID_SENHA"; exit 1; }
printf %s "$CHAVE" | base64 -d > "$T/chave.jks"
export SENHA
mapfile -t nomes < <(keytool -J-Duser.language=en -list -keystore "$T/chave.jks" -storepass:env SENHA 2>/dev/null | sed -n 's/^\([^,]*\), .*PrivateKeyEntry.*/\1/p')
[ "${#nomes[@]}" = 1 ] || { echo "::error::Esperava uma chave no arquivo e achei ${#nomes[@]}. Confira os dois segredos."; exit 1; }
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$T/chave.jks" GODOT_ANDROID_KEYSTORE_RELEASE_USER="${nomes[0]}" GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$SENHA"
# O APK nasce na pasta temporaria, junto do .idsig que nao vai para a Release
exportar Android "$T/jogo.apk"
APK="$SAIDA/Viela-Beco-32-$V.apk"
cp "$T/jogo.apk" "$APK"

BT="$(ls -d "$ANDROID_HOME"/build-tools/* | sort -V | tail -1)"
"$BT/apksigner" verify "$APK"
"$BT/aapt" dump badging "$APK" | grep -F "name='br.com.addes.vielabeco32' versionCode='$CODIGO' versionName='$V'"
if "$BT/apksigner" verify --print-certs "$APK" | grep -qi "CN=Android Debug"; then echo "::error::APK assinado com a chave de depuracao"; exit 1; fi
ls -la "$SAIDA"
