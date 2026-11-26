// Prüft nach tests/device_smoke.lua, ob die Aktionen vom Handheld beim Server angekommen sind.
const { dm } = require('./dmlib');
dm().then((c) => {
  const s = c.state;
  const sc = s.scenes.find((x) => x.id === s.activeSceneId);
  const aria = s.characters.find((x) => x.seat === 1);
  const tok = sc.tokens.find((t) => t.ownerSeat === 1);
  const checks = [
    ['Platz 1 belegt von "Geraetetest"', s.seats[0].taken && s.seats[0].playerName === 'Geraetetest', s.seats[0].playerName],
    ['Figur 1 Feld nach rechts (455,525)', tok && tok.x === 455 && tok.y === 525, tok && `${tok.x},${tok.y}`],
    ['Schablone von Platz 1', sc.drawings.some((d) => d.type === 'template' && d.ownerSeat === 1), sc.drawings.filter((d) => d.type === 'template').length],
    ['HP 16 (17 − 1)', aria.hp.cur === 16, aria.hp.cur],
    ['Initiativewurf von Aria', s.diceLog.some((d) => d.seat === 1 && d.label === 'Initiative'), s.diceLog.filter((d) => d.seat === 1).map((d) => `${d.label}=${d.total}`).join(', ')],
  ];
  let ok = true;
  for (const [name, pass, val] of checks) {
    console.log(`${pass ? 'OK  ' : 'FEHL'} ${name}  (ist: ${val})`);
    ok = ok && pass;
  }
  console.log(ok ? 'ALLES OK' : 'FEHLER GEFUNDEN');
  c.close();
  process.exit(ok ? 0 : 1);
});
