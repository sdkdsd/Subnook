// Instantiate the actual service modules, replacing only operating-system APIs.
// All files are confined to a fresh synthetic test directory. No live notification,
// calendar, photo library, network, launcher or device service is contacted.
const assert=require('node:assert/strict');
const fs=require('node:fs');
const os=require('node:os');
const path=require('node:path');
const ts=require(process.env.SUBNOOK_TYPESCRIPT || 'typescript');

function sandbox(t) {
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'subnook-test-'));
  const releases=new Map(), pending=new Map(), open=new Set();
  const cfg={dir,permission:true,alerts:[],canceled:[],works:[],forms:[],response:null,
    device:{sdkApiVersion:18},managers:[],requested:[],events:[],selected:[],readMax:Infinity,writeMax:Infinity,failWrite:false,rejectPost:false};
  const inside=file=>{
    assert.equal(path.dirname(path.resolve(file)),dir,'test attempted a non-fixture file');
    return file;
  };
  const io={
    OpenMode:{CREATE:fs.constants.O_CREAT,WRITE_ONLY:fs.constants.O_WRONLY,READ_WRITE:fs.constants.O_RDWR,
      READ_ONLY:fs.constants.O_RDONLY,TRUNC:fs.constants.O_TRUNC},
    accessSync:f=>fs.existsSync(inside(f)),readTextSync:f=>fs.readFileSync(inside(f),'utf8'),
    copyFileSync:(a,b)=>fs.copyFileSync(inside(a),inside(b)),
    renameSync:(a,b)=>fs.renameSync(inside(a),inside(b)),unlinkSync:f=>fs.unlinkSync(inside(f)),
    statSync:fd=>fs.fstatSync(fd),
    listFileSync:f=>{assert.equal(f,dir);return fs.readdirSync(dir);},
    openSync(file,flags){
      const fd=fs.openSync(inside(file),flags,0o600);
      open.add(fd);
      return {fd,async lock(exclusive){
        assert.equal(exclusive,true);
        const previous=pending.get(file)||Promise.resolve();
        let release;
        const lock=new Promise(resolve=>release=resolve);
        releases.set(fd,release);
        pending.set(file,lock);
        await previous;
      },unlock(){releases.get(fd)?.();releases.delete(fd);}};
    },
    closeSync(file){
      const fd=file.fd;
      assert.ok(open.has(fd));
      releases.get(fd)?.();releases.delete(fd);
      fs.closeSync(fd);open.delete(fd);
    },
    readSync(fd,buf,opts={}){
      assert.equal(opts.offset,undefined,'sequential reads should use the current file pointer');
      return fs.readSync(fd,new Uint8Array(buf),0,Math.min(buf.byteLength,cfg.readMax),null);
    },
    writeSync(fd,value){
      if(cfg.failWrite) throw new Error('SIMULATED_NO_SPACE');
      const bytes=Buffer.from(value);
      return fs.writeSync(fd,bytes,0,Math.min(bytes.length,cfg.writeMax));
    },
    fsyncSync(fd){fs.fsyncSync(fd);}
  };
  t.after(()=>{
    const leaks=[...open];
    for(const fd of open) fs.closeSync(fd);
    fs.rmSync(dir,{recursive:true,force:true});
    assert.deepEqual(leaks,[],'file handles leaked');
  });
  const util={
    TextEncoder:class{encodeInto(text){return new TextEncoder().encode(text);}},
    TextDecoder:{create:(encoding,options)=>({decodeToString:data=>new TextDecoder(encoding,options).decode(data)})},
    Base64Helper:class{
      decodeSync(s){return new Uint8Array(Buffer.from(s,'base64'));}
      encodeToStringSync(bytes){return Buffer.from(bytes).toString('base64');}
    }
  };
  const picker={
    DocumentSaveOptions:class{},DocumentSelectOptions:class{},
    DocumentViewPicker:class{
      async save(options){cfg.saveOptions=options;return cfg.selected;}
      async select(options){cfg.selectOptions=options;return cfg.selected;}
    }
  };
  const workScheduler={
    obtainAllWorks:async()=>cfg.works,
    startWork:w=>cfg.works.push(w),
    stopWork(w,drop){assert.equal(drop,true);cfg.works=cfg.works.filter(z=>z.workId!==w.workId);}
  };
  const notificationManager={
    SlotType:{SERVICE_INFORMATION:1},ContentType:{NOTIFICATION_CONTENT_BASIC_TEXT:1},
    isNotificationEnabled:async()=>cfg.permission,requestEnableNotification:async()=>{cfg.ask=true;},
    publish:async req=>{if(cfg.rejectPost)throw new Error('DENIED');cfg.alerts.push(req);},
    cancel:async id=>cfg.canceled.push(id),cancelAll:async()=>cfg.canceled.push('all')
  };
  const wantAgent={OperationType:{START_ABILITY:1},WantAgentFlags:{UPDATE_PRESENT_FLAG:1},getWantAgent:async w=>w};
  const formBindingData={createFormBindingData:o=>JSON.parse(JSON.stringify(o))};
  const formProvider={openFormManager:want=>{if(cfg.failManager)throw new Error('unsupported');cfg.managers.push(want);},updateForm:async(id,data)=>cfg.forms.push({id,data})};
  const formInfo={FormParam:{IDENTITY_KEY:'id',DIMENSION_KEY:'size'},FormDimension:{Dimension_2_4:3,Dimension_4_4:4}};
  const http={RequestMethod:{GET:'GET'},HttpDataType:{STRING:'STRING'},createHttp:()=>({
    async request(url,options){cfg.requested.push({url,options});if(!cfg.response)throw new Error('offline');return cfg.response;},
    destroy(){cfg.destroyed=(cfg.destroyed||0)+1;}
  })};
  const calendarManager={EventType:{NORMAL:1},getCalendarManager:()=>({
    async editEvent(event){cfg.events.push(event);return cfg.events.length;}
  })};
  const photoAccessHelper={
    PhotoSelectOptions:class{},PhotoViewMIMETypes:{IMAGE_TYPE:'image/*'},
    PhotoViewPicker:class{
      async select(options){cfg.photoOptions=options;return {photoUris:cfg.selected};}
    }
  };
  const image={createImageSource:buf=>({
    async getImageInfo(){assert.ok(open.has(buf));return {size:cfg.dimensions};},
    async createPixelMap(opts){
      if(typeof buf==='number') {
        assert.ok(open.has(buf));
        cfg.decoded=opts;
        return {crop:async box=>{cfg.crop=box;},release:async()=>{cfg.pixelsReleased=true;}};
      }
      assert.equal(Buffer.from(buf).readUInt32BE(0),0x89504e47);
      if(cfg.rejectPng)throw new Error('BAD_IMAGE');
      return {release:async()=>{}};},
    release:async()=>{cfg.released=(cfg.released||0)+1;}
  }), createImagePacker:()=>({
    async packToData(pixels,opts){
      cfg.packed=opts;
      if(cfg.packError)throw new Error('FAIL_ENCODING');
      return Uint8Array.from(Buffer.from(cfg.png,'base64')).buffer;
    },
    release:async()=>{cfg.packerReleased=true;}
  })};
  const kits={
    '@kit.BasicServicesKit':{deviceInfo:cfg.device},'@kit.ArkTS':{util},'@kit.CoreFileKit':{fileIo:io,picker},'@kit.BackgroundTasksKit':{workScheduler,WorkSchedulerExtensionAbility:class{}},
    '@kit.AbilityKit':{wantAgent,UIAbility:class{},ConfigurationConstant:{ColorMode:{COLOR_MODE_DARK:0}}},
    '@kit.NotificationKit':{notificationManager},'@kit.NetworkKit':{http},
    '@kit.FormKit':{formBindingData,formProvider,formInfo,FormExtensionAbility:class{}},
    '@kit.MediaLibraryKit':{photoAccessHelper},'@kit.ImageKit':{image},'@kit.CalendarKit':{calendarManager},'@kit.ArkUI':{}
  };
  const cache={};
  const storage=new Map();
  cfg.app=storage;
  const appStorage={setOrCreate:(key,value)=>storage.set(key,value)};
  function load(spec){
    if(kits[spec])return kits[spec];
    const mod=path.basename(spec);
    if(spec.startsWith('../model/'))return require('../.tests/js/'+mod);
    if(cache[mod])return cache[mod];
    const folder=({BillingWorker:'work',SubnookForm:'form',EntryAbility:'entryability'})[mod]||'services';
    const file=path.join(__dirname,'../entry/src/main/ets',folder,mod+'.ets');
    const body=fs.readFileSync(file,'utf8');
    const code=ts.transpileModule(body,{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText;
    const exports={};
    cache[mod]=exports;
    new Function('exports','require','AppStorage',code)(exports,load,appStorage);
    return exports;
  }
  cfg.load=load;
  cfg.store=new (load('Storage').Storage)(dir);
  cfg.main=path.join(dir,'subnook.v1.json');
  return cfg;
}
module.exports={sandbox};
