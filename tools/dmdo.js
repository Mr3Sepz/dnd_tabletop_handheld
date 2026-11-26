// DM-Aktionen für Tests: node tools/dmdo.js <befehl>
const { dm } = require('./dmlib');
const cmd = process.argv[2];
dm().then(async (c) => {
  const s = c.state;
  const sc = s.scenes.find((x) => x.id === s.activeSceneId);
  if (cmd === 'night') {
    await c.act({ type: 'scene.update', id: sc.id, patch: { night: true } });
    await c.act({ type: 'light.add', sceneId: sc.id, light: { points: [385, 525, 455, 525, 525, 560], r: 120 } });
    await c.act({ type: 'light.add', sceneId: sc.id, light: { points: [1015, 385], r: 90 } });
  } else if (cmd === 'rotate') {
    await c.act({ type: 'scene.rotate', id: sc.id, dir: 1 });
  } else if (cmd === 'chat') {
    await new Promise((r) => c.s.emit('chat.send', { to: [1], text: 'Psst, Aria: du hörst etwas hinter dem Wagen.' }, r));
  } else if (cmd === 'damage') {
    await c.act({ type: 'hp.apply', mode: 'damage', amount: 20, targets: [{ kind: 'character', id: s.characters[0].id }] });
  } else if (cmd === 'next') {
    await c.act({ type: 'initiative.next' });
  } else if (cmd === 'release') {
    await c.act({ type: 'seat.release', seat: 1 });
  } else if (cmd === 'scene2') {
    const r = await c.act({ type: 'scene.create', name: 'Höhle' });
    await c.act({ type: 'scene.activate', id: r.id });
  }
  await new Promise((r) => setTimeout(r, 200));
  c.close();
  process.exit(0);
});
