import React from 'react';
import { mins } from '../utils/dateTime';
import { EntryRow } from './RequestsView';

export function ApprovalsView({
  entries,
  isAdmin,
  isHead,
  isMoiz,
  moizExists,
  canAct,
  roomName,
  nameOf,
  onDecide,
  onOpenDetail,
}) {
  if (!isAdmin && !isHead && !isMoiz) {
    return (
      <section>
        <div className="list">
          <p className="empty">
            Approvals are given by admins and department heads. You will see requests here if you are made one.
          </p>
        </div>
      </section>
    );
  }

  const list = entries
    .filter(canAct)
    .sort((a, b) => a.date.localeCompare(b.date) || mins(a.start) - mins(b.start));

  return (
    <section>
      <div className="list">
        {!list.length ? (
          <p className="empty">Nothing is waiting for your approval.</p>
        ) : (
          list.map((e) => (
            <EntryRow
              key={e.id}
              e={e}
              roomName={roomName}
              nameOf={nameOf}
              actions={
                <>
                  <button
                    className="btn small primary"
                    type="button"
                    onClick={() => onDecide(e, true, '')}
                  >
                    {e.status === 'pending_admin'
                      ? 'Approve as admin'
                      : moizExists
                      ? 'Approve (Moiz Ghadiali)'
                      : 'Approve as head'}
                  </button>
                  <button className="btn small" type="button" onClick={() => onOpenDetail(e.id)}>
                    Review
                  </button>
                </>
              }
            />
          ))
        )}
      </div>
    </section>
  );
}
