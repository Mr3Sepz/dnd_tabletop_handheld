// Prüft nach tests/actions.lua den Spielstand aus DM-Sicht.
const { dm } = require('./dmlib');
dm().then(async (c) => {
  const s = c.state;
  const sc = s.scenes.find((x) => x.id === s.activeSceneId);
  const aria = s.characters.find((x) => x.seat === 1);
  const tok = sc.tokens.find((t) => t.ownerSeat === 1);
  const checks = {
    'Figur bewegt (525,595)': `${tok.x},${tok.y}`,
    'Schablone gelegt': sc.drawings.filter((d) => d.type === 'template').map((d) => `${d.shape} ${d.sizeFt}ft @${d.x},${d.y} r${d.rotation} von Platz ${d.ownerSeat}`).join('; '),
    'HP (15)': aria.hp.cur,
    'Zustände': aria.conditions.map((x) => x.label).join(', '),
    'Platin (1)': aria.coins.pp,
    'Pfeile (17)': aria.weapons[0].ammo.cur,
    'Würfe': s.diceLog.map((d) => `${d.by}:${d.label}:${d.expr}=${d.total}`).join(' | '),
    'Effekte': s.effects.map((e) => `${e.name}(${e.endRound}, Platz ${e.ownerSeat})`).join(', '),
    'Quests': s.quests.map((q) => `${q.title}${q.done ? ' ✓' : ''}`).join(', '),
    'Pins': s.world.pins.map((p) => `${p.name}@${p.x.toFixed(2)},${p.y.toFixed(2)} by ${p.by}`).join(', '),
    'Spielername': s.seats[0].playerName,
  };
  for (const [k, v] of Object.entries(checks)) console.log(k.padEnd(26), v);
  c.close();
});
