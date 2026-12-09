#!/bin/bash
# Aggiorna la funzione email (link firmati) e mette online quella di approvazione dal telefono.
# Solo progetto MONITORING. Nessuna chiave a schermo.
set -e
REF="yyauvoqjdzrbmebeafit"
if [ -z "$SUPABASE_ACCESS_TOKEN" ]; then
    RAW="$(security find-generic-password -s "Supabase CLI" -a supabase -w 2>/dev/null || true)"
    case "$RAW" in go-keyring-base64:*) RAW="$(printf '%s' "${RAW#go-keyring-base64:}" | base64 -d)";; esac
    [ -n "$RAW" ] || { echo "❌ Login Supabase non trovato"; exit 1; }
    export SUPABASE_ACCESS_TOKEN="$RAW"; unset RAW
fi
cd "/Users/mariodamore/Desktop/in3pida-form-2/Monitoring"
supabase functions deploy richieste-notifica --project-ref "$REF" --use-api
supabase functions deploy richieste-approva --project-ref "$REF" --use-api --no-verify-jwt
echo ""
echo "✅ FATTO. Puoi chiudere questa finestra e tornare nella chat."
