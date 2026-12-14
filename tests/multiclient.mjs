// ---------- headless multi-client test: a full room of 4 on one machine ----------
// Starts a local PeerJS broker and a static server, opens a host and 6 friends in headless Chromium
// (4 on mouse and keyboard, 1 phone with touch, 1 with a fake Xbox controller), checks a full room turns
// an 8th away, starts the match, and checks movement, knocked-over things and leaving all sync.
// Usage: npm test  (or: node tests/multiclient.mjs after npm run build). Screenshots land in tests/out/.
// Headless Chromium draws with SwiftShader (software), so expect ~10 fps: judge speed by draw calls, not fps.
import { createRequire } from 'node:module';
import { spawn } from 'node:child_process';
import { mkdirSync } from 'node:fs';
import { serve } from '../tools/serve.mjs';
const require = createRequire(import.meta.url);
let playwright; try { playwright = require('playwright'); } catch { playwright = await import('playwright'); }
const { chromium, devices } = playwright;

const PORT = 8099, BASE = `http://127.0.0.1:${PORT}/?nosplash=1&nofs=1&peerhost=127.0.0.1&peerport=9000&turn=off&test=1&calm=1&seed=7&hostwait=${25 * Math.max(1, +process.env.TEST_SLOW || 1)}`, CODE = 'TESTQ';
mkdirSync('tests/out', { recursive: true });
const peer = spawn(process.execPath, ['tools/peerserver.cjs'], { stdio: 'ignore' });
const http = serve('dist', PORT);
await new Promise(r => setTimeout(r, 800));

const results = []; const ok = (name, pass, info = '') => { results.push({ name, pass }); console.log(`${pass ? 'PASS' : 'FAIL'}  ${name}${info ? '  (' + info + ')' : ''}`); };
const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--autoplay-policy=no-user-gesture-required'] });
// CI runners draw slower than a desktop: TEST_SLOW=3 gives every wait three times as long
const SLOW = Math.max(1, +process.env.TEST_SLOW || 1);
const errors = [];
async function open(name, url, ctxOpts = {}, init) {
  const ctx = await browser.newContext({ viewport: { width: 960, height: 540 }, ...ctxOpts });
  // Low quality on every test page: seven software-rendered pages on one machine is a lot
  await ctx.addInitScript(() => { if (!localStorage.getItem('nk-quality')) localStorage.setItem('nk-quality', 'low'); });
  if (init) await ctx.addInitScript(init);
  const page = await ctx.newPage(); page.on('pageerror', e => errors.push(`${name}: ${e.message}`));
  await page.goto(url, { timeout: 60000 * SLOW });
  try { await page.waitForFunction(() => window.KIT && KIT.net, null, { timeout: 30000 * SLOW }); } catch { } // let each page finish loading before the next opens
  return page;
}
// at a few frames a second, waiting for a button to sit still can take longer than the click is worth
const CLICK = { force: true, timeout: 30000 * SLOW };
const kit = (page, fn, arg) => page.evaluate(fn, arg);
const waitFor = async (page, fn, arg, ms = 45000) => { try { await page.waitForFunction(fn, arg, { timeout: ms * SLOW, polling: 200 }); return true; } catch { return false; } };

try {
  // ---- host and 3 friends: a keyboard, a controller and a phone ----
  const host = await open('host', `${BASE}&autohost=1&name=Host&code=${CODE}`);
  ok('Host opens a room with a code', await waitFor(host, c => window.KIT && KIT.net.code === c, CODE), CODE);
  const join = `${BASE}&room=${CODE}&autojoin=1`;
  // a fake Xbox controller: the test pushes its left stick through window.__pad
  const padInit = () => { window.__pad = { axes: [0, 0, 0, 0], buttons: Array.from({ length: 17 }, () => ({ pressed: false, value: 0 })) }; navigator.getGamepads = () => [{ id: 'Xbox Wireless Controller (STANDARD GAMEPAD)', index: 0, connected: true, mapping: 'standard', axes: window.__pad.axes, buttons: window.__pad.buttons, timestamp: performance.now() }]; };
  const friends = [];
  friends.push(await open('kbm1', `${join}&name=Friend1`));
  const pad = await open('pad', `${join}&name=PadPal`, {}, padInit); friends.push(pad);
  const phone = await open('phone', `${join}&name=Phone`, { ...devices['Pixel 7 landscape'] }); friends.push(phone);
  const all = [host, ...friends];
  const roomFull = await Promise.all(all.map(p => waitFor(p, () => window.KIT && KIT.net.players.size === 4)));
  ok('All 4 players see a full room of 4 in the lobby', roomFull.every(Boolean), roomFull.map(Number).join(''));
  await host.screenshot({ path: 'tests/out/lobby-host.png' });

  // ---- a 5th is turned away: a heist crew is 4 ----
  const eighth = await open('fifth', `${join}&name=TooMany`);
  ok('A 5th player is told the room is full', await waitFor(eighth, () => /full/i.test(document.getElementById('nk-err').textContent)));
  await eighth.context().close();

  // ---- start ----
  await host.click('#nk-start', CLICK);
  const running = await Promise.all(all.map(p => waitFor(p, () => KIT.game.running && KIT.game.players.size === 4)));
  ok('Start puts every player in the yard with all 4 cats drawn', running.every(Boolean), running.map(Number).join(''));

  // ---- keyboard: Friend1 holds W ----
  const f1 = friends[0], f1id = await kit(f1, () => KIT.net.myId);
  const seen = id => kit(host, id => { const P = KIT.game.players.get(id); return P && P.last ? [P.last.x, P.last.z] : null; }, f1id);
  // hold W until the player has walked 1.5 m on their own screen, however slow the machine draws
  const own = () => kit(f1, () => { const f = KIT.game.me.feet(); return [f.x, f.z]; });
  await waitFor(host, id => { const P = KIT.game.players.get(id); return !!(P && P.last); }, f1id); // the host has this player's first state
  const before = await seen(), own0 = await own(); await f1.bringToFront(); await f1.keyboard.down('KeyW');
  await waitFor(f1, o => { const f = KIT.game.me.feet(); return Math.hypot(f.x - o[0], f.z - o[1]) > 1.5; }, own0);
  const diag = await kit(f1, () => [document.activeElement && document.activeElement.tagName, document.hasFocus(), [...KIT.input._keys].join('+')].join(' '));
  const own1 = await own(); await f1.keyboard.up('KeyW');
  await waitFor(host, ([id, b]) => { const P = KIT.game.players.get(id); return P && P.last && b && Math.hypot(P.last.x - b[0], P.last.z - b[1]) > 1; }, [f1id, before]); await f1.waitForTimeout(600 * SLOW);
  const after = await seen(); const moved = before && after ? Math.hypot(after[0] - before[0], after[1] - before[1]) : 0;
  ok('A keyboard player walks and the host sees them move', moved > 1, `${moved.toFixed(2)} m; own ${Math.hypot(own1[0] - own0[0], own1[1] - own0[1]).toFixed(2)} m; ${diag}`);
  // and a third player sees it through the host's snapshots
  const f2view = await kit(friends[1], id => { const P = KIT.game.players.get(id); return P ? [P.g.position.x, P.g.position.z] : null; }, f1id);
  ok('Other players see that move through the host', f2view && Math.hypot(f2view[0] - after[0], f2view[1] - after[1]) < 0.6);

  // ---- controller: push the left stick forward ----
  const p0 = await kit(pad, () => { const f = KIT.game.me.feet(); return [f.x, f.z]; });
  await pad.bringToFront(); await kit(pad, () => { window.__pad.axes[1] = -1; }); await pad.waitForTimeout(3000 * SLOW); await kit(pad, () => { window.__pad.axes[1] = 0; });
  const p1 = await kit(pad, () => { const f = KIT.game.me.feet(); return [f.x, f.z]; });
  ok('An Xbox controller stick walks the player', Math.hypot(p1[0] - p0[0], p1[1] - p0[1]) > 1, `${Math.hypot(p1[0] - p0[0], p1[1] - p0[1]).toFixed(2)} m, device ${await kit(pad, () => KIT.input.device)}`);
  await kit(pad, () => { window.__pad.buttons[0].pressed = true; });
  const padJump = await waitFor(pad, () => KIT.game.me.vy > 0 || !KIT.game.me.grounded, null, 5000); await kit(pad, () => { window.__pad.buttons[0].pressed = false; });
  ok('The A button jumps', padJump);

  // ---- phone: touch stick and the JUMP button ----
  ok('A phone shows the touch controls', await kit(phone, () => document.getElementById('nk-touch').classList.contains('on') && document.body.dataset.device === 'touch'));
  const cdp = await phone.context().newCDPSession(phone);
  const t0 = await kit(phone, () => { const f = KIT.game.me.feet(); return [f.x, f.z]; });
  const tp = (type, x, y) => cdp.send('Input.dispatchTouchEvent', { type, touchPoints: type === 'touchEnd' ? [] : [{ x, y, id: 1 }] });
  await tp('touchStart', 150, 300); for (let i = 1; i <= 6; i++) { await tp('touchMove', 150, 300 - i * 10); await phone.waitForTimeout(30 * SLOW); }
  await phone.waitForTimeout(1500 * SLOW); await tp('touchEnd');
  const t1 = await kit(phone, () => { const f = KIT.game.me.feet(); return [f.x, f.z]; });
  ok('The touch stick walks the player', Math.hypot(t1[0] - t0[0], t1[1] - t0[1]) > 1, Math.hypot(t1[0] - t0[0], t1[1] - t0[1]).toFixed(2) + ' m');
  await phone.screenshot({ path: 'tests/out/phone.png' });

  // ---- things on the counters: the host knocks one off, everyone sees it land in the same place ----
  const ki = await kit(host, () => KIT.game.crates.findIndex(c => !c.K.brk)); // something that bounces rather than shatters
  await kit(host, i => KIT.game.crates[i].body.applyImpulse({ x: 0, y: 0.5, z: 0.4 }, true), ki); await host.waitForTimeout(1000 * SLOW);
  await waitFor(host, i => { const v = KIT.game.crates[i].body.linvel(); return Math.hypot(v.x, v.y, v.z) < 0.02; }, ki, 10000); await host.waitForTimeout(800 * SLOW); // until it settles
  const hc = await kit(host, i => { const t = KIT.game.crates[i].body.translation(); return [t.x, t.y, t.z]; }, ki);
  const cc = await kit(phone, i => { const t = KIT.game.crates[i].m.position; return [t.x, t.y, t.z]; }, ki);
  const cd = Math.hypot(hc[0] - cc[0], hc[1] - cc[1], hc[2] - cc[2]);
  ok('Things the host simulates land in the same place for everyone', cd < 0.3, cd.toFixed(3) + ' m apart');

  // ---- quality and draw calls ----
  await kit(host, () => KIT.quality.set('high')); await host.waitForTimeout(500 * SLOW);
  const draws = await kit(host, () => new Promise(res => requestAnimationFrame(() => res(KIT.game.lastDraws ?? null))));
  ok('Quality switches to High on request', (await kit(host, () => KIT.quality.level)) === 'high', draws != null ? draws + ' draw calls' : '');
  await host.screenshot({ path: 'tests/out/match-host.png' });

  // ---- HUD, settings, pause ----
  const hudOk = await Promise.all(all.map(p => kit(p, () => !document.getElementById('nk-hudkit').classList.contains('hide') && document.querySelectorAll('.nk-bar').length >= 3 && document.querySelectorAll('#ak-lives i:not(.gone)').length === 9 && !!document.querySelector('.nk-cstrip b'))));
  ok('Every player sees nine lives, the zoomies, noise and trick bars and a compass', hudOk.every(Boolean), hudOk.map(Number).join(''));
  const f2 = friends[0]; await f2.bringToFront(); await f2.keyboard.press('Escape');
  ok('Esc opens the pause menu', await waitFor(f2, () => !document.getElementById('nk-pause').classList.contains('hide'), null, 10000));
  await f2.click('#nk-psettings', CLICK);
  await f2.waitForSelector('#nk-settings input[data-k="fov"]', { timeout: 15000 * SLOW }); // slow runners draw the panel a few frames later
  await f2.$eval('#nk-settings input[data-k="fov"]', e => { e.value = 90; e.dispatchEvent(new Event('input', { bubbles: true })); });
  ok('Changing field of view in Settings changes the camera', await kit(f2, () => KIT.game.cam.fov === 90 && JSON.parse(localStorage.getItem('nk-settings')).fov === 90));
  await f2.click('#nk-settings [data-close]', CLICK); await f2.click('#nk-resume', CLICK);
  ok('Done and Resume go back to the match', await kit(f2, () => !document.getElementById('nk-settings') && document.getElementById('nk-pause').classList.contains('hide')));
  // controller: Menu opens pause, B closes it
  // hold a button for at least 3 drawn frames, then let go for 3: a controller is read once a frame
  const frames = (p, n) => kit(p, n => new Promise(r => { const f = () => --n <= 0 ? r() : requestAnimationFrame(f); requestAnimationFrame(f); }), n);
  const press = async (i) => { await kit(pad, i => { window.__pad.buttons[i].pressed = true; }, i); await frames(pad, 3); await kit(pad, i => { window.__pad.buttons[i].pressed = false; }, i); await frames(pad, 3); };
  await pad.bringToFront(); await press(9);
  const padPause = await kit(pad, () => !document.getElementById('nk-pause').classList.contains('hide') && !!document.querySelector('.nk-foc'));
  await press(1);
  ok('On a controller, Menu opens pause with a focus ring and B closes it', padPause && await kit(pad, () => document.getElementById('nk-pause').classList.contains('hide')));

  // ---- the heist: crew, the owner, a life lost, a ghost, a purr, the can, the getaway ----
  const hostId = await kit(host, () => KIT.net.myId);
  const crew = await kit(phone, () => Object.values(KIT.game.test.S().crew).sort().join(''));
  ok('Every player has a different cat', crew === '0123', crew);
  await kit(f1, id => KIT.net.send({ t: 'pick', k: KIT.game.test.S().crew[id] }), hostId); await f1.waitForTimeout(600 * SLOW);
  ok('A cat that is taken cannot be picked twice', (await kit(host, () => Object.values(KIT.game.test.S().crew).sort().join(''))) === '0123');
  // the host's cat meows beside the bed: the owner wakes, spots it in the lamp light and scoops it up
  await host.bringToFront();
  await kit(host, () => { const G = KIT.game, H = G.test.H(), r = H.rooms[H.bed.room]; G.calm = false; G.test.tp(H.nightstand.x + (H.nightstand.x < r.x ? 0.5 : -0.5), r.y + 0.02, r.z + 0.9); });
  await host.waitForTimeout(500 * SLOW); await host.keyboard.press('KeyQ');
  ok('A meow beside the bed wakes the owner', await waitFor(host, () => KIT.game.test.owner().st !== 'sleep', null, 20000), await kit(host, () => KIT.game.test.owner().st));
  const caught = await waitFor(host, id => !!KIT.game.test.S().ghosts[id], hostId, 90000); await kit(host, () => { KIT.game.calm = true; });
  ok('The owner catches the cat: it turns into a ghost', caught && await kit(host, () => KIT.game.ghost), await kit(host, () => KIT.game.test.owner().st));
  const lives = await Promise.all(all.map(p => waitFor(p, () => document.querySelectorAll('#ak-lives i:not(.gone)').length === 8, null, 10000)));
  ok('The crew loses one of its nine shared lives, on every screen', lives.every(Boolean), lives.map(Number).join(''));
  await host.screenshot({ path: 'tests/out/ghost-host.png' });
  // a friend purrs the ghost back
  const gp = await kit(host, () => [KIT.game.gp.x, KIT.game.gp.y, KIT.game.gp.z]);
  await f1.bringToFront(); await kit(f1, g => KIT.game.test.tp(g[0] + 0.35, g[1] - 0.2, g[2]), gp); await f1.waitForTimeout(600 * SLOW); await f1.keyboard.down('KeyF');
  const back = await waitFor(host, id => !KIT.game.test.S().ghosts[id] && !KIT.game.ghost, hostId, 90000); await f1.keyboard.up('KeyF');
  ok('A friend holding purr beside the ghost brings it back, once', back && await kit(host, id => KIT.game.test.S().used[id] === 1, hostId));
  // the host grabs the Golden Tuna Can: the house wakes up
  await host.bringToFront();
  await kit(host, () => { const t = KIT.game.test.H().treat; KIT.game.test.tp(t.x, t.y + 0.02, t.z); }); await host.waitForTimeout(700 * SLOW); await host.keyboard.press('KeyV');
  const grabbed = await waitFor(phone, id => { const S = KIT.game.test.S(); return S.carrier === id && S.alert && S.lamps.every(Boolean); }, hostId, 15000);
  ok('Grabbing the Golden Tuna Can wakes the house: every lamp comes on, for everyone', grabbed);
  // out through the cat flap with it
  await kit(host, () => { const H = KIT.game.test.H(); KIT.game.test.tp(H.flap.x, 0.05, H.exitZ - 1); });
  const res = await Promise.all(all.map(p => waitFor(p, () => document.querySelectorAll('#nk-results tbody tr').length === 4, null, 15000)));
  ok('Carrying the can out to the yard wins the heist, and every player sees the results', res.every(Boolean), res.map(Number).join(''));
  ok('The results say the can is ours and count the lives left', await kit(f1, () => /ours/i.test(document.querySelector('#nk-results h1').textContent) && /8 lives left/.test(document.querySelector('#nk-results .nk-lbl').textContent)), await kit(f1, () => document.querySelector('#nk-results .nk-lbl').textContent));
  await host.screenshot({ path: 'tests/out/results.png' }); await phone.screenshot({ path: 'tests/out/results-phone.png' });
  await host.waitForTimeout(900 * SLOW); await host.click('#nk-results [data-v="again"]', CLICK);
  const again = await Promise.all(all.map(p => waitFor(p, () => { const S = KIT.game.test.S(); return !document.getElementById('nk-results') && S.streak === 1 && S.lives === 8 && !S.over && !S.carrier && KIT.game.crates.length > 5; }, null, 20000)));
  ok('Play again builds the next house for everyone and keeps the lives left', again.every(Boolean), again.map(Number).join(''));

  // ---- leaving ----
  await phone.context().close();
  ok('When a player closes the tab the host and others drop them', await waitFor(host, () => KIT.net.players.size === 3 && KIT.game.players.size === 3) && await waitFor(friends[0], () => KIT.game.players.size === 3));
  // ---- the host crashes: players are told once the host has been silent for hostwait (12 s for real, longer here as SwiftShader stalls) ----
  const hostCdp = await host.context().newCDPSession(host); hostCdp.send('Page.crash').catch(() => { });
  ok('When the host crashes, players are told the connection dropped', await waitFor(friends[0], () => !KIT.net.online, 45000));
} catch (e) { ok('Test run finished without crashing', false, e.message); }

ok('No page threw an error', errors.length === 0, errors.slice(0, 3).join(' | '));
await browser.close(); http.close(); peer.kill();
const failed = results.filter(r => !r.pass).length;
console.log(`\n${results.length - failed} of ${results.length} passed`);
process.exit(failed ? 1 : 0);
