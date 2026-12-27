const{contextBridge,ipcRenderer:i,webUtils}=require('electron');
const c=n=>(...a)=>i.invoke(n,...a);
contextBridge.exposeInMainWorld('pc',{native:true,url:f=>'app://procut/media?p='+encodeURIComponent(f),
  pick:c('pick'),dropped:files=>i.invoke('bring',[...files].map(f=>webUtils.getPathForFile(f)).filter(Boolean)),bring:c('bring'),textFile:c('textFile'),
  projects:c('projects'),load:c('load'),save:c('save'),remove:c('remove'),music:c('music'),videos:c('videos'),info:c('info'),set:c('set'),folder:c('folder'),show:c('show'),open:c('open'),trash:c('trash'),
  freeName:c('freeName'),cacheGet:c('cacheGet'),alike:c('alike'),opened:c('opened'),cachePut:c('cachePut'),askSave:c('askSave'),saveStart:c('saveStart'),saveWrite:(f,p,d)=>i.invoke('saveWrite',f.id,p,d),saveEnd:(f,ok)=>i.invoke('saveEnd',f.id,ok),closeWait:c('closeWait'),bar:c('bar'),up:c('up'),snapshot:c('snapshot'),preview:c('preview'),sysFonts:c('sysFonts'),addFont:c('addFont'),myFonts:c('myFonts'),dropFont:files=>i.invoke('dropFont',[...files].map(f=>webUtils.getPathForFile(f)).filter(Boolean)),win:c('win'),closeNow:c('closeNow'),again:c('again'),calm:c('calm'),
  onCopy:f=>i.on('copy',(e,d)=>f(d)),onClosing:f=>i.on('closing',()=>f()),testDone:c('testDone'),testShot:c('testShot')});
