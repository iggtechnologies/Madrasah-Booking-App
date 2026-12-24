export const pad = (n) => String(n).padStart(2, '0');
export const ds = (d) => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
export const pd = (s) => {
  const [a, b, c] = s.split('-').map(Number);
  return new Date(a, b - 1, c);
};
export const addDays = (s, n) => {
  const d = pd(s);
  d.setDate(d.getDate() + n);
  return ds(d);
};
export const mins = (t) => {
  const [a, b] = String(t || '').split(':').map(Number);
  return a * 60 + (b || 0);
};
export const fmtT = (t) => {
  const m = mins(t);
  const hh = Math.floor(m / 60) % 24;
  const mm = m % 60;
  return `${(hh % 12) || 12}:${pad(mm)}${hh < 12 ? ' AM' : ' PM'}`;
};
export const fmtDate = (s) =>
  pd(s).toLocaleDateString('en-IN', { weekday: 'short', day: 'numeric', month: 'short', year: 'numeric' });
export const fmtStamp = (t) =>
  t ? new Date(t).toLocaleString('en-IN', { day: 'numeric', month: 'short', hour: 'numeric', minute: '2-digit' }) : '';
export const today = () => ds(new Date());

export const DOW = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
export const DOWL = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
export const overlap = (a, b, c, d) => a < d && c < b;
export const ACTIVE = ['pending_admin', 'pending_head', 'approved'];

export const LABEL = {
  pending_admin: 'Awaiting admin',
  pending_head: 'Awaiting dept head',
  approved: 'Booked',
  rejected: 'Rejected',
  cancelled: 'Cancelled',
  reserved: 'Reserved',
  blocked: 'Blocked',
};

export const ROLE = {
  coordinator: 'Coordinator',
  head: 'Department head',
  admin: 'Admin',
};
