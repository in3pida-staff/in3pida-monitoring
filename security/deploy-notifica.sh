#!/bin/bash
# Mette online la funzione email di in3pida AI sul progetto del MONITORING (e solo quello).
# Le credenziali della casella info@in3pida.com vengono lette dalle impostazioni del BI
# (senza modificarle), passate a Supabase con un file temporaneo leggibile solo da te,
# e il file viene cancellato subito. Nessuna password viene mostrata a schermo.
set -e
REF="yyauvoqjdzrbmebeafit"
BI_ENV="/Users/mariodamore/Desktop/PROGETTI VIBING/in3pida BI/backend-php/.env"
MON="/Users/mariodamore/Desktop/in3pida-form-2/Monitoring"

# il login di Supabase è nel Portachiavi: lo passo al programma senza mostrarlo
if [ -z "$SUPABASE_ACCESS_TOKEN" ]; then
    RAW="$(security find-generic-password -s "Supabase CLI" -a supabase -w 2>/dev/null || true)"
    case "$RAW" in go-keyring-base64:*) RAW="$(printf '%s' "${RAW#go-keyring-base64:}" | base64 -d)";; esac
    [ -n "$RAW" ] || { echo "❌ Login Supabase non trovato: rilancia supabase login"; exit 1; }
    export SUPABASE_ACCESS_TOKEN="$RAW"; unset RAW
fi

TMP="$(mktemp)"; chmod 600 "$TMP"
trap 'rm -f "$TMP"' EXIT
grep -E '^SMTP_(HOST|PORT|USER|PASS)=' "$BI_ENV" > "$TMP"
echo "NOTIFY_TO=mario@in3pida.it" >> "$TMP"
[ "$(grep -c '^SMTP_' "$TMP")" -eq 4 ] || { echo "❌ Impostazioni email del BI non trovate"; exit 1; }

echo "→ Salvo le impostazioni email (protette) nel progetto monitoring…"
supabase secrets set --env-file "$TMP" --project-ref "$REF" >/dev/null
rm -f "$TMP"
echo "✓ Impostazioni salvate"

echo "→ Metto online la funzione…"
cd "$MON"
supabase functions deploy richieste-notifica --project-ref "$REF" --use-api
echo ""
echo "✅ FATTO. Puoi chiudere questa finestra e tornare nella chat."
