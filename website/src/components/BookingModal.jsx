import React, { useEffect, useRef, useState } from 'react';
import { fmtT, mins, today } from '../utils/dateTime';
import { FloorPlan } from './FloorPlan';

export function BookingModal({
  open,
  draft,
  activeRooms,
  slots,
  depts,
  meUser,
  isAdmin,
  canUseRoom,
  onClose,
  onSubmit,
}) {
  const dlgRef = useRef(null);
  const availableRooms = activeRooms.filter(canUseRoom);
  const td = today();

  const [kind, setKind] = useState('booking');
  const [roomId, setRoomId] = useState('');
  const [date, setDate] = useState(td);
  const [start, setStart] = useState('');
  const [end, setEnd] = useState('');
  const [dept, setDept] = useState('');
  const [people, setPeople] = useState('');
  const [reason, setReason] = useState('');
  const [err, setErr] = useState('');
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    const el = dlgRef.current;
    if (!el) return;
    if (open) {
      const firstRoom = availableRooms.some((r) => r.id === draft?.room)
        ? draft.room
        : availableRooms[0]?.id || '';
      const sVal = slots.some((s) => s.start === draft?.start) ? draft.start : slots[0]?.start || '';
      const endOpts = slots.filter((x) => mins(x.start) >= mins(sVal));
      const eVal = endOpts.some((x) => x.end === draft?.end) ? draft.end : endOpts[0]?.end || '';
      const mine = meUser?.dept || '';
      const initDept = mine && depts.includes(mine) ? mine : depts[0] || '';

      setKind(draft?.kind && isAdmin ? draft.kind : 'booking');
      setRoomId(firstRoom);
      setDate(draft?.date && draft.date >= td ? draft.date : td);
      setStart(sVal);
      setEnd(eVal);
      setDept(initDept);
      setPeople(draft?.people || '');
      setReason(draft?.reason || '');
      setErr('');
      if (!el.open) el.showModal();
    } else if (el.open) {
      el.close();
    }
  }, [open, draft]);

  const endOpts = slots.filter((x) => mins(x.start) >= mins(start));
  const effectiveEnd = endOpts.some((x) => x.end === end) ? end : endOpts[0]?.end || '';
  const isBooking = kind === 'booking';
  const selectedRoom = availableRooms.find((r) => r.id === roomId);
  const hasPlan = selectedRoom && Array.isArray(selectedRoom.map) && selectedRoom.map.length > 2;
  const deptLocked = !isAdmin && meUser?.dept && depts.includes(meUser.dept);

  async function handleSubmit(ev) {
    ev.preventDefault();
    const effKind = isAdmin ? kind : 'booking';
    const room = availableRooms.find((r) => r.id === roomId);
    const ppl = parseInt(people, 10) || 0;
    const rsn = reason.trim();

    if (!room) return setErr('Choose a room.');
    if (!date || date < td) return setErr('Choose today or a later day.');
    if (!start || !effectiveEnd || mins(effectiveEnd) <= mins(start)) {
      return setErr('Choose a start and an end time.');
    }
    if (!rsn) return setErr(effKind === 'booking' ? 'Give a reason for the meeting.' : 'Give a short label.');
    if (effKind === 'booking' && room.onlyDept && dept !== room.onlyDept) {
      return setErr(`${room.name} can only be booked by ${room.onlyDept}.`);
    }
    if (effKind === 'booking') {
      if (!dept) return setErr('An admin needs to add a department before requests can be sent.');
      if (ppl < 1) return setErr('Enter the number of people.');
      if (room.capacity && ppl > room.capacity) {
        return setErr(`${room.name} seats ${room.capacity}. Choose a larger room or fewer people.`);
      }
    }

    setBusy(true);
    setErr('');
    try {
      await onSubmit({
        kind: effKind,
        room: room.id,
        date,
        start,
        end: effectiveEnd,
        dept,
        people: ppl,
        reason: rsn,
      });
      onClose();
    } catch (e) {
      setErr(e.message || 'Could not save booking.');
    } finally {
      setBusy(false);
    }
  }

  return (
    <dialog ref={dlgRef} onCancel={onClose} aria-labelledby="bk-title">
      <form className="dlg" onSubmit={handleSubmit}>
        <h3 id="bk-title">
          {kind === 'booking' ? 'Request a room' : kind === 'reserved' ? 'Reserve a room' : 'Block a room'}
        </h3>
        <div className="form">
          {isAdmin && (
            <label className="full">
              Type
              <select value={kind} onChange={(e) => setKind(e.target.value)}>
                <option value="booking">Book room (admin, no approval)</option>
                <option value="reserved">Reserve (admin, no approval)</option>
                <option value="blocked">Block (admin, no approval)</option>
              </select>
            </label>
          )}
          <label>
            Room
            <select value={roomId} onChange={(e) => setRoomId(e.target.value)}>
              {availableRooms.map((r) => (
                <option key={r.id} value={r.id}>
                  {r.name}
                  {r.capacity ? ` (seats ${r.capacity})` : ''}
                  {r.onlyDept ? ` · ${r.onlyDept} only` : ''}
                </option>
              ))}
            </select>
          </label>
          <label>
            Day
            <input type="date" min={td} required value={date} onChange={(e) => setDate(e.target.value)} />
          </label>
          <label>
            From
            <select
              value={start}
              onChange={(e) => {
                setStart(e.target.value);
              }}
            >
              {slots.map((s) => (
                <option key={s.start} value={s.start}>
                  {fmtT(s.start)}
                </option>
              ))}
            </select>
          </label>
          <label>
            Until
            <select value={effectiveEnd} onChange={(e) => setEnd(e.target.value)}>
              {endOpts.map((s) => (
                <option key={s.end} value={s.end}>
                  {fmtT(s.end)}
                </option>
              ))}
            </select>
          </label>
          {isBooking && (
            <>
              <label>
                Department
                <select value={dept} disabled={deptLocked} onChange={(e) => setDept(e.target.value)}>
                  {(depts.length ? depts : ['']).map((d) => (
                    <option key={d} value={d}>
                      {d || 'No departments set up yet'}
                    </option>
                  ))}
                </select>
              </label>
              <label>
                Number of people
                <input
                  type="number"
                  min={1}
                  max={5000}
                  inputMode="numeric"
                  value={people}
                  onChange={(e) => setPeople(e.target.value)}
                />
              </label>
            </>
          )}
          <label className="full">
            <span>{isBooking ? 'Reason for the meeting' : 'Label shown on the schedule'}</span>
            <textarea maxLength={300} value={reason} onChange={(e) => setReason(e.target.value)} />
          </label>
        </div>

        {hasPlan && (
          <FloorPlan
            rooms={activeRooms}
            selectedRoomId={roomId}
            onPickRoom={(id) => {
              if (availableRooms.some((r) => r.id === id)) setRoomId(id);
            }}
          />
        )}

        <p className="err" role="alert">
          {err}
        </p>
        <div className="actions">
          <button className="btn" type="button" onClick={onClose}>
            Close
          </button>
          <button className="btn primary" type="submit" disabled={busy}>
            {busy
              ? 'Saving…'
              : isBooking
              ? isAdmin
                ? 'Book room'
                : 'Send request'
              : kind === 'reserved'
              ? 'Reserve'
              : 'Block'}
          </button>
        </div>
      </form>
    </dialog>
  );
}
