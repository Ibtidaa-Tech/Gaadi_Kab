"""Checks who may do what under firestore.rules, without a Firebase emulator.

    python tools/check_rules.py

Reads the rules file with a small interpreter of its own and tries what an
honest person and a dishonest one would do.
"""
import os
import re,copy
TOK=re.compile(r"\s+|//[^\n]*|/\*.*?\*/|(?P<n>\d+\.?\d*)|(?P<s>'(?:\\.|[^'\\])*'|\"[^\"]*\")|(?P<id>[A-Za-z_]\w*)|(?P<op>==|!=|<=|>=|&&|\|\||\*\*|[-+*/%<>!?:.,;(){}\[\]=$])",re.S)
def lex(t):
    out=[];i=0
    while i<len(t):
        m=TOK.match(t,i); assert m,t[i:i+40]; k=m.lastgroup
        if k: out.append((k,m.group(),i))
        i=m.end()
    out.append(('end','',i)); return out
class P:
    def __init__(s,t): s.t=lex(t); s.i=0; s.src=t
    def pk(s,o=0): return s.t[s.i+o][1] if s.t[s.i+o][0]!='s' else None
    def nx(s): x=s.t[s.i]; s.i+=1; return x
    def ex(s,v): x=s.nx(); assert x[1]==v and x[0]!='s',(v,x,s.src[x[2]-60:x[2]+40]); return x
    def ok(s,v):
        if s.pk()==v: s.i+=1; return True
    # structure
    def body(s):
        d=dict(fn={},allow=[],match=[])
        while not s.ok('}'):
            k=s.nx()[1]
            if k=='function':
                n=s.nx()[1]; s.ex('('); a=[]
                while not s.ok(')'):
                    a.append(s.nx()[1]); s.ok(',')
                s.ex('{'); lets=[]
                while s.ok('let'):
                    v=s.nx()[1]; s.ex('='); lets.append((v,s.expr())); s.ex(';')
                s.ex('return'); e=s.expr(); s.ok(';'); s.ex('}'); assert len(lets)<=10; d['fn'][n]=(a,lets,e)
            elif k=='allow':
                ops=[]
                while True:
                    ops.append(s.nx()[1])
                    if not s.ok(','): break
                s.ex(':'); s.ex('if'); d['allow'].append((ops,s.expr())); s.ex(';')
            elif k=='match':
                parts=[]
                while s.ok('/'):
                    if s.ok('{'):
                        v=s.nx()[1]; g=False
                        if s.ok('='): s.ex('**'); g=True
                        s.ex('}'); parts.append(('**' if g else '*',v))
                    else: parts.append(('=',s.nx()[1]))
                s.ex('{'); b=s.body(); b['path']=parts; d['match'].append(b)
            else: raise SyntaxError(k)
        return d
    # expressions
    def expr(s):
        c=s.bin(0)
        if s.ok('?'):
            a=s.expr(); s.ex(':'); b=s.expr(); return ('if',c,a,b)
        return c
    L=[['||'],['&&'],['==','!='],['<','>','<=','>=','in','is'],['+','-'],['*','/','%']]
    def bin(s,l):
        if l==len(s.L): return s.un()
        a=s.bin(l+1)
        while s.pk() in s.L[l]:
            o=s.nx()[1]
            b=('type',s.nx()[1]) if o=='is' else s.bin(l+1)
            a=(o,a,b)
        return a
    def un(s):
        if s.ok('!'): return ('!',s.un())
        if s.ok('-'): return ('neg',s.un())
        return s.post(s.prim())
    def post(s,a):
        while True:
            if s.ok('.'):
                n=s.nx()[1]
                if s.ok('('):
                    a=('call',a,n,s.args(')'))
                else: a=('.',a,n)
            elif s.ok('['):
                a=('[]',a,s.expr()); s.ex(']')
            else: return a
    def args(s,e):
        r=[]
        while not s.ok(e):
            r.append(s.expr()); s.ok(',')
        return r
    def prim(s):
        k,v,_=s.t[s.i]
        if k=='s': s.i+=1; return ('lit',eval(v))
        if k=='n': s.i+=1; return ('lit',float(v) if '.' in v else int(v))
        if v=='(' : s.i+=1; e=s.expr(); s.ex(')'); return e
        if v=='[': s.i+=1; return ('list',s.args(']'))
        if v=='/':
            parts=[]
            while s.ok('/'):
                if s.ok('$'): s.ex('('); parts.append(s.expr()); s.ex(')')
                else: parts.append(('lit',s.nx()[1]))
            return ('path',parts)
        s.i+=1
        if v in('true','false','null'): return ('lit',{'true':True,'false':False,'null':None}[v])
        if s.ok('('): return ('fn',v,s.args(')'))
        return ('var',v)
class Err(Exception): pass
class TS(float): pass
NOW=TS(1000)
class Eng:
    def __init__(s,src):
        p=P(src); p.ex('rules_version'); p.ex('='); p.nx(); p.ex(';'); p.ex('service'); p.ex('cloud'); p.ex('.'); p.ex('firestore'); p.ex('{'); s.root=p.body()
    def run(s,db,after,uid,op,path,new):
        req=dict(auth=None if uid is None else dict(uid=uid),time=NOW,resource=None if new is None else dict(data=new))
        res=None if path not in db else dict(data=db[path])
        env0=dict(request=req,resource=res); s.db,s.after,s.n=db,after,set()
        full=['databases','(default)','documents']+path.split('/')
        def walk(node,parts,env,fns):
            fns={**fns,**{k:(v,env) for k,v in node['fn'].items()}}
            if not parts:
                for ops,e in node['allow']:
                    if op in ops or ('write' in ops and op in('create','update','delete')) or ('read' in ops and op in('get','list')):
                        try:
                            if s.ev(e,env,fns) is True: return True
                        except Err: pass
            for m in node['match']:
                for used,b in s.fit(m['path'],parts):
                    if walk(m,parts[used:],{**env,**b},fns): return True
            return False
        return walk(s.root,full,env0,{})
    def fit(s,pat,parts):
        if not pat: return [(0,{})]
        k,v=pat[0]
        if k=='**':
            return [(n+u,{v:'/'.join(parts[:n]),**b}) for n in range(0,len(parts)+1) for u,b in s.fit(pat[1:],parts[n:])]
        if not parts or (k=='=' and parts[0]!=v): return []
        return [(1+u,{**({v:parts[0]} if k=='*' else {}),**b}) for u,b in s.fit(pat[1:],parts[1:])]
    def ev(s,e,env,fns):
        k=e[0]; E=lambda x:s.ev(x,env,fns)
        if k=='lit': return e[1]
        if k=='var':
            if e[1] not in env: raise Err(e[1])
            return env[e[1]]
        if k=='list': return [E(x) for x in e[1]]
        if k=='path': return '/'.join(str(E(x)) for x in e[1])
        if k=='if':
            c=E(e[1])
            if c is True: return E(e[2])
            if c is False: return E(e[3])
            raise Err('if')
        if k in('&&','||'):
            stop=k=='||'; er=None; vals=[]
            for x in e[1:]:
                try: v=E(x)
                except Err as q: er=q; continue
                if type(v) is not bool: er=Err('bool'); continue
                if v is stop: return stop
            if er: raise er
            return not stop
        if k=='!':
            v=E(e[1]); 
            if type(v) is not bool: raise Err('!')
            return not v
        if k in('==','!='):
            a,b=E(e[1]),E(e[2]); q=type(a) is type(b) and a==b or (type(a) in(int,float) and type(b) in(int,float) and a==b); return q if k=='==' else not q
        if k in('<','>','<=','>=','+','-'):
            a,b=E(e[1]),E(e[2])
            if type(a) is bool or type(b) is bool or type(a) not in(int,float,str,TS) or (type(a) is str)!=(type(b) is str): raise Err(k)
            return {'<':a<b,'>':a>b,'<=':a<=b,'>=':a>=b}[k] if k not in '+-' else a+b if k=='+' else a-b
        if k=='in':
            a,b=E(e[1]),E(e[2])
            if type(b) not in(list,dict,set): raise Err('in')
            return a in b
        if k=='is':
            v=E(e[1]); t=e[2][1]; return {'string':type(v) is str,'int':type(v) is int,'bool':type(v) is bool,'list':type(v) is list,'map':type(v) is dict,'timestamp':type(v) is TS}[t]
        if k in('.','[]'):
            a=E(e[1]); n=e[2] if k=='.' else E(e[2])
            if type(a) is dict:
                if n not in a: raise Err('no '+str(n))
                return a[n]
            if type(a) is list and type(n) is int and 0<=n<len(a): return a[n]
            raise Err('. '+str(n))
        if k=='fn':
            n=e[1]; a=[E(x) for x in e[2]]
            if n in('get','getAfter','exists','existsAfter'):
                p=a[0].split('documents/',1)[1]; s.n.add(p); d=s.after if 'After' in n else s.db
                if n.startswith('exists'): return p in d
                if p not in d: raise Err('no doc '+p)
                return dict(data=d[p])
            (ar,lets,b),env2=fns[n]; env2={**env2,**dict(zip(ar,a))}
            for v,x in lets: env2=dict(env2); env2[v]=s.ev(x,env2,fns)
            return s.ev(b,env2,fns)
        if k=='call':
            a=E(e[1]); n=e[2]; r=[E(x) for x in e[3]]
            if type(a) is str:
                if n=='size': return len(a)
                if n=='matches': return re.fullmatch(r[0],a) is not None
            if type(a) in(list,set) and n=='size': return len(a)
            if type(a) is dict:
                if n=='keys': return set(a)
                if n=='get': return a.get(r[0],r[1])
                if n=='diff': return ('diff',a,r[0])
            if type(a) is tuple and n=='affectedKeys':
                x,y=a[1],a[2]; return {q for q in set(x)|set(y) if q not in x or q not in y or x[q]!=y[q]}
            if type(a) is set:
                q=set(r[0]); return {'hasOnly':a<=q,'hasAll':a>=q,'hasAny':bool(a&q)}[n]
            raise Err(n)
        raise Exception(e)
def commit(eng,db,uid,writes):
    """writes: list of (op,path,data). Returns the new database, or None if refused."""
    after=copy.deepcopy(db)
    for op,p,d in writes:
        if op=='delete': after.pop(p,None)
        elif op=='set': after[p]=copy.deepcopy(d)
        else:
            assert p in after; x=dict(after[p])
            for k,v in d.items():
                if callable(v): x[k]=v(x.get(k,0))
                elif v is Ellipsis: x.pop(k,None)
                else: x[k]=v
            after[p]=x
    for op,p,d in writes:
        o='delete' if op=='delete' else 'update' if p in db else 'create'
        if not eng.run(db,after,uid,o,p,None if op=='delete' else after[p]): return None
        assert len(eng.n)<=10
    return after


eng=Eng(open(os.path.join(os.path.dirname(__file__),'..','firestore.rules'),encoding='utf8').read())
n=0
def yes(r,w): 
    global n; n+=1; assert r is not None,('SHOULD BE ALLOWED',w); return r
def no(r,w):
    global n; n+=1; assert r is None,('SHOULD BE REFUSED',w)
inc=lambda k:(lambda v:v+k)
trip=dict(driverId='amy',source='traveller',vehicleType='erickshaw',vehicleLocalName='',stops=[dict(place='Pupri',spot=''),dict(place='Sitamarhi',spot='')],stopKeys=['ppr','stmr'],pairKeys=['ppr>stmr'],districtKeys=['bihar|sitamarhi'],state='Bihar',district='Sitamarhi',scheduleKind='daily',days=[1,2,3],timing='fixed',departTime='07:30',fare=None,notes='',active=True,createdAt=NOW,updatedAt=NOW,v=1)
db={'admins/boss':{}}
T='trips/t1'
no(commit(eng,db,None,[('set',T,trip)]),'signed out adds')
no(commit(eng,db,'bob',[('set',T,trip)]),'adds for somebody else')
no(commit(eng,db,'amy',[('set',T,{**trip,'okCount':5})]),'adds with votes')
no(commit(eng,db,'amy',[('set',T,{**trip,'source':'admin'})]),'pretends admin')
no(commit(eng,db,'amy',[('set',T,{**trip,'vehicleType':'plane'})]),'bad vehicle')
no(commit(eng,db,'amy',[('set',T,{**trip,'timing':'frequent','windowStart':'06:00','windowEnd':'21:00'})]),'frequent without minutes')
fq={k:v for k,v in trip.items() if k!='departTime'}
yes(commit(eng,db,'amy',[('set',T,{**fq,'timing':'frequent','windowStart':'06:00','windowEnd':'21:00','everyMin':10})]),'frequent')
d=yes(commit(eng,db,'amy',[('set',T,trip)]),'add')
C=lambda u:f'{T}/confirms/{u}'
ok=lambda u,v:('set',C(u),dict(uid=u,ok=v,at=NOW,v=1))
no(commit(eng,d,'bob',[('update',T,dict(okCount=inc(1),lastOkAt=NOW))]),'count without a voice')
no(commit(eng,d,'bob',[ok('bob',True)]),'voice without count')
no(commit(eng,d,'bob',[ok('bob',True),('update',T,dict(okCount=inc(5),lastOkAt=NOW))]),'five votes')
no(commit(eng,d,'bob',[ok('cat',True),('update',T,dict(okCount=inc(1),lastOkAt=NOW))]),'voice of another')
no(commit(eng,d,'amy',[ok('amy',True),('update',T,dict(okCount=inc(1),lastOkAt=NOW))]),'own route')
no(commit(eng,d,'bob',[ok('bob',True),('update',T,dict(okCount=inc(1),lastOkAt=NOW,fare=5))]),'vote and change fare')
no(commit(eng,d,'bob',[ok('bob',False),('update',T,dict(wrongCount=inc(1),lastOkAt=NOW))]),'wrong but marks as confirmed')
d1=yes(commit(eng,d,'bob',[ok('bob',True),('update',T,dict(okCount=inc(1),lastOkAt=NOW))]),'vote ok'); assert d1[T]['okCount']==1
yes(commit(eng,d1,'bob',[ok('bob',True),('update',T,dict(lastOkAt=NOW))]),'say it again')
no(commit(eng,d1,'bob',[ok('bob',True),('update',T,dict(okCount=inc(1),lastOkAt=NOW))]),'second vote')
d2=yes(commit(eng,d1,'bob',[ok('bob',False),('update',T,dict(okCount=inc(-1),wrongCount=inc(1)))]),'change mind'); assert d2[T]['okCount']==0 and d2[T]['wrongCount']==1
no(commit(eng,d2,'bob',[('delete',C('bob'),None)]),'remove voice, keep count')
yes(commit(eng,d2,'bob',[('delete',C('bob'),None),('update',T,dict(wrongCount=inc(-1)))]),'remove voice')
yes(commit(eng,{k:v for k,v in d2.items() if k!=T},'bob',[('delete',C('bob'),None)]),'route already gone')
no(commit(eng,d1,'cat',[('delete',C('bob'),None),('update',T,dict(okCount=inc(-1)))]),"remove another's voice")
yes(commit(eng,d1,'amy',[('update',T,dict(departTime='08:00',updatedAt=NOW))]),'owner edits')
no(commit(eng,d1,'amy',[('update',T,dict(okCount=50,updatedAt=NOW))]),'owner lifts own count')
no(commit(eng,d1,'bob',[('update',T,dict(departTime='08:00',updatedAt=NOW))]),'stranger edits')
yes(commit(eng,d1,'boss',[('update',T,dict(departTime='08:00',updatedAt=NOW))]),'admin edits')
no(commit(eng,d1,'boss',[('update',T,dict(driverId='boss',updatedAt=NOW))]),'admin takes over')
yes(commit(eng,d1,'boss',[('update',T,dict(active=False,updatedAt=NOW))]),'admin hides')
F=lambda u:f'{T}/fixes/{u}'
fx=dict(uid='bob',kind='time',text='Leaves at 8',route='Pupri → Sitamarhi',status='open',at=NOW,v=1)
d3=yes(commit(eng,d1,'bob',[('set',F('bob'),fx)]),'fix')
no(commit(eng,d1,'bob',[('set',F('bob'),{**fx,'status':'done'})]),'fix already done')
no(commit(eng,d1,'bob',[('set',F('cat'),fx)]),'fix for another')
yes(commit(eng,d3,'amy',[('update',F('bob'),dict(status='done'))]),'owner settles'); yes(commit(eng,d3,'boss',[('update',F('bob'),dict(status='done'))]),'admin settles')
no(commit(eng,d3,'cat',[('update',F('bob'),dict(status='done'))]),'stranger settles')
R=lambda u,p,op='get',b=d3: eng.run(b,b,u,op,p,None)
for u,p,w in [('bob',F('bob'),1),('amy',F('bob'),1),('boss',F('bob'),1),('cat',F('bob'),0),(None,F('bob'),0),('bob',C('bob'),1),('cat',C('bob'),0),('amy',C('bob'),0),(None,T,1)]:
    n+=1; assert R(u,p)==bool(w),(u,p)
# drivers are off
drv=dict(name='Ravi',vehicleType='jeep',vehicleLocalName='',vehicleNumber='BR06PA1234',seats=9,permitConfirmed=True,status='active',createdAt=NOW,updatedAt=NOW,v=1)
dt={**trip,'driverId':'ravi','source':'driver','driverName':'Ravi','vehicleNumber':'BR06PA1234','seats':9}
no(commit(eng,db,'ravi',[('set','drivers/ravi',drv)]),'driver while off')
off={**db,'config/app':dict(driversOn=False)}; on={**db,'config/app':dict(driversOn=True)}
no(commit(eng,off,'ravi',[('set','drivers/ravi',drv)]),'driver while off 2'); no(commit(eng,{**off,'drivers/ravi':drv},'ravi',[('set','trips/d1',dt)]),'driver trip while off')
o2=yes(commit(eng,on,'ravi',[('set','drivers/ravi',drv)]),'driver while on'); o3=yes(commit(eng,o2,'ravi',[('set','trips/d1',dt)]),'driver trip while on')
no(commit(eng,o3,'boss',[('update','trips/d1',dict(departTime='09:00',updatedAt=NOW))]),"admin rewrites a driver's trip")
yes(commit(eng,o3,'ravi',[('delete','drivers/ravi',None)]),'driver leaves'); no(commit(eng,{**o3,'drivers/ravi':{**drv,'status':'blocked'}},'ravi',[('delete','drivers/ravi',None)]),'blocked driver resets')
no(commit(eng,db,'bob',[('set','config/app',dict(driversOn=True,updatedAt=NOW))]),'anyone flips switch'); yes(commit(eng,db,'boss',[('set','config/app',dict(driversOn=True,updatedAt=NOW))]),'admin flips switch')
pl=dict(name='Pupri',key='pupri',bones='ppr',state='Bihar',district='Sitamarhi',updatedAt=NOW,v=1)
p1=yes(commit(eng,db,'amy',[('set','places/x',pl)]),'place'); yes(commit(eng,p1,'bob',[('set','places/x',pl)]),'same place again'); no(commit(eng,p1,'bob',[('set','places/x',{**pl,'name':'Rude'})]),'rename place'); no(commit(eng,db,None,[('set','places/x',pl)]),'place signed out')
cp=dict(uid='bob',tripId='t1',driverId='amy',source='traveller',reason='wrongTiming',status='open',at=NOW,v=1,fromPlace='Pupri',toPlace='Sitamarhi')
yes(commit(eng,d,'bob',[('set','complaints/bob__t1',cp)]),'complaint'); no(commit(eng,d,'cat',[('set','complaints/bob__t1',cp)]),'complaint as another')
yes(commit(eng,d,'bob',[('set','consents/bob',dict(version=1,acceptedAt=NOW,v=1))]),'consent'); yes(commit(eng,d,'bob',[('delete','consents/bob',None)]),'consent removed')
no(commit(eng,db,'bob',[('set','admins/bob',{})]),'makes self admin')
yes(commit(eng,d1,'amy',[('delete',T,None)]),'owner removes'); no(commit(eng,d1,'bob',[('delete',T,None)]),'stranger removes')
j=dict(uid='bob',date='2026-12-25',people=2,stopIndex=0,place='Pupri',showGender=False,at=NOW,v=1)
yes(commit(eng,d,'bob',[('set',T+'/joins/bob_2026-12-25',j)]),'join'); no(commit(eng,d,'bob',[('set',T+'/joins/bob_2026-12-25',{**j,'people':50})]),'50 people')
print(n,'checks passed')
