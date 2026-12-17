# Only run inside the disposable CI guest. Changes networking and admin trust.
from __future__ import print_function
import shutil, re, os, sys, subprocess as sp, time, tempfile, socket
if len(sys.argv)!=3 or sys.argv[1]!='disposable-ci-guest' or sys.argv[2] not in ('tls1_2','tls1_3') or not os.getcwd().startswith('/home/runner/work/curl/curl'):
    sys.exit('requires disposable guest')
os.environ['PATH'] = '/usr/bin:/bin:/usr/sbin:/sbin'
for k in list(os.environ):
    if k.lower().endswith('_proxy'): del os.environ[k]
base=os.path.abspath('isolated')
clients=[('stock','/usr/bin/curl'),('pkg','/usr/local/mavergreen/curl/bin/curl'),('archive',base+'/bin/curl')]
repo=os.getcwd()
os.umask(0o077)
os.chdir(tempfile.mkdtemp())
check=sp.check_call
sp.check_output(['sudo','-n','sh','-c','echo "127.0.0.1 allowed.test" >> /etc/hosts'])
assert socket.gethostbyname('allowed.test') == '127.0.0.1'
o=base+'/deps/openssl35/bin/openssl'
def ssl(*args): check([o]+list(args),stderr=open('openssl.log','a'))
ssl('req','-x509','-newkey','rsa:2048','-nodes','-subj','/CN=Comparison Root','-days','2','-keyout','root.key','-out','root.pem','-addext','basicConstraints=critical,CA:TRUE')
for child,parent,ext in [('issuer','root','basicConstraints=critical,CA:TRUE'),('localhost','issuer','subjectAltName=DNS:localhost,DNS:allowed.test')]:
    ssl('req','-new','-newkey','rsa:2048','-nodes','-subj','/CN='+child,'-keyout',child+'.key','-out',child+'.csr')
    open('ext','w').write(ext+'\n')
    ssl('x509','-req','-in',child+'.csr','-CA',parent+'.pem','-CAkey',parent+'.key','-CAcreateserial','-days','1','-extfile','ext','-out',child+'.pem')
def refresh(): check([base+'/deps/ca-certs/libexec/ca-certs-compile','--standalone'])
def setting(action,name):
    check(['sudo','-n','security','add-trusted-cert','-d','-p','ssl','-r',action,'-k','/Library/Keychains/System.keychain',name+'.pem'])
    time.sleep(6)
protocol=sys.argv[2]
tls={'tls1_2':'TLSv1.2','tls1_3':'TLSv1.3'}[protocol]
servers=[]
cases=[]
fail=[]
def start(port, full=False):
    version='tls1_2' if port==18682 else protocol
    disable=['-no_ticket','-no_cache'] if version=='tls1_2' else ['-num_tickets','0','-no_cache']
    server=sp.Popen([o,'s_server','-accept','127.0.0.1:'+str(port),'-www','-'+version,'-cert','localhost.pem','-key','localhost.key','-cert_chain','issuer.pem']+(disable if full else []),stdout=open('server%d.log'%port,'w'),stderr=sp.STDOUT)
    servers.append(server)

def launch(case,gate=None):
    name,host,cmd,env=case
    if gate: env=dict(env,WAIT_FOR_REFRESH=gate)
    err=name+'.err'
    proc=sp.Popen(cmd,env=env,stdout=open(name+'.out','w'),stderr=open(err,'w'))
    return case,proc,err

def finish(stage,job):
    (name,host,cmd,env),proc,err=job
    code=proc.wait()
    log=open(err).read()
    fields=re.findall(r'HELLO sni=(\S+) ref=(\S+)',log)
    reuse=re.findall(r'CONNECTED reused=(\d)',log)
    expected=60 if stage.endswith('global') or (stage.endswith('scoped') and host=='localhost') else 0
    if stage=='unknown': expected=0 if '-explicit' in name else 60
    live=stage.startswith('live-')
    ticket=not name.endswith('-full')
    if live and ticket:
        accepted=[35,60]
        handshake=['0']
    elif live:
        accepted=[0,60] if expected==60 else [0]
        handshake=['0'] if code==60 else ['0','0']
    else:
        accepted=[expected]
        handshake=[] if expected else ['0','1' if stage=='empty' and ticket else '0']
    offered=re.findall(r'WAITING session=(\d)',log)
    negotiated=re.findall(r'CONNECTED reused=\d version=(\S+)',log)
    print('MATRIX',tls,stage,name,'exit',code,'fresh-policy',expected,'hello',sorted(set(fields)),'reuse',reuse,'cached',offered,'versions',negotiated)
    if len(negotiated)!=len(reuse) or any(v!=tls for v in negotiated):
        fail.append(('protocol',stage,name))
    if not live and code==60 and expected==60 and stage!='unknown' and 'certificate rejected' not in log.lower():
        fail.append(('denial reason',stage,name,log[-200:]))
    wanted_offer=[] if not live and expected else ['1' if ticket else '0']
    if offered!=wanted_offer:
        fail.append(('unexpected cached session state',stage,name))
    if code not in accepted or not fields or any(sni!=host or ref not in ('-',host) for sni,ref in fields) or reuse!=handshake:
        fail.append((stage,name))
        if code or not fields: print(log[-320:])

def fresh(stage):
    for host in ['localhost','allowed.test']:
        rc=sp.call(['/usr/bin/curl','-q','-fsS','--max-time','10','-o','/dev/null','https://%s:18682/'%host])
        print('STOCK','TLSv1.2',stage,host,rc)
        if rc!=(60 if stage=='global' or (stage=='scoped' and host=='localhost') else 0): fail.append(('stock',stage,host))
    for case in cases:
        finish(stage,launch(case))

def transition(stage):
    gate=os.path.abspath(stage+'.go')
    def paths():
        for root in ['/usr/local/mavergreen/ca-certs',base+'/deps/ca-certs']:
            trust=root+'/var/trust/uid/%d/current'%os.getuid()
            if not os.path.exists(trust): trust=root+'/var/trust/system/current'
            yield os.path.realpath(trust)
    previous=list(paths())
    jobs=[launch(case,gate) for case in cases]
    for i in range(300):
        if all(p.poll()!=None or 'WAITING' in open(err).read() for case,p,err in jobs): break
        time.sleep(.1)
    if any('WAITING' not in open(err).read() for case,p,err in jobs):
        print('MISSING BARRIER',stage)
        fail.append(('barrier',stage))
    if stage=='scoped':
        check(['sudo','-n','security','add-trusted-cert','-d','-p','ssl','-s','localhost','-r','deny','-k','/Library/Keychains/System.keychain','issuer.pem'])
        time.sleep(6)
    else: setting('deny','issuer')
    refresh()
    for before,trust in zip(previous,paths()):
        version=open(trust+'/format').read().strip()
        print('STORE',stage,before,trust,version)
        wanted='mavergreen-trust 3' if stage=='scoped' else 'mavergreen-trust 2'
        if version!=wanted: fail.append(('unexpected format',stage,trust,version))
        if not os.path.getsize(trust+'/deny'): fail.append(('missing deny data',stage,trust))
        scoped=any(line.startswith('host localhost ') for line in open(trust+'/deny'))
        if scoped!=(stage=='scoped'): fail.append(('localhost scope',stage,trust))
        if before==trust: fail.append(('no publication',stage,trust))
    open(gate,'w').close()
    for job in jobs: finish('live-'+stage,job)
    for host in ['localhost','allowed.test']:
        for full in [False,True]:
            codes=[proc.returncode for (name,h,cmd,env),proc,err in jobs
                   if h==host and name.endswith('-full')==full]
            print('LIVE',tls,stage,host,'full' if full else 'ticket',
                  'accepted',codes.count(0),'exit35',codes.count(35),'exit60',codes.count(60),'total',len(codes))
            if len(codes)!=8: fail.append(('missing clients',host,stage,full))
    fresh(stage)

def empty_control():
    for layout,cli in clients[1:]:
        tree=os.path.dirname(os.path.dirname(cli))
        control=os.path.abspath(layout+'-empty')
        copy=control+'/deps/curl'
        os.makedirs(copy+'/deps/openssl35')
        os.makedirs(control+'/bin')
        for part in ['bin','lib','deps/openssl35/lib','deps/openssl35/etc']:
            shutil.copytree(tree+'/'+part,copy+'/'+part,symlinks=True)
        store=copy+'/deps/ca-certs/var/trust/system/current'
        os.makedirs(os.path.dirname(store)+'/build')
        os.symlink('build',store)
        open(store+'/format','w').write('mavergreen-trust 2\n')
        for file in ['deny','keychain-anchors.pem']: open(store+'/'+file,'w').close()
        shutil.copy('root.pem',store+'/bundle-anchors.pem')
        shutil.copy(repo+'/.ci/probe',control+'/bin/probe')
        shutil.copy(repo+'/.ci/observe.dylib',control+'/observe.dylib')
        for name,host,cmd,env in cases:
            if not name.startswith(layout+'-') or name.endswith('-full'): continue
            exe=copy+'/bin/curl' if '-cli-' in name else control+'/bin/probe'
            job=(name,host,[exe]+cmd[1:],dict(env,DYLD_INSERT_LIBRARIES=control+'/observe.dylib'))
            finish('empty',launch(job))

try:
    start(18682)
    for layout,cli in clients[1:]:
        tree=os.path.dirname(os.path.dirname(cli))
        d=os.path.abspath(layout)
        os.makedirs(d+'/bin')
        os.makedirs(d+'/deps')
        os.symlink(tree,d+'/deps/curl')
        probe=d+'/bin/probe'
        shutil.copy(repo+'/.ci/probe',probe)
        observer=d+'/observe.dylib'
        shutil.copy(repo+'/.ci/observe.dylib',observer)
        env=dict(os.environ,DYLD_INSERT_LIBRARIES=observer,CURL_PROBE_REPEAT='1')
        images=sp.check_output([probe],env=env,stderr=sp.STDOUT)
        for path in ['lib/libcurl.4.8.0.dylib','deps/openssl35/lib/libssl.3.dylib','deps/openssl35/lib/libcrypto.3.dylib']:
            if os.path.realpath(tree+'/'+path) not in images.splitlines(): sys.exit(images)
        for host in ['localhost','allowed.test']:
            for kind in ['cli','api']:
                for ca in ['default','explicit']:
                    for full in [False,True]:
                        port=18700+len(cases)
                        start(port,full)
                        url='https://%s:%d/'%(host,port)
                        explicit=['root.pem'] if ca=='explicit' else []
                        cmd=([cli,'-q','-fsS','--max-time','100']+(['--cacert']+explicit if explicit else [])+[url,url] if kind=='cli' else [probe,url]+explicit)
                        cases.append(('-'.join([layout,host,kind,ca])+('-full' if full else ''),host,cmd,env))
    time.sleep(2)
    empty_control()
    for case in cases: finish('unknown',launch(case))
    setting('trustRoot','root')
    refresh()
    fresh('trusted')
    transition('scoped')
    check(['sudo','-n','security','remove-trusted-cert','-d','issuer.pem'])
    time.sleep(6)
    refresh()
    transition('global')
finally:
    for server in servers:
        if server.poll() is None: server.terminate()
print('FAILURES',len(fail),fail)
sys.exit(bool(fail))
