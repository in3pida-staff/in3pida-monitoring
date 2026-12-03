// in3pida AI — approva o rifiuta una conversazione dal link firmato dell'email (anche senza login).
// La chiama monitoring.in3pida.it/approva.html con POST dopo il clic su "Sì, approva"
// (i programmi che aprono i link delle email non cliccano: niente approvazioni involontarie).
// Il link vale solo per quella conversazione e quell'azione, e scade (7 giorni).
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.45.4';

const CORS = {
  'Access-Control-Allow-Origin': 'https://monitoring.in3pida.it',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};
const json = (b: unknown, s = 200) => new Response(JSON.stringify(b), { status: s, headers: { ...CORS, 'Content-Type': 'application/json' } });

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS });
  if (req.method !== 'POST') return json({ error: 'method' }, 405);
  const { id, a, e, k } = await req.json().catch(() => ({}));
  const azione = Number(a) === 1 ? 1 : 0;
  if (!id || !e || typeof k !== 'string' || k.length !== 64) return json({ esito: 'link_non_valido' }, 400);
  if (Number(e) * 1000 < Date.now()) return json({ esito: 'scaduto' });

  const hkey = await crypto.subtle.importKey('raw', new TextEncoder().encode(Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!), { name: 'HMAC', hash: 'SHA-256' }, false, ['verify']);
  const sig = new Uint8Array(k.match(/../g)!.map(h => parseInt(h, 16)));
  const ok = await crypto.subtle.verify('HMAC', hkey, sig, new TextEncoder().encode(`${Number(id)}.${azione}.${Number(e)}`));
  if (!ok) return json({ esito: 'link_non_valido' }, 403);

  const db = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!);
  const { data: r } = await db.from('mon_richieste').select('id, titolo, stato, approvata').eq('id', Number(id)).maybeSingle();
  if (!r) return json({ esito: 'non_trovata' });
  if (r.stato === 'annullata') return json({ esito: 'gia_rifiutata', titolo: r.titolo });
  if (azione === 1) {
    if (r.approvata) return json({ esito: 'gia_approvata', titolo: r.titolo });
    await db.from('mon_richieste').update({ approvata: true, approvata_at: new Date().toISOString() }).eq('id', r.id);
    return json({ esito: 'approvata', titolo: r.titolo });
  }
  await db.from('mon_richieste').update({ stato: 'annullata', approvata: false }).eq('id', r.id);
  return json({ esito: 'rifiutata', titolo: r.titolo });
});
