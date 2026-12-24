import React from 'react';
import { fmtDate, fmtT, LABEL, mins } from '../utils/dateTime';

export function EntryRow({ e, roomName, nameOf, actions }) {
  const st = e.kind === 'booking' ? e.status : e.kind;
  return (
    <div className="row">
      <div className="when">
        {fmtDate(e.date)}
        <br />
        {fmtT(e.start)} to {fmtT(e.end)}
      </div>
      <div className="main">
        <strong>
          {roomName(e.room)}
          {e.dept ? ` · ${e.dept}` : ''}
        </strong>
        <small>
          {(e.reason || e.title || '') +
            (e.people ? ` · ${e.people} people` : '') +
            (e.kind === 'booking' ? ` · requested by ${nameOf(e.by)}` : '')}
        </small>
      </div>
      <span className={`pill ${st}`}>{LABEL[st]}</span>
      {actions}
    </div>
  );
}

export function RequestsView({ entries, meUser, roomName, nameOf, onOpenDetail }) {
  const mine = entries
    .filter((e) => e.kind === 'booking' && e.by === meUser?.its)
    .sort((a, b) => b.date.localeCompare(a.date) || mins(a.start) - mins(b.start));

  return (
    <section>
      <div className="list">
        {!mine.length ? (
          <p className="empty">
            You have no requests yet. Pick a free slot in the schedule to make one.
          </p>
        ) : (
          mine.map((e) => (
            <EntryRow
              key={e.id}
              e={e}
              roomName={roomName}
              nameOf={nameOf}
              actions={
                <button className="btn small" type="button" onClick={() => onOpenDetail(e.id)}>
                  View
                </button>
              }
            />
          ))
        )}
      </div>
    </section>
  );
}
