// Firma lo zip di una release di in3pida Form con la chiave privata di in3pida,
// così chi rilascia dal cloud non deve mai avere la chiave: la chiave sta solo nei segreti
// di questa funzione (IF2_SIGNING_KEY, base64 del PEM PKCS8, come nel Portachiavi del Mac).
// Accetta solo chiamate con la chiave di servizio del monitoring (verificata con una lettura
// che solo quella chiave può fare). Firma = RSA PKCS#1 v1.5 SHA-256, identica a
// `openssl dgst -sha256 -sign` e a quella che il plugin verifica (openssl_verify).
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.45.4';

const json = (b: unknown, s = 200) => new Response(JSON.stringify(b), { status: s, headers: { 'Content-Type': 'application/json' } });

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ error: 'method' }, 405);

  const key = req.headers.get('apikey') || (req.headers.get('Authorization') || '').replace(/^Bearer\s+/i, '');
  if (!key) return json({ error: 'non autorizzato' }, 401);
  const probe = createClient(Deno.env.get('SUPABASE_URL')!, key, { auth: { persistSession: false } });
  const { error: authErr } = await probe.auth.admin.listUsers({ page: 1, perPage: 1 });
  if (authErr) return json({ error: 'non autorizzato' }, 401);

  const zip = new Uint8Array(await req.arrayBuffer());
  if (zip.length < 1000 || zip[0] !== 0x50 || zip[1] !== 0x4b) return json({ error: 'non è uno zip' }, 400);

  const pem = new TextDecoder().decode(Uint8Array.from(atob(Deno.env.get('IF2_SIGNING_KEY') || ''), c => c.charCodeAt(0)));
  const b64 = pem.replace(/-----[^-]+-----/g, '').replace(/\s+/g, '');
  if (!b64) return json({ error: 'chiave non configurata' }, 500);
  const der = Uint8Array.from(atob(b64), c => c.charCodeAt(0));
  const priv = await crypto.subtle.importKey('pkcs8', der, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign']);
  const sig = new Uint8Array(await crypto.subtle.sign('RSASSA-PKCS1-v1_5', priv, zip));
  let bin = ''; sig.forEach(b => bin += String.fromCharCode(b));
  return json({ signature: btoa(bin) });
});
