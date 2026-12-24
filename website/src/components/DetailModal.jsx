import React, { useEffect, useRef, useState } from 'react';
import { ACTIVE, fmtDate, fmtStamp, fmtT, LABEL } from '../utils/dateTime';
import { ConfirmButton } from './ConfirmButton';

export function DetailModal({
  item,
  meUser,
  isAdmin,
  moizExists,
  canAct,
  roomName,
  nameOf,
  headsOf,
  onClose,
  onDecide,
  onCancel,
  onDeleteEntry,
  onDeleteCsvRow,
}) {
  const dlgRef = useRef(null);
  const [note, setNote] = useState('');
  const [err, setErr] = useState('');
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    const el = dlgRef.current;
    if (!el) return;
    if (item) {
      setNote('');
      setErr('');
      if (!el.open) el.showModal();
    } else if (el.open) {
      el.close();
    }
  }, [item?.id]);

  if (!item) {
    return <dialog ref={dlgRef} />;
  }

  const st = item.kind === 'booking' ? item.status : item.kind;
  const can = item.src === 'entry' && canAct(item);
  const rej = item.status === 'rejected';
  const cancelled = item.status === 'cancelled';

  async function handleDecide(approve) {
    const cleanNote = note.trim();
    if (!approve && !cleanNote) {
      setErr('Write a short note so the requester knows why.');
      return;
    }
    setBusy(true);
    setErr('');
    try {
      await onDecide(item, approve, cleanNote);
      setNote('');
      onClose();
    } catch (e) {
      setErr(e.message || 'Could not update request.');
    } finally {
      setBusy(false);
    }
  }

  return (
    <dialog ref={dlgRef} onCancel={onClose} aria-labelledby="dt-title">
      <div className="dlg">
        <div className="bar">
          <h3 id="dt-title" style={{ marginRight: 'auto' }}>
            {roomName(item.room)}
          </h3>
          <span className={`pill ${st}`}>{LABEL[st]}</span>
        </div>

        <dl className="facts">
          <dt>When</dt>
          <dd>
            {fmtDate(item.date)}, {fmtT(item.start)} to {fmtT(item.end)}
          </dd>
          {item.kind === 'booking' ? (
            <>
              <dt>Reason</dt>
              <dd>{item.reason || item.title || ''}</dd>
              {item.dept && (
                <>
                  <dt>Department</dt>
                  <dd>{item.dept}</dd>
                </>
              )}
              {item.people > 0 && (
                <>
                  <dt>People</dt>
                  <dd>{item.people}</dd>
                </>
              )}
            </>
          ) : (
            <>
              <dt>Label</dt>
              <dd>{item.title || item.reason || ''}</dd>
            </>
          )}
          {item.src === 'csv' ? (
            <>
              <dt>Source</dt>
              <dd>
                Schedule "{item.schedName || 'CSV'}", loaded by {nameOf(item.by)}
              </dd>
            </>
          ) : (
            <>
              <dt>{item.kind === 'booking' ? 'Requested by' : 'Set by'}</dt>
              <dd>
                {nameOf(item.by)}
                {item.at ? ` · ${fmtStamp(item.at)}` : ''}
              </dd>
            </>
          )}
        </dl>

        {item.kind === 'booking' && item.src === 'entry' && (
          <ol className="steps">
            <li className="done">
              <i>✓</i>
              <div>
                Requested
                <small>
                  {nameOf(item.by)} · {fmtStamp(item.at)}
                </small>
              </div>
            </li>
            {rej && item.rejStage === 'admin' ? (
              <li className="bad">
                <i>×</i>
                <div>
                  Rejected by admin
                  <small>
                    {nameOf(item.rejBy)} · {fmtStamp(item.rejAt)}
                    {item.rejNote ? ` · ${item.rejNote}` : ''}
                  </small>
                </div>
              </li>
            ) : (
              <li className={item.adminBy ? 'done' : item.status === 'pending_admin' ? 'now' : ''}>
                <i>{item.adminBy ? '✓' : '2'}</i>
                <div>
                  Admin approval
                  {(item.adminBy || item.status === 'pending_admin') && (
                    <small>
                      {item.adminBy
                        ? `${nameOf(item.adminBy)} · ${fmtStamp(item.adminAt)}${
                            item.adminNote ? ` · ${item.adminNote}` : ''
                          }`
                        : 'Waiting'}
                    </small>
                  )}
                </div>
              </li>
            )}
            {rej && item.rejStage === 'head' ? (
              <li className="bad">
                <i>×</i>
                <div>
                  Rejected by second approver
                  <small>
                    {nameOf(item.rejBy)} · {fmtStamp(item.rejAt)}
                    {item.rejNote ? ` · ${item.rejNote}` : ''}
                  </small>
                </div>
              </li>
            ) : (
              <li className={item.headBy ? 'done' : item.status === 'pending_head' ? 'now' : ''}>
                <i>{item.headBy ? '✓' : '3'}</i>
                <div>
                  {moizExists
                    ? 'Second approval (Moiz Ghadiali)'
                    : `Department head approval${item.dept ? ` (${item.dept})` : ''}`}
                  {(item.headBy || item.status === 'pending_head') && (
                    <small>
                      {item.headBy
                        ? `${nameOf(item.headBy)} · ${fmtStamp(item.headAt)}${
                            item.headNote ? ` · ${item.headNote}` : ''
                          }`
                        : moizExists
                        ? 'Waiting for Moiz Ghadiali'
                        : `Waiting for ${headsOf(item.dept).map((r) => r.name).join(', ') || 'an admin'}`}
                    </small>
                  )}
                </div>
              </li>
            )}
            {cancelled && (
              <li className="bad">
                <i>×</i>
                <div>
                  Cancelled
                  <small>
                    {nameOf(item.cancelBy)} · {fmtStamp(item.cancelAt)}
                  </small>
                </div>
              </li>
            )}
          </ol>
        )}

        {can && (
          <div className="form">
            <label className="full">
              Note (required when rejecting)
              <textarea maxLength={300} value={note} onChange={(e) => setNote(e.target.value)} />
            </label>
          </div>
        )}

        <p className="err" role="alert">
          {err}
        </p>

        <div className="actions">
          {item.src === 'entry' &&
            item.kind === 'booking' &&
            ACTIVE.includes(item.status) &&
            (isAdmin || item.by === meUser?.its) && (
              <ConfirmButton
                label="Cancel booking"
                className="btn"
                onConfirm={async () => {
                  await onCancel(item.id);
                  onClose();
                }}
              />
            )}
          {item.src === 'entry' && item.kind !== 'booking' && isAdmin && (
            <ConfirmButton
              label={item.kind === 'reserved' ? 'Remove reservation' : 'Remove block'}
              className="btn"
              onConfirm={async () => {
                await onDeleteEntry(item.id);
                onClose();
              }}
            />
          )}
          {item.src === 'csv' && isAdmin && (
            <ConfirmButton
              label="Remove this row"
              className="btn"
              onConfirm={async () => {
                await onDeleteCsvRow(item.sched, item.idx);
                onClose();
              }}
            />
          )}
          {can && (
            <>
              <button
                className="btn danger"
                type="button"
                disabled={busy}
                onClick={() => handleDecide(false)}
              >
                Reject
              </button>
              <button
                className="btn primary"
                type="button"
                disabled={busy}
                onClick={() => handleDecide(true)}
              >
                {item.status === 'pending_admin'
                  ? 'Approve as admin'
                  : moizExists
                  ? 'Approve (2nd factor · Moiz Ghadiali)'
                  : 'Approve as department head'}
              </button>
            </>
          )}
          <button className="btn" type="button" onClick={onClose}>
            Close
          </button>
        </div>
      </div>
    </dialog>
  );
}
