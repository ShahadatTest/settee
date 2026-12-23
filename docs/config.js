/* Shared profile validation and geometry, independent of the DOM. */
(function(root,factory){if(typeof module==='object'&&module.exports){module.exports=factory()}else{root.SetteeConfig=factory()}})(typeof self!=='undefined'?self:this,function(){
'use strict';
const defaults=Object.freeze({schemaVersion:1,videoPlatform:'greenlight',gamePlatform:'geforcenow',xboxConsoleId:'',leftPercent:50,xboxSide:'left',borderlessXbox:true,autoDetectGame:true,timeoutMinutes:20});
function validate(input){
 if(!input||typeof input!=='object'||Array.isArray(input))throw new Error('Choose a JSON profile object.');
 const p={};for(const k of Object.keys(defaults))p[k]=Object.prototype.hasOwnProperty.call(input,k)?input[k]:defaults[k];
 if(p.schemaVersion!==1)throw new Error('Unsupported profile version.');
 if(p.videoPlatform!=='greenlight'||p.gamePlatform!=='geforcenow')throw new Error('Unsupported platform combination in this version.');
 if(typeof p.xboxConsoleId!=='string'||! /^(?:[a-fA-F0-9]{16})?$/.test(p.xboxConsoleId))throw new Error('Xbox console ID must be blank or 16 hexadecimal characters.');
 if(!Number.isInteger(p.leftPercent)||p.leftPercent<25||p.leftPercent>75)throw new Error('Left width must be 25–75 percent.');
 if(!['left','right'].includes(p.xboxSide))throw new Error('Select the Xbox side.');
 if(typeof p.borderlessXbox!=='boolean'||typeof p.autoDetectGame!=='boolean')throw new Error('Checkbox options must be booleans.');
 if(!Number.isInteger(p.timeoutMinutes)||p.timeoutMinutes<1||p.timeoutMinutes>60)throw new Error('Timeout must be a whole number between 1 and 60.');
 return p;
}
function layout(width,height,profile){
 if(!Number.isInteger(width)||!Number.isInteger(height)||width<1||height<1)throw new Error('Display must have positive integer dimensions.');
 const p=validate(profile),leftWidth=Math.floor(width*p.leftPercent/100);
 const pane=(w,x,side)=>({width:w,height,x,y:0,name:p.xboxSide===side?'Xbox':'GeForce NOW'});
 return {left:pane(leftWidth,0,'left'),right:pane(width-leftWidth,leftWidth,'right')};
}
function picture(width,height){const w=Math.min(width,Math.floor(height*16/9)),h=Math.min(height,Math.floor(w*9/16));return {width:w,height:h};}
return {defaults,validate,layout,picture};
});
