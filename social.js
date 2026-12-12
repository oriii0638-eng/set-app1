'use strict';
// חברים ותחרויות: דירוג כללי (אופציונלי), דירוג חברים, בקשות חברות, חסימה ודיווח.
module.exports = function (db, save, send, readBody, userFor, normName, notify) {
  notify = notify || (() => 0);
  db.social = db.social || {}; db.comps = db.comps || {}; db.edges = db.edges || {}; db.blocks = db.blocks || {}; db.reports = db.reports || []; db.gch = db.gch || {};
  const byId = id => Object.values(db.users).find(u => u.id === id);
  const key = (a, b) => [a, b].sort().join(':');
  const int = (v, mx) => Math.max(0, Math.min(mx || 9999, Math.round(Number(v) || 0)));
  function il() {
    const p = {}; new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Jerusalem', year: 'numeric', month: '2-digit', day: '2-digit', weekday: 'short' }).formatToParts(new Date()).forEach(x => { p[x.type] = x.value; });
    const dow = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'].indexOf(p.weekday);
    const dn = Math.round((Date.UTC(+p.year, +p.month - 1, +p.day) - Date.UTC(2020, 0, 1)) / 86400000);
    return { ws: dn - dow, mo: p.year + '-' + p.month };
  }
  function valueOf(kind, s) {
    if (!s || !s.stats) return 0;
    const st = s.stats, c = il();
    if (kind === 'streak') return Date.now() - st.t > 72 * 3600e3 ? 0 : st.streak;
    if (kind === 'week') return st.ws === c.ws ? st.wk : 0;
    if (kind === 'steps') return st.ws === c.ws ? (st.sn || 0) : 0;
    return st.mo === c.mo ? st.moN : 0;
  }
  const nick = u => (db.social[u.id] && db.social[u.id].nick) || u.name;
  /* הדמות והרמה של כל משתתף, להצגה בטבלאות */
  const lvlOf = require('./coins.js').levelOf;
  /* כל התחרויות שבועיות (מתאפסות ביום ראשון). בתחילת כל שבוע, שלושת הראשונים בכל טבלה מקבלים מטבעות */
  const weekNum = require('./coins.js').weekNum, PRIZES = [1000, 300, 100], WEEKLY = ['xp', 'steps'];
  const xpWeek = (id, w) => { const u = byId(id); w = w == null ? weekNum() : w; return u && u.xpw && u.xpw.w === w ? u.xpw.n : 0; };
  /* ערך של שבוע שעבר: מהנתונים הנוכחיים אם עוד לא התעדכנו, או מהעותק ששמרנו כשהתחיל שבוע חדש */
  function lastVal(kind, id, wsLast, wnLast) {
    if (kind === 'xp') return xpWeek(id, wnLast);
    const s = db.social[id] || {}, st = s.stats, l = s.last;
    const f = kind === 'week' ? 'wk' : 'sn';
    if (st && st.ws === wsLast) return st[f] || 0;
    if (l && l.ws === wsLast) return l[f] || 0;
    return 0;
  }
  /* בהפעלה הראשונה לא משלמים על שבוע שעבר (התחרות לא הייתה קיימת אז) */
  if (!db.wkPaid) { const w0 = weekNum() - 1; db.wkPaid = { xp: w0, week: w0, steps: w0 }; }
  function payWeek() {
    const wnLast = weekNum() - 1, wsLast = il().ws - 7; db.wkPaid = db.wkPaid || {};
    let any = false;
    WEEKLY.forEach(kind => {
      if ((db.wkPaid[kind] || 0) >= wnLast) return;
      const rows = rank(Object.keys(db.social).filter(id => db.social[id].join && byId(id)).map(id => ({ id, name: nick(byId(id)), value: lastVal(kind, id, wsLast, wnLast) })).filter(x => x.value > 0));
      rows.filter(x => x.rank <= 3).forEach(x => { const u = byId(x.id), n = PRIZES[x.rank - 1]; u.coins = (u.coins || 0) + n; (u.clog = u.clog || []).push([Date.now(), n, 'week prize ' + kind + ' ' + x.rank]); (u.prizes = u.prizes || []).push({ kind, place: x.rank, coins: n, value: x.value, w: wnLast }); });
      db.wkPaid[kind] = wnLast; any = true;
    });
    if (any) save();
  }
  const look = id => { const u = byId(id) || {}, a = u.av || {}; return { av: { g: a.g | 0, sk: a.sk | 0, sp: a.sp | 0, bg: a.bg | 0, fr: a.fr | 0, x: a.x | 0 }, lvl: u.lvl || lvlOf(u.xp || 0) }; };
  function rank(rows, meId) {
    rows.sort((a, b) => b.value - a.value || a.name.localeCompare(b.name));
    let r = 0, prev = null;
    rows.forEach((x, i) => { if (x.value !== prev) { r = i + 1; prev = x.value; } x.rank = r; });
    return rows;
  }
  const KINDS = { lift: 'המשקל הכבד ביותר', reps: 'הכי הרבה חזרות בסט', volume: 'הנפח הכי גדול', workouts: 'הכי הרבה אימונים' };
  const SC = {};
  function sessOf(uid) {
    const d = db.docs && db.docs['trainees/' + uid]; if (!d || !d.json) return [];
    if (SC[uid] && SC[uid].t === d.t) return SC[uid].s;
    let s = []; try { s = JSON.parse(d.json).sessions || []; } catch (e) {}
    SC[uid] = { t: d.t, s }; return s;
  }
  function compVal(c, uid) {
    const S = sessOf(uid).filter(x => (x.date || 0) >= c.start && (x.date || 0) <= c.end);
    if (c.kind === 'workouts') return S.length;
    let v = 0;
    S.forEach(x => (x.exercises || []).forEach(e => { if (e.name !== c.ex) return; (e.sets || []).forEach(t => { const kg = Number(t.kg) || 0, r = Number(t.reps) || 0; if (r <= 0) return;
      if (c.kind === 'lift') v = Math.max(v, kg); else if (c.kind === 'reps') v = Math.max(v, r); else v += kg * r; }); }));
    return Math.round(v * 10) / 10;
  }
  /* אתגר פתוח של מאמנת: כל משתמש רואה אותו בלשונית התחרות ויכול להצטרף בלחיצה. רק מי שמופיע ב-CHALLENGE_USERS יכול ליצור */
  const CHAL = String(process.env.CHALLENGE_USERS || 'shayleelevy').split(',').concat(process.env.ADMIN_NAME || '').map(x => normName(x)).filter(Boolean);
  const CHAL_LABEL = process.env.CHALLENGE_LABEL || 'האתגר של שילי';
  const canChal = u => !!u && CHAL.includes(u.name);
  function compOut(c, me) {
    const mine = c.owner === me.id, member = c.members.includes(me.id);
    let rows = rank(c.members.filter(id => byId(id)).map(id => ({ id, name: c.pub ? nick(byId(id)) : byId(id).name, value: compVal(c, id) })));
    if (c.pub) {
      const total = rows.length; rows = rows.filter(x => x.rank <= 10 || x.id === me.id).slice(0, 12);
      return { id: c.id, pub: true, label: CHAL_LABEL, title: c.title, kind: c.kind, kindName: KINDS[c.kind], ex: c.ex || '', start: c.start, end: c.end, owner: '', mine, status: member ? 'member' : 'open', total,
        rows: rows.map(x => Object.assign({ rank: x.rank, name: x.name, value: x.value, me: x.id === me.id }, look(x.id))), invited: [] };
    }
    return { id: c.id, title: c.title, kind: c.kind, kindName: KINDS[c.kind], ex: c.ex || '', start: c.start, end: c.end, owner: (byId(c.owner) || {}).name || '', mine, status: member ? 'member' : 'invited',
      rows: rows.map(x => Object.assign({ rank: x.rank, name: x.name, value: x.value, me: x.id === me.id }, look(x.id))), invited: c.invited.filter(id => byId(id)).map(id => byId(id).name) };
  }
  const friendsOf = id => Object.values(db.edges).filter(e => e.st === 'ok' && (e.a === id || e.b === id)).map(e => e.a === id ? e.b : e.a);

  /* חברות אוטומטית דרך קישור הזמנה: שני הצדדים נהיים חברים מיד, אלא אם אחד חסם את השני */
  function befriend(aId, bId) {
    if (!aId || !bId || aId === bId) return false;
    if ((db.blocks[aId] || []).includes(bId) || (db.blocks[bId] || []).includes(aId)) return false;
    const k = key(aId, bId), e = db.edges[k];
    if (e && e.st === 'ok') return 'already';
    db.edges[k] = { a: bId, b: aId, st: 'ok', t: Date.now() }; save();
    const u = byId(aId);
    if (u) notify(bId, { kind: 'friendok', title: 'חבר חדש 💪', body: u.name + ' הצטרף דרך הקישור שלך ועכשיו אתם חברים', url: '/', tab: 'social' });
    return true;
  }
  const handle = async function handle(req, res, url) {
    const p = url.pathname;
    if (!(p.startsWith('/api/social') || p.startsWith('/api/friends') || p === '/api/report')) return false;
    const me = userFor(req); if (!me) { send(res, 401, { error: 'login' }); return true; }
    try {
      if (req.method === 'GET' && p === '/api/social/board') {
        const kind = ['streak', 'week', 'month', 'steps', 'xp'].includes(url.searchParams.get('kind')) ? url.searchParams.get('kind') : 'streak';
        payWeek();
        const val = id => kind === 'xp' ? xpWeek(id) : valueOf(kind, db.social[id]);
        const scope = url.searchParams.get('scope') === 'friends' ? 'friends' : 'all';
        let rows;
        if (scope === 'all') rows = Object.keys(db.social).filter(id => db.social[id].join && byId(id)).map(id => ({ id, name: nick(byId(id)), value: val(id) }));
        else rows = [me.id].concat(friendsOf(me.id)).filter(id => byId(id)).map(id => ({ id, name: id === me.id ? nick(me) : byId(id).name, value: val(id) }));
        if (kind !== 'streak' && kind !== 'month') rows = rows.filter(x => x.value > 0);
        rank(rows);
        const mine = rows.find(x => x.id === me.id);
        send(res, 200, { rows: rows.slice(0, 5).map(x => Object.assign({ rank: x.rank, name: x.name, value: x.value, me: x.id === me.id }, look(x.id))), me: mine ? Object.assign({ rank: mine.rank, value: mine.value }, look(me.id)) : null, total: rows.length }); return true;
      }
      if (req.method === 'GET' && p === '/api/friends') {
        const out = { friends: [], incoming: [], outgoing: [], me: { name: me.name, join: !!(db.social[me.id] && db.social[me.id].join), nick: nick(me), stats: (db.social[me.id] || {}).stats || null } };
        Object.keys(db.edges).forEach(k => {
          const e = db.edges[k]; if (e.a !== me.id && e.b !== me.id) return;
          const oid = e.a === me.id ? e.b : e.a, o = byId(oid); if (!o) return;
          const st = (db.social[oid] || {}).stats;
          if (e.st === 'ok') out.friends.push(Object.assign({ id: k, uid: o.id, name: o.name, streak: valueOf('streak', db.social[oid]), week: valueOf('week', db.social[oid]), steps: valueOf('steps', db.social[oid]), month: valueOf('month', db.social[oid]), has: !!st }, look(o.id)));
          else if (e.a === me.id) out.outgoing.push({ id: k, name: o.name }); else out.incoming.push({ id: k, name: o.name });
        });
        send(res, 200, out); return true;
      }
      if (req.method === 'GET' && p === '/api/social/comps') {
        const L = Object.values(db.comps).filter(c => c.pub ? c.end > Date.now() - 3 * 864e5 : (c.members.includes(me.id) || c.invited.includes(me.id)) && c.end > Date.now() - 14 * 864e5).sort((a, b) => b.created - a.created).map(c => compOut(c, me));
        send(res, 200, { list: L, canChal: canChal(me) }); return true;
      }
      /* אתגרי וי של שילי: אתגר הרגל שכולם רואים במסך האתגרים ומצטרפים אליו בלחיצה */
      const gchLive = g => !g.end || g.end > Date.now();
      if (req.method === 'GET' && p === '/api/social/gch') {
        const L = Object.values(db.gch).filter(gchLive).sort((a, z) => z.created - a.created).map(g => ({ id: g.id, t: g.t, days: g.days, start: g.start, end: g.end, items: g.items || [] }));
        send(res, 200, { list: L, label: CHAL_LABEL, can: canChal(me) }); return true;
      }
      if (req.method !== 'POST') { send(res, 405, { error: 'x' }); return true; }
      const b = await readBody(req);
      if (p === '/api/social/gch/create') {
        if (!canChal(me)) { send(res, 403, { error: 'אין הרשאה ליצור אתגר' }); return true; }
        const t = String(b.t || '').replace(/[<>\u0000-\u001f]/g, '').replace(/\s+/g, ' ').trim().slice(0, 60);
        if (t.length < 2) { send(res, 400, { error: 'כתבי מה האתגר' }); return true; }
        /* משימות באתגר: וי ידני, או מדד שנמדד לבד (צעדים, אימון, שינה, חלבון) */
        const LIM = { steps: [1000, 50000, 500], workout: [1, 3, 1], sleep: [4, 10, 0.5], protein: [20, 300, 5] };
        const items = (Array.isArray(b.items) ? b.items : []).slice(0, 8).map(x => {
          const k = LIM[x && x.k] ? x.k : 'manual', it = { t: String((x && x.t) || '').replace(/[<>\u0000-\u001f]/g, '').replace(/\s+/g, ' ').trim().slice(0, 40), k };
          if (k !== 'manual') { const [lo, hi, st] = LIM[k]; it.n = Math.min(hi, Math.max(lo, Math.round((Number(x.n) || lo) / st) * st)); }
          return it;
        }).filter(x => x.t.length >= 2);
        if (Object.values(db.gch).filter(gchLive).length >= 10) { send(res, 400, { error: 'אפשר עד 10 אתגרים פעילים' }); return true; }
        const days = [0, 1, 7, 14, 30].includes(Number(b.days)) ? Number(b.days) : 7, id = require('crypto').randomBytes(6).toString('hex');
        /* אתגר של יום נגמר בחצות לפי שעון ישראל, השאר אחרי מספר הימים */
        let end = 0;
        if (days) { const now = Date.now(), il0 = new Date(new Date(now).toLocaleString('en-US', { timeZone: 'Asia/Jerusalem' })), midnight = new Date(il0); midnight.setHours(24, 0, 0, 0); end = now - (now % 1000) + (midnight - il0) + (days - 1) * 864e5; }
        db.gch[id] = { id, t, days, items, start: Date.now(), end, owner: me.id, created: Date.now() };
        save(); send(res, 200, { ok: true, id }); return true;
      }
      if (p === '/api/social/gch/del') {
        if (!canChal(me)) { send(res, 403, { error: 'אין הרשאה' }); return true; }
        delete db.gch[String(b.id || '')]; save(); send(res, 200, { ok: true }); return true;
      }
      if (p === '/api/social/me') {
        const s = db.social[me.id] = db.social[me.id] || {};
        if (b.join && !s.join && b.consent !== true) { send(res, 400, { error: 'נדרש אישור השתתפות והצגת שם' }); return true; }
        if (b.join && !s.join) s.consentAt = Date.now();
        s.join = !!b.join;
        let n = String(b.nick == null ? (s.nick || '') : b.nick).replace(/[<>\u0000-\u001f]/g, '').replace(/\s+/g, ' ').trim().slice(0, 20);
        s.nick = n.length >= 2 ? n : '';
        save(); send(res, 200, { ok: true, nick: nick(me) }); return true;
      }
      if (p === '/api/social/stats') {
        const s = db.social[me.id] = db.social[me.id] || {};
        const prev = s.stats, ws = int(b.ws, 99999);
        if (prev && prev.ws !== ws && prev.ws) s.last = { ws: prev.ws, wk: prev.wk || 0, sn: prev.sn || 0 };
        const sn = b.steps !== undefined && b.steps !== null ? int(b.steps, 500000) : (prev && prev.ws === ws ? prev.sn || 0 : 0);
        s.stats = { streak: int(b.streak), best: int(b.best), wk: int(b.wk, 50), ws, mo: String(b.mo || '').slice(0, 7), moN: int(b.moN, 400), sn, t: Date.now() };
        save(); send(res, 200, { ok: true }); return true;
      }
      if (p === '/api/friends/request') {
        const o = db.users[normName(b.username)];
        if (!o || o.id === me.id) { send(res, 404, { error: 'לא נמצא משתמש בשם הזה' }); return true; }
        if ((db.blocks[o.id] || []).includes(me.id) || (db.blocks[me.id] || []).includes(o.id)) { send(res, 404, { error: 'לא נמצא משתמש בשם הזה' }); return true; }
        const k = key(me.id, o.id), e = db.edges[k];
        if (e && e.st === 'ok') { send(res, 200, { ok: true, msg: 'כבר חברים' }); return true; }
        if (e && e.a === o.id) { e.st = 'ok'; save(); notify(o.id, { kind: 'friendok', title: 'חבר חדש 💪', body: me.name + ' אישר את בקשת החברות', url: '/', tab: 'social' }); send(res, 200, { ok: true, msg: 'אתם חברים עכשיו' }); return true; }
        if (!e) { db.edges[k] = { a: me.id, b: o.id, st: 'p', t: Date.now() }; notify(o.id, { kind: 'friend', title: 'בקשת חברות חדשה', body: me.name + ' רוצה להיות חבר שלך בסט', url: '/', tab: 'social' }); }
        save(); send(res, 200, { ok: true, msg: 'הבקשה נשלחה ל' + o.name }); return true;
      }
      if (p === '/api/friends/respond') {
        const e = db.edges[String(b.id || '')];
        if (!e || e.st !== 'p' || e.b !== me.id) { send(res, 404, { error: 'nf' }); return true; }
        if (b.accept) { e.st = 'ok'; notify(e.a, { kind: 'friendok', title: 'חבר חדש 💪', body: me.name + ' אישר את בקשת החברות', url: '/', tab: 'social' }); } else delete db.edges[b.id];
        save(); send(res, 200, { ok: true }); return true;
      }
      if (p === '/api/friends/remove' || p === '/api/friends/block') {
        const k = String(b.id || ''), e = db.edges[k];
        if (!e || (e.a !== me.id && e.b !== me.id)) { send(res, 404, { error: 'nf' }); return true; }
        const oid = e.a === me.id ? e.b : e.a;
        delete db.edges[k];
        if (p.endsWith('block')) { db.blocks[me.id] = db.blocks[me.id] || []; if (!db.blocks[me.id].includes(oid)) db.blocks[me.id].push(oid); }
        save(); send(res, 200, { ok: true }); return true;
      }
      if (p === '/api/social/comp/create') {
        const kind = KINDS[b.kind] ? b.kind : 'lift', ex = String(b.ex || '').slice(0, 60).trim();
        if (kind !== 'workouts' && !ex) { send(res, 400, { error: 'בחר תרגיל לתחרות' }); return true; }
        if (b.pub) {
          if (!canChal(me)) { send(res, 403, { error: 'אין הרשאה ליצור אתגר' }); return true; }
          if (Object.values(db.comps).filter(c => c.pub && c.end > Date.now()).length >= 3) { send(res, 400, { error: 'אפשר עד 3 אתגרים פעילים במקביל' }); return true; }
          const pd = [1, 7, 14, 30].includes(Number(b.days)) ? Number(b.days) : 7, pid = require('crypto').randomBytes(6).toString('hex');
          const pt = String(b.title || '').replace(/[<>\u0000-\u001f]/g, '').trim().slice(0, 40) || (kind === 'workouts' ? 'מי מתאמן הכי הרבה' : ex);
          db.comps[pid] = { id: pid, pub: true, owner: me.id, title: pt, kind, ex: kind === 'workouts' ? '' : ex, start: Date.now(), end: Date.now() + pd * 864e5, members: [], invited: [], created: Date.now() };
          save(); send(res, 200, { ok: true, id: pid }); return true;
        }
        const fr = friendsOf(me.id), uids = (Array.isArray(b.uids) ? b.uids : []).map(String).filter(id => fr.includes(id)).slice(0, 50);
        if (!uids.length) { send(res, 400, { error: 'בחר לפחות חבר אחד להזמין' }); return true; }
        if (Object.values(db.comps).filter(c => c.owner === me.id && c.end > Date.now()).length >= 10) { send(res, 400, { error: 'אפשר עד 10 תחרויות פעילות' }); return true; }
        const days = [1, 7, 14, 30].includes(Number(b.days)) ? Number(b.days) : 7, id = require('crypto').randomBytes(6).toString('hex');
        const title = String(b.title || '').replace(/[<>\u0000-\u001f]/g, '').trim().slice(0, 40) || (kind === 'workouts' ? 'מי מתאמן הכי הרבה' : ex);
        db.comps[id] = { id, owner: me.id, title, kind, ex: kind === 'workouts' ? '' : ex, start: Date.now(), end: Date.now() + days * 864e5, members: [me.id], invited: uids, created: Date.now() };
        uids.forEach(u => notify(u, { kind: 'comp', title: 'הוזמנת לתחרות 🏆', body: me.name + ' מזמין אותך: ' + title, url: '/', tab: 'social' }));
        save(); send(res, 200, { ok: true, id }); return true;
      }
      if (p.startsWith('/api/social/comp/')) {
        const c = db.comps[String(b.id || '')];
        if (!c || !(c.pub || c.members.includes(me.id) || c.invited.includes(me.id))) { send(res, 404, { error: 'התחרות לא נמצאה' }); return true; }
        if (p === '/api/social/comp/join') {
          if (!c.pub || c.end < Date.now()) { send(res, 400, { error: 'האתגר לא פתוח להצטרפות' }); return true; }
          if (!c.members.includes(me.id)) c.members.push(me.id);
          save(); send(res, 200, { ok: true }); return true;
        }
        if (p === '/api/social/comp/respond') {
          if (!c.invited.includes(me.id)) { send(res, 400, { error: 'x' }); return true; }
          c.invited = c.invited.filter(x => x !== me.id); if (b.accept && !c.members.includes(me.id)) c.members.push(me.id);
          save(); send(res, 200, { ok: true }); return true;
        }
        if (p === '/api/social/comp/invite') {
          if (c.owner !== me.id) { send(res, 403, { error: 'רק מי שיצר את התחרות יכול להזמין' }); return true; }
          const fr = friendsOf(me.id);(Array.isArray(b.uids) ? b.uids : []).map(String).forEach(id => { if (fr.includes(id) && !c.members.includes(id) && !c.invited.includes(id)) { c.invited.push(id); notify(id, { kind: 'comp', title: 'הוזמנת לתחרות 🏆', body: me.name + ' מזמין אותך: ' + c.title, url: '/', tab: 'social' }); } });
          save(); send(res, 200, { ok: true }); return true;
        }
        if (p === '/api/social/comp/leave') {
          if (c.owner === me.id || (c.pub && canChal(me))) delete db.comps[c.id]; else c.members = c.members.filter(x => x !== me.id);
          save(); send(res, 200, { ok: true }); return true;
        }
      }
      if (p === '/api/report') {
        db.reports.push({ by: me.name, about: String(b.name || '').slice(0, 40), reason: String(b.reason || '').slice(0, 300), t: Date.now() });
        if (db.reports.length > 500) db.reports.shift();
        save(); send(res, 200, { ok: true }); return true;
      }
      send(res, 404, { error: 'x' }); return true;
    } catch (e) { send(res, 400, { error: 'bad request' }); return true; }
  };
  handle.befriend = befriend;
  return handle;
};
