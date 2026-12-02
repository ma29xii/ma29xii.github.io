#!/usr/bin/env bash
# Bricht ab, wenn ein Rollen-Hex (Strain, Sleep, Recovery-Ampel, alter Strain-Ton) außerhalb der Erlaubnisliste fest eingebaut ist.
# Aufruf aus forma-ios: bash scripts/check-farben.sh
set -euo pipefail
cd "$(dirname "$0")/.."

pattern='0x(66BEF0|0093E7|8E8CFF|16EC06|FFDE00|FF0026)\b'

hits=$(grep -rniE --include='*.swift' "$pattern" Forma Shared HealthWidgets \
  | grep -vE '^(Forma/Design/Theme[^/]*\.swift|Forma/Design/ThemeColors\.swift|Forma/Design/AppTheme\.swift|Forma/Design/ColorRoles\.swift|Shared/WidgetPalette\.swift):' \
  || true)

if [ -n "$hits" ]; then
  echo "Fest eingebaute Rollenfarben außerhalb der Erlaubnisliste (stattdessen ColorRoles / WidgetPalette nutzen):"
  echo "$hits"
  exit 1
fi
echo "Farbenprüfung ok"
