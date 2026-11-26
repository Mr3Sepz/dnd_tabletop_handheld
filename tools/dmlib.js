// Entwicklungshelfer: als DM verbinden (nur am Host-Rechner ohne Passwort möglich).
const path = require('path');
const REPO = process.env.DND_REPO || path.resolve(__dirname, '../../dnd_tabletop');
const { io } = require(path.join(REPO, 'node_modules/socket.io-client'));
const URL = process.env.DND_URL || `http://127.0.0.1:${process.env.DND_PORT || 7788}`;

function dm() {
  return new Promise((resolve, reject) => {
    const s = io(URL, { transports: ['websocket'] });
    const c = { s, state: null, session: null };
    s.on('state', (st) => { c.state = st; });
    s.on('connect', () => s.emit('join', { mode: 'dm' }, (r) => {
      if (!r.ok) return reject(new Error(r.error));
      c.session = r.session;
      setTimeout(() => resolve(c), 150);
    }));
    c.act = (a) => new Promise((res, rej) => s.emit('action', a, (r) => (r.ok ? res(r.result || {}) : rej(new Error(`${a.type}: ${r.error}`)))));
    c.close = () => s.close();
  });
}
module.exports = { dm, URL, REPO };
