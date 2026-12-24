import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { AdminView } from './components/AdminView';
import { ApprovalsView } from './components/ApprovalsView';
import { BookingModal } from './components/BookingModal';
import { DetailModal } from './components/DetailModal';
import { GateView } from './components/GateView';
import { HeaderBanner, SectionTabs } from './components/HeaderBanner';
import { RequestsView } from './components/RequestsView';
import { ScheduleView } from './components/ScheduleView';
import { apiRequest, DEFAULT_API_URL, TOKEN_KEY, URL_KEY } from './services/api';
import { ACTIVE, addDays, mins, overlap, pd, today } from './utils/dateTime';

export function App() {
  const [apiUrl, setApiUrl] = useState(() => localStorage.getItem(URL_KEY) || DEFAULT_API_URL);
  const [token, setToken] = useState(() => localStorage.getItem(TOKEN_KEY) || null);
  const [meUser, setMeUser] = useState(null);
  const [date, setDate] = useState(today());
  const [tab, setTab] = useState(() => {
    const h = window.location.hash.slice(1);
    return ['schedule', 'requests', 'approvals', 'admin'].includes(h) ? h : 'schedule';
  });

  const [rooms, setRooms] = useState([]);
  const [config, setConfig] = useState({ slots: [], depts: [] });
  const [entries, setEntries] = useState([]);
  const [blocks, setBlocks] = useState([]);
  const [schedules, setSchedules] = useState([]);
  const [roster, setRoster] = useState([]);
  const [got, setGot] = useState(false);
  const [slow, setSlow] = useState(false);

  const [bookDraft, setBookDraft] = useState(null);
  const [detailId, setDetailId] = useState(null);
  const [toastMsg, setToastMsg] = useState('');
  const toastTimer = useRef(0);

  const cutoff = useMemo(() => addDays(today(), -90), []);

  const toast = useCallback((msg) => {
    setToastMsg(msg);
    clearTimeout(toastTimer.current);
    toastTimer.current = setTimeout(() => setToastMsg(''), 4200);
  }, []);

  const callApi = useCallback(
    (method, path, body, overrideToken) =>
      apiRequest(apiUrl, overrideToken !== undefined ? overrideToken : token, method, path, body),
    [apiUrl, token]
  );

  const signOut = useCallback(
    async (skipApi = false) => {
      if (!skipApi && token) {
        try {
          await apiRequest(apiUrl, token, 'POST', '/api/auth/logout');
        } catch {}
      }
      localStorage.removeItem(TOKEN_KEY);
      setToken(null);
      setMeUser(null);
      setTab('schedule');
    },
    [apiUrl, token]
  );

  const refreshState = useCallback(
    async (silent = false, activeToken = token) => {
      if (!activeToken) return;
      try {
        const data = await apiRequest(apiUrl, activeToken, 'GET', '/api/state');
        setRooms(data.rooms || []);
        setConfig(data.config || { slots: [], depts: [] });
        setEntries(data.entries || []);
        setBlocks(data.blocks || []);
        setSchedules(data.schedules || []);
        setRoster(data.roster || []);
        setGot(true);
        setSlow(false);
      } catch (e) {
        if (e.status === 401) {
          await signOut(true);
          return;
        }
        if (!silent) setSlow(true);
      }
    },
    [apiUrl, token, signOut]
  );

  // Boot session check
  useEffect(() => {
    if (!token) return;
    let cancelled = false;
    (async () => {
      try {
        const me = await apiRequest(apiUrl, token, 'GET', '/api/auth/me');
        if (cancelled) return;
        setMeUser(me);
        await refreshState(false, token);
      } catch {
        if (!cancelled) {
          localStorage.removeItem(TOKEN_KEY);
          setToken(null);
          setMeUser(null);
        }
      }
    })();
    return () => {
      cancelled = true;
    };
  }, [apiUrl, token]);

  // Background polling
  useEffect(() => {
    if (!token || !meUser) return undefined;
    const id = setInterval(() => refreshState(true), 8000);
    return () => clearInterval(id);
  }, [token, meUser, refreshState]);

  // Sync user's latest role/dept from roster
  useEffect(() => {
    if (!meUser || !roster.length) return;
    const hit = roster.find((r) => r.id === meUser.its);
    if (hit && (hit.name !== meUser.name || hit.dept !== meUser.dept || hit.role !== meUser.role)) {
      setMeUser((prev) => (prev ? { ...prev, name: hit.name, dept: hit.dept, role: hit.role } : prev));
    }
  }, [roster, meUser]);

  // Hash navigation
  useEffect(() => {
    const onHash = () => {
      const h = window.location.hash.slice(1);
      if (['schedule', 'requests', 'approvals', 'admin'].includes(h)) setTab(h);
    };
    window.addEventListener('hashchange', onHash);
    return () => window.removeEventListener('hashchange', onHash);
  }, []);

  const isAdmin = !!(meUser && meUser.role === 'admin');
  const isHead = !!(meUser && meUser.role === 'head' && meUser.dept);
  const isMoiz = !!(
    meUser &&
    (String(meUser.name || '').trim().toLowerCase() === 'moiz ghadiali' || meUser.its === '20270202')
  );
  const moizExists = useMemo(
    () => roster.some((r) => String(r.name || '').trim().toLowerCase() === 'moiz ghadiali' || r.id === '20270202'),
    [roster]
  );

  const sortedRooms = useMemo(
    () => [...rooms].sort((a, b) => (a.order || 0) - (b.order || 0) || String(a.name).localeCompare(String(b.name))),
    [rooms]
  );
  const activeRooms = useMemo(() => sortedRooms.filter((r) => r.active !== false), [sortedRooms]);
  const slots = useMemo(
    () => [...(config.slots || [])].filter((s) => s && s.start && s.end).sort((a, b) => mins(a.start) - mins(b.start)),
    [config]
  );
  const depts = useMemo(
    () => [...new Set([...(config.depts || []), ...roster.map((r) => r.dept).filter(Boolean)])],
    [config, roster]
  );

  const headsOf = useCallback((d) => roster.filter((r) => r.role === 'head' && r.dept === d), [roster]);
  const roomName = useCallback(
    (id) => (id === 'all' ? 'All rooms' : (rooms.find((r) => r.id === id) || {}).name || 'Removed room'),
    [rooms]
  );
  const nameOf = useCallback(
    (id) => {
      if (!id) return 'Someone';
      if (meUser && id === meUser.its) return 'You';
      const r = roster.find((x) => x.id === id);
      return (r && r.name) || id;
    },
    [meUser, roster]
  );
  const canUseRoom = useCallback(
    (r) => !r.onlyDept || isAdmin || !!(meUser && meUser.dept === r.onlyDept),
    [isAdmin, meUser]
  );

  const csvItems = useCallback(
    (d) => {
      const out = [];
      for (const s of schedules) {
        (s.rows || []).forEach((r, i) => {
          if (!d || r.date === d) {
            out.push({
              ...r,
              id: `csv:${s.id}:${i}`,
              src: 'csv',
              sched: s.id,
              idx: i,
              schedName: s.name,
              by: s.by,
              at: s.at,
              status: 'approved',
              state: r.kind === 'booking' ? 'approved' : r.kind,
            });
          }
        });
      }
      return out;
    },
    [schedules]
  );

  const itemsOn = useCallback(
    (d) =>
      entries
        .filter((e) => e.date === d && (e.kind === 'booking' ? ACTIVE.includes(e.status) : true))
        .map((e) => ({ ...e, src: 'entry', state: e.kind === 'booking' ? e.status : e.kind }))
        .concat(csvItems(d)),
    [entries, csvItems]
  );

  const dayBlock = useCallback(
    (d, roomId, s, e) => {
      const dow = pd(d).getDay();
      return (
        blocks.find((b) => {
          if (b.room !== 'all' && b.room !== roomId) return false;
          if (b.mode === 'weekday' ? Number(b.dow) !== dow : b.date !== d) return false;
          if (!b.start || !b.end) return true;
          return s !== undefined && e !== undefined && overlap(s, e, mins(b.start), mins(b.end));
        }) || null
      );
    },
    [blocks]
  );

  const isWholeDayBlocked = useCallback(
    (d) => activeRooms.length > 0 && activeRooms.every((r) => dayBlock(d, r.id) !== null),
    [activeRooms, dayBlock]
  );

  const canAct = useCallback(
    (e) => {
      if (e.kind !== 'booking') return false;
      if (e.status === 'pending_admin' && isAdmin) return true;
      if (e.status === 'pending_head') {
        if (moizExists) return isMoiz;
        return (isHead && meUser.dept === e.dept) || (isAdmin && headsOf(e.dept).length === 0);
      }
      return false;
    },
    [isAdmin, isHead, isMoiz, moizExists, meUser, headsOf]
  );

  const pendingCount = useMemo(() => entries.filter(canAct).length, [entries, canAct]);

  const detailItem = useMemo(() => {
    if (!detailId) return null;
    if (String(detailId).startsWith('csv:')) return csvItems().find((i) => i.id === detailId) || null;
    const e = entries.find((x) => x.id === detailId);
    return e ? { ...e, src: 'entry', state: e.kind === 'booking' ? e.status : e.kind } : null;
  }, [detailId, entries, csvItems]);

  async function saveApi(method, path, body, okMsg) {
    try {
      await callApi(method, path, body);
      await refreshState(true);
      if (okMsg) toast(okMsg);
      return true;
    } catch (e) {
      toast(e.message || "Couldn't reach the booking server.");
      return false;
    }
  }

  async function handleAuth(res) {
    localStorage.setItem(TOKEN_KEY, res.token);
    setToken(res.token);
    setMeUser(res.user);
    await refreshState(false, res.token);
  }

  async function handleDecide(e, approve, note) {
    await callApi('PATCH', `/api/entries/${e.id}/decide`, { approve, note });
    await refreshState(true);
    toast(
      !approve
        ? 'Request rejected'
        : e.status === 'pending_admin'
        ? 'Approved. Sent for second approval.'
        : 'Approved. The room is booked.'
    );
  }

  const effectiveTab = tab === 'admin' && !isAdmin ? 'schedule' : tab;

  return (
    <div className="shell">
      <HeaderBanner meUser={meUser} isAdmin={isAdmin} isHead={isHead} onSignOut={() => signOut(false)} />
      {slow && <div className="note">Couldn't reach the booking server. Check your connection.</div>}

      {!meUser ? (
        <GateView
          apiUrl={apiUrl}
          onSaveApiUrl={(u) => {
            const clean = u.trim().replace(/\/+$/, '');
            if (!clean) return;
            localStorage.setItem(URL_KEY, clean);
            setApiUrl(clean);
          }}
          onAuth={handleAuth}
          callApi={callApi}
          toast={toast}
        />
      ) : (
        <>
          <SectionTabs
            tab={effectiveTab}
            setTab={(t) => {
              window.location.hash = t;
              setTab(t);
            }}
            isAdmin={isAdmin}
            pendingCount={pendingCount}
          />

          {effectiveTab === 'schedule' && (
            <ScheduleView
              date={date}
              setDate={setDate}
              activeRooms={activeRooms}
              slots={slots}
              got={got}
              isAdmin={isAdmin}
              cutoff={cutoff}
              itemsOn={itemsOn}
              dayBlock={dayBlock}
              isWholeDayBlocked={isWholeDayBlocked}
              canUseRoom={canUseRoom}
              onOpenBook={(d) => setBookDraft(d)}
              onOpenDetail={(id) => setDetailId(id)}
              toast={toast}
            />
          )}

          {effectiveTab === 'requests' && (
            <RequestsView
              entries={entries}
              meUser={meUser}
              roomName={roomName}
              nameOf={nameOf}
              onOpenDetail={(id) => setDetailId(id)}
            />
          )}

          {effectiveTab === 'approvals' && (
            <ApprovalsView
              entries={entries}
              isAdmin={isAdmin}
              isHead={isHead}
              isMoiz={isMoiz}
              moizExists={moizExists}
              canAct={canAct}
              roomName={roomName}
              nameOf={nameOf}
              onDecide={handleDecide}
              onOpenDetail={(id) => setDetailId(id)}
            />
          )}

          {effectiveTab === 'admin' && isAdmin && (
            <AdminView
              sortedRooms={sortedRooms}
              activeRooms={activeRooms}
              slots={slots}
              depts={depts}
              configDepts={config.depts || []}
              blocks={blocks}
              roster={roster}
              schedules={schedules}
              entries={entries}
              meUser={meUser}
              headsOf={headsOf}
              roomName={roomName}
              nameOf={nameOf}
              itemsOn={itemsOn}
              csvItems={csvItems}
              onSaveApi={saveApi}
              toast={toast}
            />
          )}

          <BookingModal
            open={!!bookDraft}
            draft={bookDraft}
            activeRooms={activeRooms}
            slots={slots}
            depts={depts}
            meUser={meUser}
            isAdmin={isAdmin}
            canUseRoom={canUseRoom}
            onClose={() => setBookDraft(null)}
            onSubmit={async (payload) => {
              await callApi('POST', '/api/entries', payload);
              setDate(payload.date);
              await refreshState(true);
              toast(
                payload.kind === 'booking'
                  ? isAdmin
                    ? 'Room booked (no approval required).'
                    : 'Request sent. It now waits for the admin.'
                  : payload.kind === 'reserved'
                  ? 'Room reserved.'
                  : 'Slot blocked.'
              );
            }}
          />

          <DetailModal
            item={detailItem}
            meUser={meUser}
            isAdmin={isAdmin}
            moizExists={moizExists}
            canAct={canAct}
            roomName={roomName}
            nameOf={nameOf}
            headsOf={headsOf}
            onClose={() => setDetailId(null)}
            onDecide={handleDecide}
            onCancel={(id) => saveApi('PATCH', `/api/entries/${id}/cancel`, undefined, 'Booking cancelled')}
            onDeleteEntry={(id) => saveApi('DELETE', `/api/entries/${id}`, undefined, 'Removed')}
            onDeleteCsvRow={(schedId, idx) =>
              saveApi('DELETE', `/api/schedules/${schedId}/rows/${idx}`, undefined, 'Row removed')
            }
          />
        </>
      )}

      {toastMsg && (
        <div id="toast" role="status" aria-live="polite">
          {toastMsg}
        </div>
      )}
    </div>
  );
}
