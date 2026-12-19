#!/bin/bash
# Builds the installer package from the repo
set -e
REPO=/home/user/pathofbuilding
PORT=/home/user/dl/portable/x
OUT=/home/user/build/PoB-PTBR
rm -rf "$OUT"; mkdir -p "$OUT/arquivos" "$OUT/scripts"
cd "$REPO"
MOD=$(git diff --name-status cf0ab20 HEAD -- src | grep -v 'src/Export/' | awk '$1=="M"{print $2}' | sed 's#^src/##')
ADD=$(git diff --name-status cf0ab20 HEAD -- src | grep -v 'src/Export/' | awk '$1=="A"{print $2}' | sed 's#^src/##')
for f in $MOD $ADD; do mkdir -p "$OUT/arquivos/$(dirname $f)"; cp "src/$f" "$OUT/arquivos/$f"; done
# Packaged build starts in Portuguese (users can switch back in Options)
sed -i "s/^\tself.language = \"en\"$/\tself.language = \"pt-BR\"\n\tSetLanguage(self.language)/" "$OUT/arquivos/Modules/Main.lua"
grep -q 'self.language = "pt-BR"' "$OUT/arquivos/Modules/Main.lua"
cp /home/user/tools/installer/Instalar.bat "/home/user/tools/installer/Remover traducao.bat" "$OUT/"
for s in instalar desinstalar; do printf '\xef\xbb\xbf' > "$OUT/scripts/$s.ps1"; sed 's/$/\r/' /home/user/tools/installer/$s.ps1 >> "$OUT/scripts/$s.ps1"; done
printf '%s\n' $MOD > /tmp/mod.txt; printf '%s\n' $ADD | grep '^Modules/' > /tmp/add.txt || true
pwsh -NoProfile -File /home/user/tools/installer/meta.ps1 "$PORT" "$OUT/arquivos" /tmp/mod.txt /tmp/add.txt "$OUT/scripts/versao.json"
