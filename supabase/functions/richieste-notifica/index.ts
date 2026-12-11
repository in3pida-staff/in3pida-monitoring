// in3pida AI — avvisa l'amministratore via email quando una conversazione va approvata.
// La chiama la pagina in3pida AI subito dopo l'invio di una richiesta (con la sessione dell'utente).
// Manda l'email una sola volta per conversazione (notificata_at). I link portano alla pagina di
// approvazione del monitoring, che richiede il login da Admin: l'email da sola non approva niente.
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.45.4';
import { SMTPClient } from 'https://deno.land/x/denomailer@1.6.0/mod.ts';

const CORS = {
  'Access-Control-Allow-Origin': 'https://monitoring.in3pida.it',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};
const json = (b: unknown, s = 200) => new Response(JSON.stringify(b), { status: s, headers: { ...CORS, 'Content-Type': 'application/json' } });
const esc = (s: string) => s.replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]!));

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS });
  if (req.method !== 'POST') return json({ error: 'method' }, 405);

  const url = Deno.env.get('SUPABASE_URL')!;
  const admin = createClient(url, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!);

  // solo utenti dello staff autenticati possono far partire l'avviso
  const jwt = (req.headers.get('Authorization') || '').replace('Bearer ', '');
  const { data: u } = await admin.auth.getUser(jwt);
  const email = u?.user?.email || '';
  if (!email.endsWith('@in3pida.it')) return json({ error: 'non autorizzato' }, 401);

  const { id } = await req.json().catch(() => ({}));
  if (!id) return json({ error: 'id mancante' }, 400);

  const { data: r } = await admin.from('mon_richieste').select('id, titolo, autore_email, autore_nome, stato, approvata, notificata_at, origine').eq('id', id).single();
  if (!r) return json({ error: 'non trovata' }, 404);
  if (r.approvata || r.notificata_at || r.stato === 'annullata') return json({ ok: true, skipped: true });

  const { data: msgs } = await admin.from('mon_richieste_msg').select('autore_nome, autore, testo, created_at')
    .eq('richiesta_id', id).neq('autore', 'claude').order('created_at', { ascending: false }).limit(1);
  const last = msgs?.[0];
  const testo = last?.testo || r.titolo;
  const chi = r.autore_nome || r.autore_email;

  // link firmato (HMAC) per approvare dal telefono senza login: vale solo per questa
  // conversazione e scade dopo 7 giorni. La pagina chiede comunque un clic di conferma.
  const exp = Math.floor(Date.now() / 1000) + 7 * 86400;
  const hkey = await crypto.subtle.importKey('raw', new TextEncoder().encode(Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
  const tok = async (a: number) => [...new Uint8Array(await crypto.subtle.sign('HMAC', hkey, new TextEncoder().encode(`${r.id}.${a}.${exp}`)))].map(b => b.toString(16).padStart(2, '0')).join('');
  const t1 = await tok(1), t0 = await tok(0);
  const base = 'https://monitoring.in3pida.it/approva.html';
  const link = (a: number) => `${base}?id=${r.id}&a=${a}&e=${exp}&k=${a ? t1 : t0}`;
  const staff = r.origine === 'staff';
  const html = `
  <div style="font-family:Arial,sans-serif;max-width:560px;color:#181834">
    <p style="font-size:12px;color:#d82d6b;font-weight:bold;letter-spacing:.08em;text-transform:uppercase;margin:0 0 6px">in3pida AI</p>
    <h2 style="margin:0 0 14px;font-size:20px">${esc(chi)} chiede una modifica${staff ? ' <span style="font-size:13px;color:#7a7a96;font-weight:normal">(richiesta di sviluppo dello staff)</span>' : ''}</h2>
    <div style="background:#f4f4f8;border-left:4px solid #d82d6b;padding:14px 16px;border-radius:6px;font-size:14px;line-height:1.5;white-space:pre-wrap">${esc(testo)}</div>
    <p style="margin:22px 0">
      <a href="${link(1)}" style="background:#d82d6b;color:#fff;text-decoration:none;font-weight:bold;padding:12px 26px;border-radius:6px;display:inline-block">Approva</a>
      &nbsp;
      <a href="${link(0)}" style="background:#fff;color:#4a4a6a;text-decoration:none;font-weight:bold;padding:11px 24px;border-radius:6px;border:1px solid #c8c8d8;display:inline-block">Rifiuta</a>
    </p>
    <p style="font-size:12px;color:#7a7a96">Conversazione #${r.id}. Il link vale solo per questa richiesta e scade dopo 7 giorni.</p>
  </div>`;

  // invio dalla casella info@in3pida.com (Gmail, porta 465 SSL). Credenziali solo nei segreti della funzione.
  try {
    const smtp = new SMTPClient({
      connection: {
        hostname: Deno.env.get('SMTP_HOST') || 'smtp.gmail.com',
        port: Number(Deno.env.get('SMTP_PORT') || 465),
        tls: true,
        auth: { username: Deno.env.get('SMTP_USER')!, password: Deno.env.get('SMTP_PASS')! },
      },
    });
    await smtp.send({
      from: `in3pida AI <${Deno.env.get('SMTP_USER')}>`,
      to: Deno.env.get('NOTIFY_TO') || 'mario@in3pida.it',
      subject: `in3pida AI — ${chi}: ${r.titolo}`.slice(0, 150),
      content: `${chi} chiede: ${testo}\n\nApprova: ${link(1)}\nRifiuta: ${link(0)}`,
      html,
    });
    // richieste di sviluppo dello staff: avviso anche a Nikos, senza i link di approvazione
    const cc = staff ? (Deno.env.get('NOTIFY_STAFF_CC') || 'nikos@in3pida.it') : '';
    if (cc) {
      await smtp.send({
        from: `in3pida AI <${Deno.env.get('SMTP_USER')}>`,
        to: cc,
        subject: `in3pida AI — richiesta di sviluppo dello staff: ${r.titolo}`.slice(0, 150),
        content: `${chi} chiede: ${testo}\n\nLa trovi in in3pida AI → Richieste di sviluppo dello staff: https://monitoring.in3pida.it`,
        html: `<div style="font-family:Arial,sans-serif;max-width:560px;color:#181834">
          <p style="font-size:12px;color:#d82d6b;font-weight:bold;letter-spacing:.08em;text-transform:uppercase;margin:0 0 6px">in3pida AI</p>
          <h2 style="margin:0 0 14px;font-size:20px">${esc(chi)} chiede una modifica</h2>
          <div style="background:#f4f4f8;border-left:4px solid #d82d6b;padding:14px 16px;border-radius:6px;font-size:14px;line-height:1.5;white-space:pre-wrap">${esc(testo)}</div>
          <p style="margin:22px 0"><a href="https://monitoring.in3pida.it" style="background:#d82d6b;color:#fff;text-decoration:none;font-weight:bold;padding:12px 26px;border-radius:6px;display:inline-block">Apri in3pida AI</a></p>
          <p style="font-size:12px;color:#7a7a96">Sezione "Richieste di sviluppo dello staff". Conversazione #${r.id}.</p>
        </div>`,
      });
    }
    await smtp.close();
  } catch (_e) {
    // niente dettagli nella risposta: potrebbero contenere informazioni sul server di posta
    return json({ error: 'email' }, 502);
  }

  await admin.from('mon_richieste').update({ notificata_at: new Date().toISOString() }).eq('id', id);
  return json({ ok: true });
});
