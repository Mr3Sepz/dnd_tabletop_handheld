// Legt ein Testszenario an: Waldweg mit Nebel, zwei Spielercharaktere, Goblins, Wolf, Initiative, Quests, Weltkarte.
const fs = require('fs');
const path = require('path');
const { dm, URL, REPO } = require('./dmlib');
const ART = path.join(REPO, 'test/art');
const sizes = { 'aria.png': [300, 300], 'borin.png': [300, 300], 'goblin.png': [300, 300], 'kael.png': [300, 300], 'wolf.png': [300, 300], 'waldweg.jpg': [1540, 980], 'weltkarte.jpg': [1600, 1100], 'wagen.png': [280, 140] };

async function upload(session, file, folder) {
  const [w, h] = sizes[file];
  const type = file.endsWith('.png') ? 'image/png' : 'image/jpeg';
  const r = await fetch(`${URL}/api/assets?name=${file.split('.')[0]}&w=${w}&h=${h}&folder=${folder}`, {
    method: 'POST', headers: { 'content-type': type, 'x-session': session }, body: fs.readFileSync(path.join(ART, file)) });
  return (await r.json()).id;
}

(async () => {
  const c = await dm();
  const A = {};
  for (const [f, folder] of [['aria.png', 'characters'], ['borin.png', 'characters'], ['goblin.png', 'characters'], ['wolf.png', 'characters'], ['waldweg.jpg', 'maps'], ['weltkarte.jpg', 'maps'], ['wagen.png', 'objects']]) A[f.split('.')[0]] = await upload(c.session, f, folder);
  await new Promise((r) => setTimeout(r, 200));
  const sc = c.state.scenes[0];
  await c.act({ type: 'scene.update', id: sc.id, patch: { name: 'Waldweg', background: { assetId: A.waldweg }, grid: { size: 70, enabled: true } } });
  const [ch1, ch2] = c.state.characters;
  await c.act({ type: 'character.update', id: ch1.id, patch: {
    name: 'Aria', portraitAssetId: A.aria, hp: { max: 24, cur: 17, temp: 3 }, level: 3,
    abilities: { str: 8, dex: 16, con: 12, int: 14, wis: 13, cha: 10 }, saveProf: { dex: true, int: true },
    skills: { stealth: 2, acrobatics: 1, perception: 1, investigation: 1 },
    stats: [{ label: 'RK', value: '15' }, { label: 'Initiative', value: '+3' }, { label: 'Bewegung', value: '30 ft' }],
    slots: [{ level: 1, max: 4, marks: [true, false, false, false] }, { level: 2, max: 2 }],
    counters: [{ name: 'Glücksmomente', max: 3, cur: 2 }],
    coins: { pp: 0, gp: 37, sp: 12, cp: 5 }, inventory: 'Seil (50 ft)\nDiebeswerkzeug\n2 Heiltränke\nKarte des Waldes',
    weapons: [{ name: 'Kurzbogen', attack: '+5', damage: '1d6+3 Stich', ammo: { cur: 18, max: 20, name: 'Pfeile' } }, { name: 'Dolch', attack: '+5', damage: '1d4+3' }],
    spells: [{ name: 'Feuerpfeil', attack: '+4', damage: '1d10', range: '120 ft' }, { name: 'Magisches Geschoss', attack: '', damage: '3d4+3', range: '120 ft' }],
    privateNotes: 'Borin schuldet mir 5 GM.' } });
  await c.act({ type: 'character.update', id: ch2.id, patch: { name: 'Borin', portraitAssetId: A.borin, hp: { max: 31, cur: 31 } } });
  await c.act({ type: 'conditions.set', target: { kind: 'character', id: ch1.id }, conditions: [{ key: 'blessed' }] });
  await c.act({ type: 'token.create', sceneId: sc.id, token: { kind: 'player', refId: ch1.id, ownerSeat: 1, name: 'Aria', assetId: A.aria, x: 385, y: 525, color: '#3c7dd9' } });
  await c.act({ type: 'token.create', sceneId: sc.id, token: { kind: 'player', refId: ch2.id, ownerSeat: 2, name: 'Borin', assetId: A.borin, x: 455, y: 525, color: '#8a6d3b' } });
  const gob = await c.act({ type: 'npc.create', name: 'Goblin' });
  await c.act({ type: 'npc.update', id: gob.id, patch: { portraitAssetId: A.goblin, hp: { max: 7, cur: 7 } } });
  const sp = await c.act({ type: 'npc.spawn', sceneId: sc.id, npcId: gob.id, count: 3, x: 1015, y: 385, style: 'color' });
  const wolf = await c.act({ type: 'npc.create', name: 'Wolf' });
  await c.act({ type: 'npc.update', id: wolf.id, patch: { portraitAssetId: A.wolf, hp: { max: 11, cur: 3 } } });
  await c.act({ type: 'npc.spawn', sceneId: sc.id, npcId: wolf.id, count: 1, x: 1225, y: 805 });
  // Versteckter Ork (darf beim Spieler nicht ankommen)
  await c.act({ type: 'token.create', sceneId: sc.id, token: { kind: 'marker', name: 'Geheimer Ork', x: 245, y: 245, hidden: true, color: '#aa0000' } });
  await c.act({ type: 'drawing.create', sceneId: sc.id, drawing: { type: 'image', assetId: A.wagen, x: 700, y: 560, w: 280, h: 140, rotation: 10 } });
  await c.act({ type: 'drawing.create', sceneId: sc.id, drawing: { type: 'rect', x: 560, y: 210, w: 140, h: 140, stroke: '#8b2e1f', strokeWidth: 4, fill: null } });
  await c.act({ type: 'drawing.create', sceneId: sc.id, drawing: { type: 'line', x: 100, y: 700, points: [0, 0, 80, -40, 160, 10, 240, -20], stroke: '#1f4f99', strokeWidth: 6 } });
  // Nebel: alles verdeckt, Weg aufgedeckt
  await c.act({ type: 'fog.reset', sceneId: sc.id });
  await c.act({ type: 'fog.add', sceneId: sc.id, shape: { op: 'reveal', type: 'rect', x: 140, y: 280, w: 1100, h: 500 } });
  await c.act({ type: 'fog.add', sceneId: sc.id, shape: { op: 'reveal', type: 'circle', x: 1225, y: 805, r: 150 } });
  await c.act({ type: 'fog.add', sceneId: sc.id, shape: { op: 'reveal', type: 'stroke', points: [140, 700, 400, 700, 560, 900], r: 60 } });
  // Initiative
  await c.act({ type: 'initiative.add', kind: 'character', refId: ch1.id, value: 17 });
  await c.act({ type: 'initiative.add', kind: 'character', refId: ch2.id, value: 9 });
  await c.act({ type: 'initiative.addGroup', name: 'Goblins', refIds: sp.created.map((x) => x.npcId), value: 12 });
  await c.act({ type: 'initiative.add', kind: 'npc', refId: wolf.id, value: 14 });
  await c.act({ type: 'initiative.sort' });
  await c.act({ type: 'effect.add', name: 'Segen', rounds: 10 });
  await c.act({ type: 'effect.add', name: 'Trank der Stärke', rounds: 5, target: { kind: 'character', id: ch1.id }, ability: 'str', delta: 4 });
  // Tagebuch, Notizen, Weltkarte
  const q = await c.act({ type: 'quest.add', title: 'Den Händler Gernot finden' });
  await c.act({ type: 'quest.update', id: q.id, patch: { text: 'Zuletzt gesehen am Waldweg nach Eichenfurt.' } });
  const q2 = await c.act({ type: 'quest.add', title: 'Wagen reparieren' });
  await c.act({ type: 'quest.update', id: q2.id, patch: { done: true } });
  await c.act({ type: 'party.update', patch: { notes: 'Gernot schuldet der Gilde 200 GM.\nPasswort am Tor: "Eichenlaub"' } });
  await c.act({ type: 'world.setMap', assetId: A.weltkarte });
  await c.act({ type: 'world.pin.add', x: 0.42, y: 0.55, name: 'Eichenfurt' });
  await c.act({ type: 'world.pin.add', x: 0.63, y: 0.31, name: 'Ruine am Hang' });
  await c.act({ type: 'dice.roll', expr: '1d20+3', label: 'Initiative' });
  c.s.emit('chat.send', { to: 'all', text: 'Willkommen am Waldweg! Ihr hört Rascheln im Gebüsch.' }, () => {});
  await new Promise((r) => setTimeout(r, 300));
  console.log('Seed fertig. Szene', sc.id);
  c.close();
})().catch((e) => { console.error(e); process.exit(1); });
