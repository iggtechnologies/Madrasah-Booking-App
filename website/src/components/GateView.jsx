import React, { useState } from 'react';

export function GateView({ apiUrl, onSaveApiUrl, onAuth, callApi, toast }) {
  const [its, setIts] = useState('');
  const [pass, setPass] = useState('');
  const [confirm, setConfirm] = useState('');
  const [setupMode, setSetupMode] = useState(false);
  const [invitedName, setInvitedName] = useState(null);
  const [err, setErr] = useState('');
  const [busy, setBusy] = useState(false);
  const [urlInput, setUrlInput] = useState(apiUrl);

  async function handleSubmit(ev) {
    ev.preventDefault();
    const cleanIts = its.trim();
    if (!/^\d{8}$/.test(cleanIts)) {
      setErr('Enter your 8-digit ITS number.');
      return;
    }
    setErr('');
    setBusy(true);
    try {
      let res;
      if (setupMode) {
        if (pass.length < 6) {
          setErr('Password must be at least 6 characters.');
          return;
        }
        if (pass !== confirm) {
          setErr('Passwords do not match.');
          return;
        }
        res = await callApi('POST', '/api/auth/setup-password', { its: cleanIts, password: pass });
      } else {
        if (!pass) {
          const check = await callApi('GET', `/api/auth/check/${cleanIts}`);
          if (check.needsPasswordSetup) {
            setSetupMode(true);
            setInvitedName(check.name || null);
            return;
          }
          setErr('Enter your password.');
          return;
        }
        res = await callApi('POST', '/api/auth/login', { its: cleanIts, password: pass });
      }
      setPass('');
      setConfirm('');
      setIts('');
      setSetupMode(false);
      await onAuth(res);
    } catch (e) {
      if (e.code === 'NEEDS_SETUP') {
        setSetupMode(true);
        setErr('First-time login: set a personal password (at least 6 characters).');
      } else {
        setErr(e.message || 'Sign in failed.');
      }
    } finally {
      setBusy(false);
    }
  }

  return (
    <section>
      <form className="card gate" onSubmit={handleSubmit}>
        <h3>{setupMode ? 'Set your password' : 'Sign in with your ITS'}</h3>
        <p className="hint">
          {setupMode
            ? `Welcome${invitedName ? `, ${invitedName}` : ''}. Create a personal password (min 6 characters).`
            : 'Only people on the access list can use this app. Your user name is your ITS number.'}
        </p>
        <div className="form">
          <label className="grow">
            ITS number
            <input
              type="text"
              inputMode="numeric"
              maxLength={8}
              autoComplete="username"
              value={its}
              onChange={(e) => {
                setIts(e.target.value);
                if (setupMode) setSetupMode(false);
              }}
            />
          </label>
          <label className="grow">
            {setupMode ? 'New password (min 6 chars)' : 'Password'}
            <input
              type="password"
              autoComplete={setupMode ? 'new-password' : 'current-password'}
              value={pass}
              onChange={(e) => setPass(e.target.value)}
            />
          </label>
          {setupMode && (
            <label className="full">
              Confirm password
              <input
                type="password"
                autoComplete="new-password"
                value={confirm}
                onChange={(e) => setConfirm(e.target.value)}
              />
            </label>
          )}
        </div>
        <p className="err" role="alert">
          {err}
        </p>
        <div className="actions">
          {setupMode && (
            <button
              className="btn"
              type="button"
              onClick={() => {
                setSetupMode(false);
                setErr('');
              }}
            >
              Back
            </button>
          )}
          <button className="btn primary" type="submit" disabled={busy}>
            {busy ? 'Please wait…' : setupMode ? 'Set password & Sign in' : 'Sign in'}
          </button>
        </div>
        <details className="hint" style={{ marginTop: 6 }}>
          <summary style={{ cursor: 'pointer' }}>Server settings</summary>
          <div className="form" style={{ marginTop: 8 }}>
            <label className="grow">
              Backend API URL
              <input
                type="text"
                value={urlInput}
                onChange={(e) => setUrlInput(e.target.value)}
                placeholder="https://meeting-room-booking-app-for-saifee.onrender.com"
              />
            </label>
            <button
              className="btn small"
              type="button"
              onClick={() => {
                onSaveApiUrl(urlInput);
                toast(`Server URL saved: ${urlInput.trim().replace(/\/+$/, '')}`);
              }}
            >
              Save
            </button>
          </div>
        </details>
      </form>
    </section>
  );
}
