import { addDays, ds, fmtT, LABEL, mins, overlap, pad, pd, today } from './dateTime';

export function downloadCsvFile(filename, data) {
  const blob = new Blob([data], { type: 'text/csv;charset=utf-8' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = filename;
  document.body.appendChild(a);
  a.click();
  a.remove();
  URL.revokeObjectURL(url);
}

export function splitCsv(text) {
  const rows = [];
  let row = [], cur = '', q = false;
  text = text.replace(/^\uFEFF/, '');
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (q) {
      if (c === '"') {
        if (text[i + 1] === '"') { cur += '"'; i++; }
        else q = false;
      } else cur += c;
    } else if (c === '"') q = true;
    else if (c === ',' || c === ';' || c === '\t') { row.push(cur); cur = ''; }
    else if (c === '\n') { row.push(cur); rows.push(row); row = []; cur = ''; }
    else if (c !== '\r') cur += c;
  }
  if (cur !== '' || row.length) { row.push(cur); rows.push(row); }
  return rows;
}

export function parseCsvDate(s) {
  s = String(s || '').trim();
  let m, y, mo, d;
  if ((m = s.match(/^(\d{4})[-\/.](\d{1,2})[-\/.](\d{1,2})$/))) [y, mo, d] = [+m[1], +m[2], +m[3]];
  else if ((m = s.match(/^(\d{1,2})[-\/.](\d{1,2})[-\/.](\d{4})$/))) [y, mo, d] = [+m[3], +m[2], +m[1]];
  else return null;
  const t = new Date(y, mo - 1, d);
  return t.getMonth() === mo - 1 && t.getDate() === d ? ds(t) : null;
}

export function parseCsvTime(s) {
  const m = String(s || '').trim().toLowerCase().match(/^(\d{1,2})(?:[:.](\d{2}))?(?::\d{2})?\s*(am|pm)?$/);
  if (!m) return null;
  let hh = +m[1];
  const mm = +(m[2] || 0);
  if (m[3]) {
    if (hh < 1 || hh > 12) return null;
    if (m[3] === 'pm' && hh < 12) hh += 12;
    if (m[3] === 'am' && hh === 12) hh = 0;
  }
  if (hh > 24 || mm > 59 || (hh === 24 && mm)) return null;
  return `${pad(hh)}:${pad(mm)}`;
}

export function parseScheduleCsv(text, rooms, itemsOn) {
  const raw = splitCsv(text).filter((r) => r.some((x) => x.trim() !== ''));
  if (raw.length < 2) return { fatal: 'The file needs a header row and at least one schedule row.' };
  const AL = {
    date: ['date', 'day'],
    start: ['start', 'start time', 'from', 'start_time'],
    end: ['end', 'end time', 'to', 'until', 'end_time'],
    time: ['time', 'slot', 'timing'],
    room: ['room', 'room name', 'venue'],
    type: ['type', 'status', 'kind'],
    title: ['title', 'reason', 'purpose', 'event', 'description'],
    dept: ['department', 'dept'],
    people: ['people', 'no of people', 'number of people', 'attendees', 'pax', 'persons'],
  };
  const hd = raw[0].map((x) => x.trim().toLowerCase());
  const col = {};
  for (const k in AL) col[k] = hd.findIndex((x) => AL[k].includes(x));
  if (col.date < 0 || col.room < 0 || (col.time < 0 && (col.start < 0 || col.end < 0))) {
    return { fatal: 'The header row must have date, room, and either start and end or a time column.' };
  }

  const taken = [], rows = [];
  raw.slice(1).forEach((r, i) => {
    const g = (k) => (col[k] >= 0 ? String(r[col[k]] || '').trim() : '');
    const o = {
      line: i + 2,
      raw: { date: g('date'), room: g('room') },
      title: g('title').slice(0, 120),
      dept: g('dept').slice(0, 60),
      people: parseInt(g('people'), 10) || 0,
    };
    o.date = parseCsvDate(g('date'));
    let a = g('start'), b = g('end');
    if ((!a || !b) && g('time')) {
      const p = g('time').split(/\s*(?:-|–|to)\s*/i);
      a = p[0];
      b = p[1];
    }
    o.start = parseCsvTime(a);
    o.end = parseCsvTime(b);
    const rn = g('room').toLowerCase();
    const room = rn === 'all' || rn === 'all rooms' ? { id: 'all' } : rooms.find((x) => String(x.name).trim().toLowerCase() === rn);
    o.room = room ? room.id : null;
    const t = g('type').toLowerCase();
    o.kind = !t || /^res/.test(t) ? 'reserved' : /^bl/.test(t) ? 'blocked' : /^(book|approved|confirm)/.test(t) ? 'booking' : null;
    if (!o.date) o.err = 'Date not understood';
    else if (!o.start || !o.end) o.err = 'Time not understood';
    else if (mins(o.end) <= mins(o.start)) o.err = 'End is not after start';
    else if (!o.room) o.err = 'No room with this name';
    else if (!o.kind) o.err = 'Type must be reserved, blocked or booked';
    else {
      const s = mins(o.start), e = mins(o.end);
      if (taken.some((x) => x.date === o.date && (x.room === o.room || x.room === 'all' || o.room === 'all') && overlap(s, e, mins(x.start), mins(x.end)))) {
        o.err = 'Clashes with an earlier row in this file';
      } else {
        const hit = itemsOn(o.date).find((x) => (x.room === o.room || x.room === 'all' || o.room === 'all') && overlap(s, e, mins(x.start), mins(x.end)));
        if (hit) o.warn = `Clashes with ${(LABEL[hit.state] || hit.state).toLowerCase()} ${fmtT(hit.start)}`;
        taken.push(o);
      }
    }
    rows.push(o);
  });
  return { rows };
}

export const normRole = (t) => {
  t = String(t || '').trim().toLowerCase();
  if (!t || /^(co|member|user)/.test(t)) return 'coordinator';
  if (/^(head|hod|dep)/.test(t)) return 'head';
  if (/^adm/.test(t)) return 'admin';
  return null;
};

export function parseRosterCsv(text) {
  const raw = splitCsv(text).filter((r) => r.some((x) => x.trim() !== ''));
  if (raw.length < 2) return { fatal: 'The file needs a header row and at least one person.' };
  const AL = {
    its: ['its', 'its no', 'its number', 'its id', 'ejamaat', 'user name', 'username'],
    name: ['name', 'full name', 'coordinator', 'co-ordinator', 'coordinator name'],
    dept: ['department', 'dept'],
    role: ['role', 'access', 'type'],
  };
  const hd = raw[0].map((x) => x.trim().toLowerCase());
  const col = {};
  for (const k in AL) col[k] = hd.findIndex((x) => AL[k].includes(x));
  if (col.its < 0 || col.name < 0) return { fatal: 'The header row must have its and name columns.' };
  const seen = new Set(), rows = [];
  raw.slice(1).forEach((r, i) => {
    const g = (k) => (col[k] >= 0 ? String(r[col[k]] || '').trim() : '');
    const o = { line: i + 2, its: g('its').replace(/\s/g, ''), name: g('name').slice(0, 80), dept: g('dept').slice(0, 60), role: normRole(g('role')) };
    if (!/^\d{8}$/.test(o.its)) o.err = 'ITS must be 8 digits';
    else if (!o.name) o.err = 'Name is missing';
    else if (!o.role) o.err = 'Role must be coordinator, head or admin';
    else if (seen.has(o.its)) o.err = 'ITS repeated in this file';
    else seen.add(o.its);
    rows.push(o);
  });
  return { rows };
}

export function buildScheduleTemplateCsv(activeRooms, depts) {
  const rm = activeRooms.map((r) => r.name);
  const a = rm[0] || 'Room A', b = rm[1] || a, c = rm[2] || a;
  let d = today();
  do { d = addDays(d, 1); } while (pd(d).getDay() !== 1);
  const dep = depts[0] || '';
  return [
    'date,start,end,room,type,title,department,people',
    `${d},09:00,11:00,"${a}",reserved,Weekly staff meeting,${dep},12`,
    `${addDays(d, 1)},14:00,16:00,"${b}",blocked,Maintenance,,`,
    `${addDays(d, 2)},10:00,12:00,"${c}",booked,Training session,${dep},20`,
    `${addDays(d, 3)},09:00,21:00,all,blocked,Closed for event,,`,
  ].join('\r\n') + '\r\n';
}

export function buildRosterTemplateCsv(roster) {
  const list = roster.length ? roster : [{ id: '00000000', name: 'Sample Admin', dept: '', role: 'admin' }];
  const q = (v) => `"${String(v || '').replace(/"/g, '""')}"`;
  return 'its,name,department,role\r\n' + list.map((r) => [r.id, q(r.name), q(r.dept), r.role || 'coordinator'].join(',')).join('\r\n') + '\r\n';
}

export function buildBookingsExportCsv(entries, csvItems, roomName, nameOf) {
  const q = (v) => `"${String(v == null ? '' : v).replace(/"/g, '""')}"`;
  const rows = [['date', 'start', 'end', 'room', 'type', 'status', 'title', 'department', 'people', 'requested_by']];
  const sorted = [...entries].sort((a, b) => a.date.localeCompare(b.date) || mins(a.start) - mins(b.start));
  for (const e of sorted) {
    rows.push([e.date, e.start, e.end, roomName(e.room), e.kind, e.status, e.reason || e.title, e.dept, e.people, nameOf(e.by)]);
  }
  for (const i of csvItems) {
    rows.push([i.date, i.start, i.end, roomName(i.room), i.kind, 'schedule', i.title, i.dept, i.people, '']);
  }
  return rows.map((r) => r.map(q).join(',')).join('\r\n');
}
