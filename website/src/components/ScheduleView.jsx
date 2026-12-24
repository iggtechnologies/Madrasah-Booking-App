import React from 'react';
import { addDays, DOW, fmtDate, fmtT, LABEL, mins, overlap, pd, today } from '../utils/dateTime';
import { FloorPlan } from './FloorPlan';

export function ScheduleView({
  date,
  setDate,
  activeRooms,
  slots,
  got,
  isAdmin,
  cutoff,
  itemsOn,
  dayBlock,
  isWholeDayBlocked,
  canUseRoom,
  onOpenBook,
  onOpenDetail,
  toast,
}) {
  const td = today();
  const mon = addDays(date, -((pd(date).getDay() + 6) % 7));
  const wholeBlocked = isWholeDayBlocked(date);
  const items = itemsOn(date);
  const now = new Date();
  const nowM = now.getHours() * 60 + now.getMinutes();

  function handlePickFromPlan(id) {
    const r = activeRooms.find((x) => x.id === id);
    if (!r) return;
    if (!canUseRoom(r)) return toast(`${r.name} can only be booked by ${r.onlyDept}.`);
    if (date < td) return toast(`Choose today or a later day to book ${r.name}.`);
    onOpenBook({ room: id, date });
  }

  return (
    <section className="shell" style={{ padding: 0, gap: 14 }}>
      <div className="bar">
        <h2>
          {fmtDate(date)}
          {date === td ? ' · Today' : ''}
        </h2>
        <button className="btn" type="button" onClick={() => setDate(addDays(date, -7))}>
          ‹ Week
        </button>
        <button className="btn" type="button" onClick={() => setDate(addDays(date, -1))}>
          ‹
        </button>
        <input
          type="date"
          aria-label="Day"
          value={date}
          onChange={(e) => {
            if (e.target.value) setDate(e.target.value);
          }}
        />
        <button className="btn" type="button" onClick={() => setDate(addDays(date, 1))}>
          ›
        </button>
        <button className="btn" type="button" onClick={() => setDate(addDays(date, 7))}>
          Week ›
        </button>
        <button className="btn" type="button" onClick={() => setDate(td)}>
          Today
        </button>
      </div>

      <div className="week">
        {Array.from({ length: 7 }, (_, i) => {
          const d = addDays(mon, i);
          const n = itemsOn(d).length;
          const blk = isWholeDayBlocked(d);
          const dObj = pd(d);
          return (
            <button
              key={d}
              type="button"
              aria-pressed={String(d === date)}
              className={`wd${d === date ? ' on' : ''}${d === td ? ' today' : ''}${blk ? ' blk' : ''}`}
              onClick={() => setDate(d)}
            >
              <span className="wd-n">{DOW[dObj.getDay()]}</span>
              <span className="wd-d">{dObj.getDate()}</span>
              <span className="wd-c">
                {blk ? 'Blocked' : n ? `${n}${n === 1 ? ' entry' : ' entries'}` : 'Open'}
              </span>
            </button>
          );
        })}
      </div>

      <div className="legend">
        <span>
          <i className="sw" style={{ borderStyle: 'dashed' }} />
          Free
        </span>
        <span>
          <i className="sw" style={{ background: 'var(--wait-bg)' }} />
          Awaiting admin
        </span>
        <span>
          <i className="sw" style={{ background: 'var(--wait2-bg)' }} />
          Awaiting department head
        </span>
        <span>
          <i className="sw" style={{ background: 'var(--ok-bg)' }} />
          Booked
        </span>
        <span>
          <i className="sw" style={{ background: 'var(--res-bg)' }} />
          Reserved by admin
        </span>
        <span>
          <i
            className="sw"
            style={{ background: 'repeating-linear-gradient(135deg,var(--blk-bg) 0 3px,transparent 3px 6px)' }}
          />
          Blocked
        </span>
      </div>

      {wholeBlocked ? (
        <div className="card">
          <h3>{fmtDate(date)} is blocked</h3>
          <p className="hint">
            {(dayBlock(date, activeRooms[0].id) || {}).reason || 'All rooms are blocked for this day by an admin.'}
          </p>
        </div>
      ) : (
        <>
          <div className="gridwrap">
            {!got ? (
              <p className="empty">Loading rooms…</p>
            ) : !activeRooms.length || !slots.length ? (
              <p className="empty">
                {!activeRooms.length ? 'No rooms yet. ' : 'No time slots yet. '}
                {isAdmin ? 'Add them in the Admin tab.' : 'An admin needs to set them up.'}
              </p>
            ) : (
              <>
                {date < cutoff && (
                  <p className="empty">Bookings older than 90 days are not shown here.</p>
                )}
                <table className="grid">
                  <thead>
                    <tr>
                      <th className="time" scope="col">
                        Time
                      </th>
                      {activeRooms.map((r) => (
                        <th key={r.id} scope="col">
                          {r.name}
                          <small>
                            {(r.capacity ? `Seats ${r.capacity}` : 'Capacity not set') +
                              (r.onlyDept ? ` · ${r.onlyDept} only` : '')}
                          </small>
                        </th>
                      ))}
                    </tr>
                  </thead>
                  <tbody>
                    {slots.map((s) => {
                      const a = mins(s.start);
                      const b = mins(s.end);
                      return (
                        <tr key={`${s.start}-${s.end}`}>
                          <th className="time" scope="row">
                            {fmtT(s.start)}
                            <br />
                            {fmtT(s.end)}
                          </th>
                          {activeRooms.map((r) => {
                            const blk = dayBlock(date, r.id, a, b);
                            if (blk) {
                              const rng = blk.start && blk.end ? ` (${fmtT(blk.start)}–${fmtT(blk.end)})` : '';
                              return (
                                <td key={r.id}>
                                  <button
                                    className="cell blocked"
                                    type="button"
                                    onClick={() => toast(`Blocked${rng}${blk.reason ? `: ${blk.reason}` : ' by admin'}`)}
                                  >
                                    <b>Blocked</b>
                                    <span>{blk.reason || 'Blocked'}</span>
                                  </button>
                                </td>
                              );
                            }

                            const hits = items.filter(
                              (i) => (i.room === r.id || i.room === 'all') && overlap(a, b, mins(i.start), mins(i.end))
                            );
                            if (hits.length) {
                              const order = ['blocked', 'reserved', 'approved', 'pending_head', 'pending_admin'];
                              hits.sort((x, y) => order.indexOf(x.state) - order.indexOf(y.state));
                              const it = hits[0];
                              const sub =
                                it.kind === 'booking'
                                  ? [it.dept, it.reason || it.title].filter(Boolean).join(' · ')
                                  : it.title || it.reason || '';
                              return (
                                <td key={r.id}>
                                  <button
                                    className={`cell ${it.state}`}
                                    type="button"
                                    onClick={() => onOpenDetail(it.id)}
                                  >
                                    <b>{LABEL[it.state]}</b>
                                    <span>{sub}</span>
                                  </button>
                                </td>
                              );
                            }

                            const past = date < td || (date === td && b <= nowM);
                            if (past) {
                              return (
                                <td key={r.id}>
                                  <button className="cell past" type="button" disabled aria-label="Past slot">
                                    <b>Past</b>
                                  </button>
                                </td>
                              );
                            }

                            const ok = canUseRoom(r);
                            return (
                              <td key={r.id}>
                                <button
                                  className="cell free"
                                  type="button"
                                  disabled={!ok}
                                  onClick={() => onOpenBook({ room: r.id, date, start: s.start, end: s.end })}
                                >
                                  <b>Free</b>
                                  <span>{ok ? 'Book this slot' : `${r.onlyDept} only`}</span>
                                </button>
                              </td>
                            );
                          })}
                        </tr>
                      );
                    })}
                  </tbody>
                </table>
              </>
            )}
          </div>

          {activeRooms.some((r) => Array.isArray(r.map) && r.map.length > 2) && (
            <div className="card">
              <div className="bar">
                <h3 style={{ marginRight: 'auto' }}>Where the rooms are (second floor)</h3>
                <span className="hint">Tap a marked room to book it.</span>
              </div>
              <FloorPlan rooms={activeRooms} selectedRoomId={null} onPickRoom={handlePickFromPlan} />
            </div>
          )}
        </>
      )}
    </section>
  );
}
