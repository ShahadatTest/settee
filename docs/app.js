'use strict';
const C=window.SetteeConfig, $=id=>document.getElementById(id);
function current(){return {schemaVersion:1,videoPlatform:'greenlight',gamePlatform:'geforcenow',xboxConsoleId:$('console-id').value.trim(),leftPercent:Number($('ratio').value),xboxSide:$('side').value,borderlessXbox:$('borderless').checked,autoDetectGame:$('detect').checked,timeoutMinutes:Number($('timeout').value)}}
function apply(p){$('console-id').value=p.xboxConsoleId;$('ratio').value=p.leftPercent;$('side').value=p.xboxSide;$('borderless').checked=p.borderlessXbox;$('detect').checked=p.autoDetectGame;$('timeout').value=p.timeoutMinutes;preview()}
function message(text,error=false){$('status').textContent=text;$('status').classList.toggle('error',error)}
function preview(){
 const p=current(),[w,h]=$('resolution').value.split('x').map(Number);$('ratio-value').value=p.leftPercent+'%';
 // Preview geometry is independent of invalid or incomplete launch options.
 const layout=C.layout(w,h,{...C.defaults,leftPercent:p.leftPercent,xboxSide:p.xboxSide});
 $('preview-display').style.aspectRatio=w+'/'+h;
 for(const side of ['left','right']){const pane=layout[side],pic=C.picture(pane.width,pane.height),box=$('preview-'+side);
 box.classList.toggle('xbox',pane.name==='Xbox');box.classList.toggle('gfn',pane.name!=='Xbox');
 box.style.width=100*pane.width/w+'%';$('picture-'+side).style.width=100*pic.width/pane.width+'%';
 $('name-'+side).textContent=pane.name;$('label-'+side).textContent=pane.name;$('dims-'+side).textContent=pane.width+' × '+pane.height;$('game-'+side).textContent='16:9 picture: '+pic.width+' × '+pic.height;
 }
}
$('config-form').addEventListener('input',preview);$('resolution').addEventListener('change',preview);
$('config-form').addEventListener('submit',e=>{e.preventDefault();try{const p=C.validate(current()),blob=new Blob([JSON.stringify(p,null,2)+'\n'],{type:'application/json'}),url=URL.createObjectURL(blob),a=document.createElement('a');a.href=url;a.download='settee.json';a.click();setTimeout(()=>URL.revokeObjectURL(url),2000);message('Profile downloaded. Import it with Configure Settee on Windows.');}catch(error){message(error.message,true)}});
$('reset').addEventListener('click',()=>{apply(C.defaults);message('Defaults restored.')});
$('import').addEventListener('change',async e=>{try{const file=e.target.files[0];if(!file)return;if(file.size>65536)throw new Error('Profile is too large.');apply(C.validate(JSON.parse((await file.text()).replace(/^\uFEFF/,''))));message('Profile loaded. Download to save your changes.')}catch(error){message(error.message,true)}finally{e.target.value=''}});
apply(C.defaults);
