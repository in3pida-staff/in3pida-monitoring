// Firma lo zip di una release di in3pida Form con la chiave privata di in3pida,
// così chi rilascia dal cloud non deve mai avere la chiave: la chiave sta solo nei segreti
// di questa funzione (IF2_SIGNING_KEY, base64 del PEM PKCS8, come nel Portachiavi del Mac).
// Firma = RSA PKCS#1 v1.5 SHA-256, identica a `openssl dgst -sha256 -sign` e a quella che il
// plugin verifica (openssl_verify).
//
// Protezioni:
// 1. accetta solo la chiave di servizio del monitoring (verificata con una lettura riservata);
// 2. firma solo se c'è una richiesta di in3pida AI APPROVATA dall'Admin e in lavorazione (ultime 6 ore);
// 3. al massimo 3 firme ogni 24 ore (registro nel bucket privato "firme-release");
// 4. a ogni firma manda un'email all'Admin.
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.45.4';
import { SMTPClient } from 'https://deno.land/x/denomailer@1.6.0/mod.ts';

const MAX_24H = 3;
const json = (b: unknown, s = 200) => new Response(JSON.stringify(b), { status: s, headers: { 'Content-Type': 'application/json' } });
const hex = (buf: ArrayBuffer) => [...new Uint8Array(buf)].map(b => b.toString(16).padStart(2, '0')).join('');

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ error: 'method' }, 405);

  // 1. solo la chiave di servizio
  const key = req.headers.get('apikey') || (req.headers.get('Authorization') || '').replace(/^Bearer\s+/i, '');
  if (!key) return json({ error: 'non autorizzato' }, 401);
  const db = createClient(Deno.env.get('SUPABASE_URL')!, key, { auth: { persistSession: false } });
  const { error: authErr } = await db.auth.admin.listUsers({ page: 1, perPage: 1 });
  if (authErr) return json({ error: 'non autorizzato' }, 401);

  // 2. ci deve essere una richiesta approvata in lavorazione
  const since6h = new Date(Date.now() - 6 * 3600000).toISOString();
  const { data: ric } = await db.from('mon_richieste').select('id, titolo')
    .eq('approvata', true).eq('stato', 'in_corso').gte('updated_at', since6h)
    .order('updated_at', { ascending: false }).limit(1);
  if (!ric || !ric.length) return json({ error: 'nessuna richiesta approvata in lavorazione' }, 403);

  // 3. limite giornaliero
  const { data: logs } = await db.storage.from('firme-release').list('', { limit: 100, sortBy: { column: 'created_at', order: 'desc' } });
  const recenti = (logs || []).filter(o => o.created_at && Date.now() - new Date(o.created_at).getTime() < 86400000).length;
  if (recenti >= MAX_24H) return json({ error: 'limite di firme giornaliero raggiunto' }, 429);

  const zip = new Uint8Array(await req.arrayBuffer());
  if (zip.length < 1000 || zip[0] !== 0x50 || zip[1] !== 0x4b) return json({ error: 'non è uno zip' }, 400);

  const pem = new TextDecoder().decode(Uint8Array.from(atob(Deno.env.get('IF2_SIGNING_KEY') || ''), c => c.charCodeAt(0)));
  const b64 = pem.replace(/-----[^-]+-----/g, '').replace(/\s+/g, '');
  if (!b64) return json({ error: 'chiave non configurata' }, 500);
  const der = Uint8Array.from(atob(b64), c => c.charCodeAt(0));
  const priv = await crypto.subtle.importKey('pkcs8', der, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign']);
  const sig = new Uint8Array(await crypto.subtle.sign('RSASSA-PKCS1-v1_5', priv, zip));
  let bin = ''; sig.forEach(b => bin += String.fromCharCode(b));
  const sha = hex(await crypto.subtle.digest('SHA-256', zip));
  const versione = (req.headers.get('x-versione') || '').replace(/[^0-9.]/g, '').slice(0, 20);
  const r = ric[0];

  // registro (anche per il limite giornaliero)
  await db.storage.from('firme-release').upload(`${Date.now()}.json`,
    new Blob([JSON.stringify({ quando: new Date().toISOString(), versione, sha256: sha, richiesta: r.id })], { type: 'application/json' }));

  // 4. avviso all'Admin
  try {
    const smtp = new SMTPClient({ connection: {
      hostname: Deno.env.get('SMTP_HOST') || 'smtp.gmail.com', port: Number(Deno.env.get('SMTP_PORT') || 465), tls: true,
      auth: { username: Deno.env.get('SMTP_USER')!, password: Deno.env.get('SMTP_PASS')! } } });
    await smtp.send({
      from: `in3pida AI <${Deno.env.get('SMTP_USER')}>`,
      to: Deno.env.get('NOTIFY_TO') || 'mario@in3pida.it',
      subject: `in3pida AI — firmata la versione ${versione || '(nuova)'}`,
      content: `È stata firmata la versione ${versione || '(nuova)'} del plugin per la richiesta #${r.id} "${r.titolo}".\n\nSe non te l'aspettavi, scrivilo subito in chat: la versione è pubblicata ma nessun sito si aggiorna finché qualcuno non clicca Aggiorna nel monitoring.\n\nImpronta zip (sha256): ${sha}`,
    });
    await smtp.close();
  } catch (_e) { /* la firma resta valida anche se l'email non parte */ }

  return json({ signature: btoa(bin) });
});
