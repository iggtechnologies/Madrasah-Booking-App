import React, { useState } from 'react';
import {
  buildBookingsExportCsv,
  buildRosterTemplateCsv,
  buildScheduleTemplateCsv,
  downloadCsvFile,
  parseRosterCsv,
  parseScheduleCsv,
} from '../utils/csv';
import { DOWL, fmtDate, fmtStamp, fmtT, LABEL, mins, overlap, ROLE, today } from '../utils/dateTime';
import { ConfirmButton } from './ConfirmButton';

function RoomItem({ r, depts, onSave }) {
  const [name, setName] = useState(r.name || '');
  const [cap, setCap] = useState(r.capacity || '');
  const deptOpts = [...new Set([...depts, r.onlyDept].filter(Boolean))];

  return (
    <div className="item">
      <input
        type="text"
        maxLength={60}
        aria-label="Room name"
        value={name}
        onChange={(e) => setName(e.target.value)}
        onBlur={() => {
          const v = name.trim();
          if (v && v !== r.name) onSave('PATCH', `/api/rooms/${r.id}`, { name: v }, 'Room renamed');
        }}
      />
      <input
        type="number"
        min={0}
        max={5000}
        placeholder="Seats"
        aria-label={`Capacity of ${r.name}`}
        value={cap}
        onChange={(e) => setCap(e.target.value)}
        onBlur={() => {
          const v = Math.max(0, parseInt(cap, 10) || 0);
          if (v !== (r.capacity || 0)) onSave('PATCH', `/api/rooms/${r.id}`, { capacity: v }, 'Capacity saved');
        }}
      />
      <select
        aria-label={`Who can book ${r.name}`}
        value={r.onlyDept || ''}
        onChange={(e) => onSave('PATCH', `/api/rooms/${r.id}`, { onlyDept: e.target.value }, 'Saved')}
      >
        <option value="">All departments</option>
        {deptOpts.map((d) => (
          <option key={d} value={d}>
            {d} only
          </option>
        ))}
      </select>
      <button
        className="btn small"
        type="button"
        onClick={() => onSave('PATCH', `/api/rooms/${r.id}`, { active: r.active === false })}
      >
        {r.active === false ? 'Show' : 'Hide'}
      </button>
      <ConfirmButton
        label="Remove"
        onConfirm={() => onSave('DELETE', `/api/rooms/${r.id}`, undefined, 'Room removed')}
      />
    </div>
  );
}

export function AdminView({
  sortedRooms,
  activeRooms,
  slots,
  depts,
  configDepts,
  blocks,
  roster,
  schedules,
  entries,
  meUser,
  headsOf,
  roomName,
  nameOf,
  itemsOn,
  csvItems,
  onSaveApi,
  toast,
}) {
  const [newRoomName, setNewRoomName] = useState('');
  const [newRoomCap, setNewRoomCap] = useState('');
  const [slotStart, setSlotStart] = useState('');
  const [slotEnd, setSlotEnd] = useState('');

  const [blockMode, setBlockMode] = useState('date');
  const [blockDate, setBlockDate] = useState('');
  const [blockDow, setBlockDow] = useState(1);
  const [blockRoom, setBlockRoom] = useState('all');
  const [blockStart, setBlockStart] = useState('');
  const [blockEnd, setBlockEnd] = useState('');
  const [blockReason, setBlockReason] = useState('');

  const [newDept, setNewDept] = useState('');

  const [roIts, setRoIts] = useState('');
  const [roName, setRoName] = useState('');
  const [roDept, setRoDept] = useState('');
  const [roRole, setRoRole] = useState('coordinator');
  const [rosterCsv, setRosterCsv] = useState(null);

  const [csvName, setCsvName] = useState('');
  const [csvSkip, setCsvSkip] = useState(true);
  const [schedCsv, setSchedCsv] = useState(null);

  const sortedBlocks = [...blocks].sort((a, b) => String(a.date || '').localeCompare(String(b.date || '')));
  const sortedRoster = [...roster].sort(
    (a, b) => String(a.dept || '').localeCompare(String(b.dept || '')) || String(a.name || '').localeCompare(String(b.name || ''))
  );
  const sortedScheds = [...schedules].sort((a, b) => (b.at || 0) - (a.at || 0));

  const goodSchedRows = schedCsv?.rows ? schedCsv.rows.filter((r) => !r.err && !(csvSkip && r.warn)) : [];
  const badSchedCount = schedCsv?.rows ? schedCsv.rows.filter((r) => r.err).length : 0;
  const clashSchedCount = schedCsv?.rows ? schedCsv.rows.filter((r) => !r.err && r.warn).length : 0;

  return (
    <section>
      <div className="admin">
        <div className="admin-cols">
          <div className="admin-col">
            {/* Rooms */}
        <div className="card">
          <h3>Rooms</h3>
          <p className="hint">
            Rename a room, set its capacity, or limit it to one department. Hidden rooms keep their history but cannot be booked.
          </p>
          <div className="items">
            {!sortedRooms.length ? (
              <p className="hint">No rooms yet.</p>
            ) : (
              sortedRooms.map((r) => (
                <RoomItem
                  key={`${r.id}_${r.name}_${r.capacity}_${r.onlyDept}_${r.active}`}
                  r={r}
                  depts={depts}
                  onSave={onSaveApi}
                />
              ))
            )}
          </div>
          <div className="form">
            <label className="grow">
              New room name
              <input
                type="text"
                maxLength={60}
                value={newRoomName}
                onChange={(e) => setNewRoomName(e.target.value)}
              />
            </label>
            <label>
              Capacity
              <input
                type="number"
                min={0}
                max={5000}
                value={newRoomCap}
                onChange={(e) => setNewRoomCap(e.target.value)}
              />
            </label>
            <button
              className="btn primary"
              type="button"
              onClick={async () => {
                const n = newRoomName.trim();
                if (!n) return toast('Enter a room name.');
                const cap = Math.max(0, parseInt(newRoomCap, 10) || 0);
                if (await onSaveApi('POST', '/api/rooms', { name: n, capacity: cap }, 'Room added')) {
                  setNewRoomName('');
                  setNewRoomCap('');
                }
              }}
            >
              Add room
            </button>
          </div>
        </div>
        </div>

          <div className="admin-col">
            {/* Time slots */}
        <div className="card">
          <h3>Time slots</h3>
          <p className="hint">These are the rows of the schedule. A request can cover several slots in a row.</p>
          <div className="chips">
            {!slots.length ? (
              <span className="hint">No slots yet.</span>
            ) : (
              slots.map((s) => (
                <span key={`${s.start}-${s.end}`} className="chip mono">
                  {fmtT(s.start)} – {fmtT(s.end)}
                  <button
                    type="button"
                    aria-label={`Remove slot ${fmtT(s.start)}`}
                    onClick={() =>
                      onSaveApi(
                        'PATCH',
                        '/api/config',
                        { slots: slots.filter((x) => x !== s).map((x) => ({ start: x.start, end: x.end })) },
                        'Saved'
                      )
                    }
                  >
                    ×
                  </button>
                </span>
              ))
            )}
          </div>
          <div className="form">
            <label>
              Starts
              <input type="time" value={slotStart} onChange={(e) => setSlotStart(e.target.value)} />
            </label>
            <label>
              Ends
              <input type="time" value={slotEnd} onChange={(e) => setSlotEnd(e.target.value)} />
            </label>
            <button
              className="btn primary"
              type="button"
              onClick={async () => {
                if (!slotStart || !slotEnd || mins(slotEnd) <= mins(slotStart)) {
                  return toast('Enter a start time and a later end time.');
                }
                if (slots.some((s) => overlap(mins(slotStart), mins(slotEnd), mins(s.start), mins(s.end)))) {
                  return toast('That overlaps an existing slot.');
                }
                if (
                  await onSaveApi(
                    'PATCH',
                    '/api/config',
                    { slots: slots.map((s) => ({ start: s.start, end: s.end })).concat({ start: slotStart, end: slotEnd }) },
                    'Saved'
                  )
                ) {
                  setSlotStart('');
                  setSlotEnd('');
                }
              }}
            >
              Add slot
            </button>
          </div>
        </div>

        {/* Blocked days */}
        <div className="card">
          <h3>Blocked days</h3>
          <p className="hint">
            Block a whole day or a specific start/end time range once, or the same weekday every week, for one room or all rooms.
          </p>
          <div className="items">
            {!sortedBlocks.length ? (
              <p className="hint">No blocked days.</p>
            ) : (
              sortedBlocks.map((b) => {
                const tLabel = b.start && b.end ? ` · ${fmtT(b.start)} – ${fmtT(b.end)}` : '';
                return (
                  <div key={b.id} className="item">
                    <span className="grow">
                      <strong>{b.mode === 'weekday' ? `Every ${DOWL[Number(b.dow)]}` : fmtDate(b.date)}</strong>
                      {` · ${roomName(b.room)}${tLabel}${b.reason ? ` · ${b.reason}` : ''}`}
                    </span>
                    <ConfirmButton
                      label="Unblock"
                      onConfirm={() => onSaveApi('DELETE', `/api/blocks/${b.id}`, undefined, 'Day unblocked')}
                    />
                  </div>
                );
              })
            )}
          </div>
          <div className="form">
            <label>
              Repeat
              <select value={blockMode} onChange={(e) => setBlockMode(e.target.value)}>
                <option value="date">One date</option>
                <option value="weekday">Every week</option>
              </select>
            </label>
            {blockMode === 'date' ? (
              <label>
                Date
                <input type="date" value={blockDate} onChange={(e) => setBlockDate(e.target.value)} />
              </label>
            ) : (
              <label>
                Weekday
                <select value={blockDow} onChange={(e) => setBlockDow(Number(e.target.value))}>
                  <option value={1}>Monday</option>
                  <option value={2}>Tuesday</option>
                  <option value={3}>Wednesday</option>
                  <option value={4}>Thursday</option>
                  <option value={5}>Friday</option>
                  <option value={6}>Saturday</option>
                  <option value={0}>Sunday</option>
                </select>
              </label>
            )}
            <label>
              Room
              <select value={blockRoom} onChange={(e) => setBlockRoom(e.target.value)}>
                <option value="all">All rooms</option>
                {sortedRooms.map((r) => (
                  <option key={r.id} value={r.id}>
                    {r.name}
                  </option>
                ))}
              </select>
            </label>
            <div style={{ display: 'flex', gap: 8, width: '100%' }}>
              <label style={{ flex: '1 1 0' }}>
                Start time (optional)
                <input type="time" value={blockStart} onChange={(e) => setBlockStart(e.target.value)} />
              </label>
              <label style={{ flex: '1 1 0' }}>
                End time (optional)
                <input type="time" value={blockEnd} onChange={(e) => setBlockEnd(e.target.value)} />
              </label>
            </div>
            <label style={{ flex: '1 1 100%' }}>
              Reason
              <input
                type="text"
                maxLength={120}
                value={blockReason}
                onChange={(e) => setBlockReason(e.target.value)}
              />
            </label>
            <button
              className="btn primary"
              type="button"
              onClick={async () => {
                if (blockMode === 'date' && !blockDate) return toast('Choose the date to block.');
                if ((blockStart && !blockEnd) || (!blockStart && blockEnd)) {
                  return toast('Enter both start and end time, or leave both empty for all day.');
                }
                if (blockStart && blockEnd && mins(blockEnd) <= mins(blockStart)) {
                  return toast('End time must be after start time.');
                }
                const payload = {
                  mode: blockMode,
                  room: blockRoom || 'all',
                  start: blockStart || null,
                  end: blockEnd || null,
                  reason: blockReason.trim(),
                  ...(blockMode === 'date' ? { date: blockDate } : { dow: blockDow }),
                };
                if (await onSaveApi('POST', '/api/blocks', payload, 'Day blocked')) {
                  setBlockDate('');
                  setBlockStart('');
                  setBlockEnd('');
                  setBlockReason('');
                }
              }}
            >
              Block
            </button>
          </div>
        </div>
        </div>
        </div>

        {/* Departments */}
        <div className="card wide">
          <h3>Departments</h3>
          <p className="hint">
            Departments come from the access list. The person with the role "head" gives the second approval. If a department has no head, an admin gives both approvals.
          </p>
          <div className="items">
            {!depts.length ? (
              <p className="hint">No departments yet.</p>
            ) : (
              depts.map((d) => {
                const hs = headsOf(d);
                const n = roster.filter((r) => r.dept === d).length;
                return (
                  <div key={d} className="item">
                    <span className="grow">
                      <strong>{d}</strong>
                      <br />
                      <small className="hint">
                        {hs.length ? `Head: ${hs.map((r) => r.name).join(', ')}` : 'No head yet.'} · {n}{' '}
                        {n === 1 ? 'person' : 'people'}
                      </small>
                    </span>
                    {configDepts.includes(d) && n === 0 && (
                      <ConfirmButton
                        label="Remove"
                        onConfirm={() =>
                          onSaveApi(
                            'PATCH',
                            '/api/config',
                            { depts: configDepts.filter((x) => x !== d) },
                            'Saved'
                          )
                        }
                      />
                    )}
                  </div>
                );
              })
            )}
          </div>
          <div className="form">
            <label className="grow">
              New department
              <input type="text" maxLength={60} value={newDept} onChange={(e) => setNewDept(e.target.value)} />
            </label>
            <button
              className="btn primary"
              type="button"
              onClick={async () => {
                const n = newDept.trim();
                if (!n) return toast('Enter a department name.');
                if (depts.some((x) => x.toLowerCase() === n.toLowerCase())) {
                  return toast('That department already exists.');
                }
                if (await onSaveApi('PATCH', '/api/config', { depts: configDepts.concat(n) }, 'Saved')) {
                  setNewDept('');
                }
              }}
            >
              Add department
            </button>
          </div>
        </div>

        {/* Access list */}
        <div className="card wide">
          <h3>Access list</h3>
          <p className="hint">
            Only people on this list can sign in, with their ITS number as the user name. Upload a CSV with the columns <code>its</code>, <code>name</code>, <code>department</code>, <code>role</code>.
          </p>
          <div className="form">
            <label className="grow">
              Access list CSV
              <input
                className="field"
                type="file"
                accept=".csv,text/csv"
                onChange={async (ev) => {
                  const f = ev.target.files?.[0];
                  if (!f) return;
                  try {
                    setRosterCsv(parseRosterCsv(await f.text()));
                  } catch {
                    setRosterCsv({ fatal: "That file couldn't be read." });
                  }
                }}
              />
            </label>
            <button
              className="btn"
              type="button"
              onClick={() => downloadCsvFile('access-list.csv', buildRosterTemplateCsv(roster))}
            >
              Download template
            </button>
            <button
              className="btn"
              type="button"
              onClick={async () => {
                try {
                  await navigator.clipboard.writeText(buildRosterTemplateCsv(roster));
                  toast('Access list copied.');
                } catch {
                  toast('Copy failed.');
                }
              }}
            >
              Copy template
            </button>
          </div>

          {rosterCsv && (
            <div>
              {rosterCsv.fatal ? (
                <p className="err">{rosterCsv.fatal}</p>
              ) : (
                <>
                  <p className="hint">
                    {rosterCsv.rows.filter((r) => !r.err).length} people ready to add
                    {rosterCsv.rows.some((r) => r.err)
                      ? `, ${rosterCsv.rows.filter((r) => r.err).length} with problems`
                      : ''}
                    .
                  </p>
                  <div className="actions">
                    <button className="btn" type="button" onClick={() => setRosterCsv(null)}>
                      Clear
                    </button>
                    <button
                      className="btn primary"
                      type="button"
                      disabled={!rosterCsv.rows.some((r) => !r.err)}
                      onClick={async () => {
                        const good = rosterCsv.rows.filter((r) => !r.err);
                        if (await onSaveApi('POST', '/api/roster/bulk', { people: good }, `${good.length} people added`)) {
                          setRosterCsv(null);
                        }
                      }}
                    >
                      Add {rosterCsv.rows.filter((r) => !r.err).length} people to the access list
                    </button>
                  </div>
                </>
              )}
            </div>
          )}

          <div className="form">
            <label>
              ITS number
              <input
                type="text"
                inputMode="numeric"
                maxLength={8}
                value={roIts}
                onChange={(e) => setRoIts(e.target.value)}
              />
            </label>
            <label className="grow">
              Name
              <input type="text" maxLength={80} value={roName} onChange={(e) => setRoName(e.target.value)} />
            </label>
            <label className="grow">
              Department
              <input type="text" maxLength={60} value={roDept} onChange={(e) => setRoDept(e.target.value)} />
            </label>
            <label>
              Role
              <select value={roRole} onChange={(e) => setRoRole(e.target.value)}>
                <option value="coordinator">Coordinator</option>
                <option value="head">Department head</option>
                <option value="admin">Admin</option>
              </select>
            </label>
            <button
              className="btn primary"
              type="button"
              onClick={async () => {
                const its = roIts.trim(), name = roName.trim();
                if (!/^\d{8}$/.test(its)) return toast('ITS must be 8 digits.');
                if (!name) return toast('Enter the name.');
                if (
                  await onSaveApi(
                    'POST',
                    '/api/roster/bulk',
                    { people: [{ its, name, dept: roDept.trim(), role: roRole }] },
                    'Added to the access list'
                  )
                ) {
                  setRoIts('');
                  setRoName('');
                  setRoDept('');
                }
              }}
            >
              Add person
            </button>
          </div>

          <div className="tblwrap">
            <table className="pv">
              <thead>
                <tr>
                  <th>ITS</th>
                  <th>Name</th>
                  <th>Department</th>
                  <th>Role</th>
                  <th>Sign-in</th>
                  <th />
                </tr>
              </thead>
              <tbody>
                {!sortedRoster.length ? (
                  <tr>
                    <td colSpan={6}>No one on the access list yet.</td>
                  </tr>
                ) : (
                  sortedRoster.map((r) => (
                    <tr key={r.id}>
                      <td>{r.id}</td>
                      <td>{r.name || ''}</td>
                      <td>{r.dept || ''}</td>
                      <td>{ROLE[r.role] || 'Coordinator'}</td>
                      <td>
                        {r.lastSignInAt
                          ? `Signed in ${fmtStamp(r.lastSignInAt)}`
                          : r.hasPassword
                          ? 'Password set'
                          : 'Not yet'}
                      </td>
                      <td>
                        <span className="chips">
                          {(r.hasPassword || r.lastSignInAt) && (
                            <ConfirmButton
                              label="Reset sign-in"
                              className="btn small"
                              onConfirm={() =>
                                onSaveApi('DELETE', `/api/roster/${r.id}/session`, undefined, 'Sign-in reset')
                              }
                            />
                          )}
                          {r.id !== meUser?.its && (
                            <ConfirmButton
                              label="Remove"
                              onConfirm={() => onSaveApi('DELETE', `/api/roster/${r.id}`, undefined, 'Removed')}
                            />
                          )}
                        </span>
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </div>

        {/* Schedule CSV */}
        <div className="card wide">
          <h3>Load a weekly or monthly schedule (CSV)</h3>
          <p className="hint">
            Columns: <code>date</code>, <code>start</code>, <code>end</code>, <code>room</code>, <code>type</code>, <code>title</code>, <code>department</code>, <code>people</code>. Type is <code>reserved</code>, <code>blocked</code> or <code>booked</code>. Use room <code>all</code> to cover every room.
          </p>
          <div className="form">
            <label className="grow">
              CSV file
              <input
                className="field"
                type="file"
                accept=".csv,text/csv"
                onChange={async (ev) => {
                  const f = ev.target.files?.[0];
                  if (!f) return;
                  if (!csvName) setCsvName(f.name.replace(/\.csv$/i, ''));
                  try {
                    setSchedCsv(parseScheduleCsv(await f.text(), sortedRooms, itemsOn));
                  } catch {
                    setSchedCsv({ fatal: "That file couldn't be read." });
                  }
                }}
              />
            </label>
            <label className="grow">
              Schedule name
              <input
                type="text"
                maxLength={80}
                placeholder="January 2027"
                value={csvName}
                onChange={(e) => setCsvName(e.target.value)}
              />
            </label>
            <button
              className="btn"
              type="button"
              onClick={() => downloadCsvFile('room-schedule-template.csv', buildScheduleTemplateCsv(activeRooms, depts))}
            >
              Download template
            </button>
            <button
              className="btn"
              type="button"
              onClick={async () => {
                try {
                  await navigator.clipboard.writeText(buildScheduleTemplateCsv(activeRooms, depts));
                  toast('Template copied.');
                } catch {
                  toast('Copy failed.');
                }
              }}
            >
              Copy template
            </button>
            <label className="check">
              <input type="checkbox" checked={csvSkip} onChange={(e) => setCsvSkip(e.target.checked)} />
              Skip rows that clash with existing bookings
            </label>
          </div>

          {schedCsv && (
            <div>
              {schedCsv.fatal ? (
                <p className="err">{schedCsv.fatal}</p>
              ) : (
                <>
                  <p className="hint">
                    {goodSchedRows.length} rows ready to load
                    {badSchedCount ? `, ${badSchedCount} with problems` : ''}
                    {clashSchedCount
                      ? `, ${clashSchedCount} ${csvSkip ? 'skipped for clashes' : 'clash with existing bookings'}`
                      : ''}
                    .
                  </p>
                  <div className="tblwrap">
                    <table className="pv">
                      <thead>
                        <tr>
                          <th>Line</th>
                          <th>Date</th>
                          <th>Time</th>
                          <th>Room</th>
                          <th>Type</th>
                          <th>Title</th>
                          <th>Check</th>
                        </tr>
                      </thead>
                      <tbody>
                        {schedCsv.rows.slice(0, 60).map((r) => (
                          <tr key={r.line} className={r.err ? 'err' : r.warn ? 'warn' : ''}>
                            <td>{r.line}</td>
                            <td>{r.date ? fmtDate(r.date) : r.raw.date || ''}</td>
                            <td>{r.start && r.end ? `${fmtT(r.start)} – ${fmtT(r.end)}` : ''}</td>
                            <td>{r.room ? roomName(r.room) : r.raw.room || ''}</td>
                            <td>{r.kind ? LABEL[r.kind === 'booking' ? 'approved' : r.kind] : ''}</td>
                            <td>{r.title || ''}</td>
                            <td>{r.err || r.warn || 'OK'}</td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                  <div className="actions" style={{ marginTop: 8 }}>
                    <button className="btn" type="button" onClick={() => setSchedCsv(null)}>
                      Clear
                    </button>
                    <button
                      className="btn primary"
                      type="button"
                      disabled={!goodSchedRows.length}
                      onClick={async () => {
                        const rows = goodSchedRows.map((r) => ({
                          date: r.date,
                          start: r.start,
                          end: r.end,
                          room: r.room,
                          kind: r.kind,
                          title: r.title,
                          dept: r.dept,
                          people: r.people,
                        }));
                        if (
                          await onSaveApi(
                            'POST',
                            '/api/schedules',
                            { name: csvName.trim() || `Schedule ${today()}`, rows },
                            `${rows.length} rows loaded onto the schedule`
                          )
                        ) {
                          setSchedCsv(null);
                          setCsvName('');
                        }
                      }}
                    >
                      Load {goodSchedRows.length} rows onto the schedule
                    </button>
                  </div>
                </>
              )}
            </div>
          )}

          <div className="items">
            {sortedScheds.length > 0 && <strong>Loaded schedules</strong>}
            {sortedScheds.map((s) => (
              <div key={s.id} className="item">
                <span className="grow">
                  <strong>{s.name || 'Schedule'}</strong> · {(s.rows || []).length} rows
                  {s.from ? ` · ${fmtDate(s.from)} to ${fmtDate(s.to)}` : ''} · loaded by {nameOf(s.by)}{' '}
                  {fmtStamp(s.at)}
                </span>
                <ConfirmButton
                  label="Remove schedule"
                  onConfirm={() => onSaveApi('DELETE', `/api/schedules/${s.id}`, undefined, 'Schedule removed')}
                />
              </div>
            ))}
          </div>

          <div className="form">
            <button
              className="btn"
              type="button"
              onClick={() => {
                const csv = buildBookingsExportCsv(entries, csvItems(), roomName, nameOf);
                downloadCsvFile(`room-bookings-${today()}.csv`, csv);
              }}
            >
              Download all bookings (CSV)
            </button>
          </div>
        </div>
      </div>
    </section>
  );
}
