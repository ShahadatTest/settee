const {test}=require('node:test');
const assert=require('node:assert/strict');
const C=require('../docs/config.js');
test('valid default and optional console ID',()=>{assert.deepEqual(C.validate({}),C.defaults);assert.equal(C.validate({xboxConsoleId:'F4000C7189B1AD52'}).xboxConsoleId,'F4000C7189B1AD52')});
test('strict validation and unknown fields ignored',()=>{for(const p of [{schemaVersion:2},{leftPercent:'50'},{leftPercent:0},{xboxSide:'top'},{xboxConsoleId:'--fullscreen'},{timeoutMinutes:61},{autoDetectGame:'true'}])assert.throws(()=>C.validate(p));assert.equal(C.validate({command:'anything'}).command,undefined)});
test('4K default geometry',()=>{const l=C.layout(3840,2160,C.defaults);assert.deepEqual(l.left,{width:1920,height:2160,x:0,y:0,name:'Xbox'});assert.equal(l.right.x,1920);assert.deepEqual(C.picture(1920,2160),{width:1920,height:1080})});
test('swapped uneven width covers entire display',()=>{const l=C.layout(3441,1440,{xboxSide:'right',leftPercent:40});assert.equal(l.left.name,'GeForce NOW');assert.equal(l.right.name,'Xbox');assert.equal(l.left.width,1376);assert.equal(l.right.x,1376);assert.equal(l.left.width+l.right.width,3441)});
