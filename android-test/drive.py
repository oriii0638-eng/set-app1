import os,re,subprocess,time,traceback,glob
import xml.etree.ElementTree as ET
import uiautomator2 as u2
os.makedirs('out',exist_ok=True)
LOG=open('out/log.txt','w')
def log(*a):
    s=' '.join(str(x) for x in a); print(s,flush=True); LOG.write(s+'\n'); LOG.flush()
def sh(c): return subprocess.run(c,shell=True,capture_output=True,text=True).stdout
P='com.setapp.workout'
log('install',sh('adb install -r '+glob.glob('apk/*.apk')[0]))
sh('adb logcat -c'); log(sh('adb reverse tcp:3456 tcp:3456'))
d=u2.connect(); d.settings['wait_timeout']=5
W,H=d.window_size(); n=[0]
def nodes():
    r=[]
    for e in ET.fromstring(d.dump_hierarchy()).iter('node'):
        a=e.attrib; b=list(map(int,re.findall(r'-?\d+',a.get('bounds','0 0 0 0'))))
        r.append(dict(t=(a.get('text') or a.get('content-desc') or '').strip(),c=a.get('class',''),pk=a.get('package',''),b=b,ck=a.get('clickable')=='true',id=a.get('resource-id',''),chk=a.get('checked'),en=a.get('enabled'),vis=b[2]-b[0]>4 and b[3]-b[1]>4 and b[1]<H-60 and b[3]>60))
    return r
def snap(name,full=False):
    n[0]+=1; f='%02d_%s'%(n[0],name)
    d.screenshot().convert('RGB').save('out/'+f+'.jpg',quality=70)
    ns=nodes(); log('\n##',f); log(' | '.join(x['t'] for x in ns if x['t'] and x['vis'])[:1500])
    open('out/'+f+'.txt','w').write('\n'.join(repr((x['t'],x['c'].split('.')[-1],x['b'],x['ck'],x['id'])) for x in ns))
    if not sh('adb shell pidof '+P).strip(): log('!!! APP NOT RUNNING')
    return ns
def find(t,ns=None,exact=False):
    m=[x for x in (ns or nodes()) if x['vis'] and x['t'] and ((x['t']==t) if exact else (t in x['t']))]
    m.sort(key=lambda x:(not('Button' in x['c'] or x['ck']),(x['b'][2]-x['b'][0])*(x['b'][3]-x['b'][1]))); return m[0] if m else None
def tapn(x,w=2):
    b=x['b']; d.click((b[0]+b[2])//2,(max(b[1],0)+min(b[3],H))//2); time.sleep(w)
def tap(t,w=2,exact=False,scroll=0):
    for i in range(scroll+1):
        x=find(t,exact=exact)
        if x: log('tap',t,x['b']); tapn(x,w); return True
        if i<scroll: d.swipe(W//2,int(H*.7),W//2,int(H*.35),0.3); time.sleep(1)
    log('NOT FOUND',t); return False
def phase(f):
    log('\n===== ',f.__name__)
    try: f()
    except Exception as e: log('EXC',repr(e)[:200]); 
def start():
    sh('adb shell monkey -p %s -c android.intent.category.LAUNCHER 1'%P)
    for i in range(20):
        time.sleep(4)
        if any(x['t'] and 'WebView' not in x['c'] and x['pk']==P for x in nodes()): break
    log('first content after ~%ds'%((i+1)*4)); time.sleep(3); snap('open')
def wizard():
    prev=None
    for i in range(26):
        ns=snap('wiz%d'%i); txt=' '.join(x['t'] for x in ns)
        if 'סגור והמשך בלי מנוי' in txt or 'מוכן לעבוד' in txt: return
        if find('Allow',ns,True): tap('Allow',exact=True); continue
        if find('המשך בלי הרשמה',ns): tap('המשך בלי הרשמה',5); continue
        if find('בוא נבנה',ns): tap('בוא נבנה'); continue
        if 'בונים לך' in txt: time.sleep(5); continue
        ed=[x for x in ns if 'EditText' in x['c'] and x['vis']]
        ed=[x for x in ed if ':' not in x['t']]
        if ed:
            vals=['Dani'] if 'נעים להכיר' in txt else ['80','178','30','75']
            if 'נעים להכיר' in txt: ed=ed[:1]
            log('fields',[(e['b'],e['t'],e['id']) for e in ed])
            ed.sort(key=lambda x:(x['b'][1]//40,-x['b'][0]))
            for e,v in zip(ed,vals):
                tapn(e,1); 
                if e is ed[0]: snap('keyboard')
                sh('adb shell input text '+v); time.sleep(.6)
            if 'mInputShown=true' in sh('adb shell dumpsys input_method'): d.press('back')
            time.sleep(1)
            if 'נעים להכיר' in txt: tap('זכר',1,True)
        else:
            for c in ['אימונים אוטומטיים באפליקציה','חיזוק וכוח','מתחיל/ה','חדר כושר','כן, תזכיר לי']:
                if find(c,ns): tap(c,2); break
            else:
                b=[x for x in ns if 'Button' in x['c'] and x['vis'] and x['t'] and not any(k in x['t'] for k in ('חזרה','יש לי','המשך','דלג','תזכיר'))]
                if b and not any(x['t']=='המשך' for x in ns): log('pick',b[0]['t']); tapn(b[0])
        if find('המשך',exact=True): tap('המשך',2,True)
        elif not find('המשך') and prev==txt: 
            d.swipe(W//2,int(H*.75),W//2,int(H*.3),.3); time.sleep(1)
            for c in ['המשך','דלג','בוא']:
                if tap(c): break
        elif find('שמור') and prev==txt: tap('שמור')
        prev=txt
def paywall():
    snap('paywall'); 
    d.swipe(W//2,int(H*.75),W//2,int(H*.3),.3); time.sleep(1); snap('paywall2')
    if tap('התחל שבועיים חינם',5): snap('after_buy_tap')
    tap('לנסות בחינם',4,scroll=4) or tap('לנסות את',4,scroll=2); snap('home')
def scroll(f=.35): d.swipe(W//2,int(H*.72),W//2,int(H*(.72-f)),0.4); time.sleep(1)
def workout():
    for i in range(12):
        x=find('▶ התחל אימון') or find('התחל אימון',exact=True) or find('התחל כבר עכשיו')
        if x and x['b'][1]>H*.2 and x['b'][3]<H*.85: tapn(x,4); log('started'); break
        scroll(.2)
    snap('workout')
    for i in range(8):
        x=find('סיימתי סט 1')
        if x and x['b'][3]<H*.68: tapn(x,3); log('set tapped',x['b']); break
        scroll(.2)
    snap('set_marked')
    d.press('home'); time.sleep(3); sh('adb shell monkey -p %s -c android.intent.category.LAUNCHER 1'%P); time.sleep(4); snap('resume_from_bg')
    log('foreground',d.app_current())
    for i in range(12):
        for k in range(3): sh('adb shell input swipe %d %d %d %d 250'%(W//2,int(H*.75),W//2,int(H*.22)))
        time.sleep(1); x=find('סיום ושמירת')
        if x and x['b'][3]<H*.88: tapn(x,3); break
    snap('finish'); tap('סיים ושמור',4); snap('saved')
    for t in ('סגור והמשך בלי מנוי','סגור','סיום'):
        if find(t): tap(t,3); break
    snap('after_saved')
def food():
    for i in range(4):
        if tap('תזונה',4,True): break
        d.press('back'); time.sleep(2)
    snap('food'); tap('קראתי, המשך',4); snap('food_open')
    for k in range(4): scroll(.4); snap('food_s%d'%k)
def food_add():
    d.swipe(W//2,int(H*.3),W//2,int(H*.85),.15); d.swipe(W//2,int(H*.3),W//2,int(H*.85),.15); time.sleep(1)
    for t in ('+ מזון',):
        for i in range(5):
            if tap(t,3): break
            scroll(.3)
        else: continue
        break
    snap('food_add')
    try: d(className='android.widget.EditText')[0].set_text('אורז לבן'); time.sleep(2)
    except Exception as e: log('settext',e)
    snap('food_search'); d.press('back') if find('Space') else None; time.sleep(1)
    x=[y for y in nodes() if y['vis'] and 'אורז לבן' in y['t'] and 'Edit' not in y['c'] and y['b'][1]>H*.2]
    if x: tapn(x[0],3)
    snap('food_pick')
    for t in ('הוסף ליומן','הוסף','שמור'):
        if tap(t,3): break
    snap('food_added')
def tabs():
    for t in ['מאגר','התחרות','תפריט','אימון']:
        tap(t,4,True); snap('tab')
def backbtn():
    tap('התחרות',3,True); tap('תפריט',2,True); snap('drawer_open')
    for k in range(3):
        d.press('back'); time.sleep(3); snap('back%d'%k); log('current',d.app_current().get('package'))
def quickkill():
    d.press('home'); time.sleep(1); restart()
def restart():
    sh('adb shell am force-stop '+P); time.sleep(2); start()
def offline():
    sh('adb reverse --remove-all'); sh('adb shell am force-stop '+P); time.sleep(1); sh('adb shell monkey -p %s -c android.intent.category.LAUNCHER 1'%P); time.sleep(8); snap('offline')
    sh('adb reverse tcp:3456 tcp:3456'); tap('נסה שוב',8); snap('online_again')
def icon():
    d.press('home'); time.sleep(1); sh('adb shell input swipe %d %d %d %d 200'%(W//2,int(H*.6),W//2,int(H*.1))); time.sleep(3); snap('drawer')
for f in (start,wizard,quickkill,workout,restart): phase(f)
lc=sh('adb logcat -d'); open('out/logcat.txt','w').write(lc)
log('\nFATAL lines:'); log('\n'.join(l for l in lc.splitlines() if 'FATAL EXCEPTION' in l or 'ANR in' in l or ('Capacitor' in l and ' E ' in l))[:4000])
