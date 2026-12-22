const DEFAULT_ROOMS = [
  {
    id: 'maskan-zuyuf',
    name: 'Maskan Zuyuf',
    capacity: 2,
    order: 1,
    active: true,
    onlyDept: 'Umoor Taalimiyah',
    map: [
      { x: 0.745, y: 0.355 },
      { x: 0.885, y: 0.355 },
      { x: 0.885, y: 0.48 },
      { x: 0.745, y: 0.48 },
    ],
  },
  {
    id: 'saulat-room',
    name: 'Saulat Room',
    capacity: 50,
    order: 2,
    active: true,
    onlyDept: '',
    map: [
      { x: 0.175, y: 0.02 },
      { x: 0.295, y: 0.02 },
      { x: 0.43, y: 0.095 },
      { x: 0.43, y: 0.195 },
      { x: 0.175, y: 0.195 },
    ],
  },
  {
    id: 'hadeeqat-room-1',
    name: 'Hadeeqat Room 1',
    capacity: 25,
    order: 3,
    active: true,
    onlyDept: '',
    map: [
      { x: 0.175, y: 0.84 },
      { x: 0.305, y: 0.84 },
      { x: 0.305, y: 0.955 },
      { x: 0.175, y: 0.955 },
    ],
  },
  {
    id: 'hadeeqat-room-2',
    name: 'Hadeeqat Room 2',
    capacity: 25,
    order: 4,
    active: true,
    onlyDept: '',
    map: [
      { x: 0.175, y: 0.725 },
      { x: 0.305, y: 0.725 },
      { x: 0.305, y: 0.835 },
      { x: 0.175, y: 0.835 },
    ],
  },
  {
    id: 'library',
    name: 'Library',
    capacity: 10,
    order: 5,
    active: true,
    onlyDept: 'Umoor Taalimiyah',
    map: [
      { x: 0.415, y: 0.455 },
      { x: 0.545, y: 0.455 },
      { x: 0.545, y: 0.595 },
      { x: 0.415, y: 0.595 },
    ],
  },
];

const DEFAULT_SLOTS = [
  { start: '09:00', end: '10:00' },
  { start: '10:00', end: '11:00' },
  { start: '11:00', end: '12:00' },
  { start: '12:00', end: '13:00' },
  { start: '13:00', end: '14:00' },
  { start: '14:00', end: '15:00' },
  { start: '15:00', end: '16:00' },
  { start: '16:00', end: '17:00' },
  { start: '17:00', end: '18:00' },
  { start: '18:00', end: '19:00' },
  { start: '19:00', end: '20:00' },
  { start: '20:00', end: '21:00' },
];

const DEFAULT_DEPTS = ['General', 'Umoor Deeniyah', 'Umoor Taalimiyah'];

const DEFAULT_ROSTER = [
  {
    id: '12345678',
    name: 'Admin User',
    dept: 'General',
    role: 'admin',
    passwordHash: null,
    lastSignInAt: null,
  },
];

module.exports = {
  DEFAULT_ROOMS,
  DEFAULT_SLOTS,
  DEFAULT_DEPTS,
  DEFAULT_ROSTER,
};
