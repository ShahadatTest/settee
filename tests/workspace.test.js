const {test}=require('node:test'),assert=require('node:assert/strict'),M=require('../docs/workspace-model.js');
const catalog=['greenlight','geforcenow'].map(x=>require('../src/platforms/'+x+'.json'));
test('all pane layouts cover odd display dimensions',()=>{for(const layout of Object.keys(M.layouts)){const r=M.rects(3841,2161,{layout,ratio:40});assert.equal(r.length,M.layouts[layout]);assert.equal(r.reduce((a,p)=>a+p.width*p.height,0),3841*2161);for(const p of r)assert.ok(p.x+p.width<=3841&&p.y+p.height<=2161)}});
test('manifest supplies source defaults',()=>{assert.equal(M.defaults(catalog[0]).consoleId,'');assert.equal(M.defaults(catalog[1]).autoDetect,true)});
test('capability checks prevent duplicate or missing sources',()=>{const w={sources:[{id:'x',adapter:'greenlight'},{id:'g',adapter:'geforcenow'}]};assert.equal(M.launchError(w,{panes:['x','g']},catalog),'');assert.match(M.launchError(w,{panes:['x','x']},catalog),/simultaneous/);assert.match(M.launchError(w,{panes:['']},catalog),/Assign/)});

test('empty panes allowed when a source remains',()=>{const w={sources:[{id:'g',adapter:'geforcenow'}]};assert.equal(M.launchError(w,{panes:['','g']},catalog),'');assert.match(M.launchError(w,{panes:['','']},catalog),/Assign/)});
