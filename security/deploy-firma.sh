#!/bin/bash
# Mette online la funzione che firma le release (progetto MONITORING, solo quello).
# La chiave di firma viene presa dal Portachiavi e passata a Supabase con un file
# temporaneo leggibile solo da te, cancellato subito. Nessuna chiave a schermo.
set -e
REF="yyauvoqjdzrbmebeafit"
MON="/Users/mariodamore/Desktop/in3pida-form-2/Monitoring"
if [ -z "$SUPABASE_ACCESS_TOKEN" ]; then
    RAW="$(security find-generic-password -s "Supabase CLI" -a supabase -w 2>/dev/null || true)"
    case "$RAW" in go-keyring-base64:*) RAW="$(printf '%s' "${RAW#go-keyring-base64:}" | base64 -d)";; esac
    [ -n "$RAW" ] || { echo "❌ Login Supabase non trovato"; exit 1; }
    export SUPABASE_ACCESS_TOKEN="$RAW"; unset RAW
fi
TMP="$(mktemp)"; chmod 600 "$TMP"; trap 'rm -f "$TMP"' EXIT
SIG="$(security find-generic-password -s in3pida-form-signing -w)"
[ -n "$SIG" ] || { echo "❌ Chiave di firma non trovata nel Portachiavi"; exit 1; }
printf 'IF2_SIGNING_KEY=%s\n' "$SIG" > "$TMP"; unset SIG
echo "→ Salvo la chiave di firma (protetta) nel progetto monitoring…"
supabase secrets set --env-file "$TMP" --project-ref "$REF" >/dev/null
rm -f "$TMP"
echo "✓ Chiave salvata"
echo "→ Metto online la funzione di firma…"
cd "$MON"
supabase functions deploy firma-release --project-ref "$REF" --use-api --no-verify-jwt
echo ""
echo "✅ FATTO. Puoi chiudere questa finestra e tornare nella chat."
