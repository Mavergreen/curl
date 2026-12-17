# Only run inside the disposable CI guest. Changes networking and admin trust.
from __future__ import print_function
import os, sys, subprocess as sp, threading, time, tempfile, socket
from BaseHTTPServer import BaseHTTPRequestHandler, HTTPServer
if sys.argv[1:] != ['disposable-ci-guest'] or not os.getcwd().startswith('/home/runner/work/curl/curl'):
    sys.exit('requires disposable guest')
os.environ['PATH'] = '/usr/bin:/bin:/usr/sbin:/sbin'
for k in list(os.environ):
    if k.lower().endswith('_proxy'): del os.environ[k]
base=os.path.abspath('isolated')
clients=[('stock','/usr/bin/curl'),('pkg','/usr/local/mavergreen/curl/bin/curl'),('archive',base+'/bin/curl')]
template=open('tests/standalone-refresh.plist.example').read()
os.chdir(tempfile.mkdtemp())
class Response(BaseHTTPRequestHandler):
    def log_message(self,*args): pass
    def do_GET(self):
        self.send_response(200)
        self.send_header('Content-Type','application/x-ns-proxy-autoconfig' if self.path=='/p.pac' else 'text/plain')
        self.end_headers()
        self.wfile.write('function FindProxyForURL(url, host) { return "PROXY 127.0.0.1:18681"; }' if self.path=='/p.pac' else self.server.label)
    def do_CONNECT(self):
        print('proxy: CONNECT', self.path)
        self.send_error(403)
def serve(addr,port,label):
    s=HTTPServer((addr,port),Response)
    s.label=label
    th=threading.Thread(target=s.serve_forever)
    th.daemon=True
    th.start()
def get(label,url,opts=[],env={}):
    for name,c in clients:
        p=sp.Popen([c,'-q','-sS','--max-time','6']+opts+[url],stdout=sp.PIPE,stderr=sp.PIPE,env=dict(os.environ,**env))
        out,err=p.communicate()
        print(label,name,p.returncode,out[:18].strip(),err[:120].strip())
    sys.stdout.flush()
check=sp.check_call
read=sp.check_output
net=['sudo','-n','networksetup']
services=read(net+['-listnetworkserviceorder']).splitlines()
print(services)
service=next(services[i-1].split(') ',1)[1] for i,line in enumerate(services) if 'Device: en0)' in line)
def require_proxy(*settings):
    current=read(['scutil','--proxy'])
    print(current)
    for key in settings:
        if key not in current: sys.exit('missing active setting '+key)
ip=read(['ipconfig','getifaddr','en0']).strip()
print(service,ip)
serve(ip,18680,'origin')
serve('127.0.0.1',18681,'proxy')
url='http://%s:18680/'%ip
proxy='http://127.0.0.1:18681'
get('baseline',url)
get('env',url,env={'http_proxy':proxy})
get('bypass',url,env={'http_proxy':proxy,'no_proxy':ip})
get('explicit',url,['--proxy',proxy])
check(net+['-setwebproxy',service,'127.0.0.1','18681'])
check(net+['-setsecurewebproxy',service,'127.0.0.1','18681'])
time.sleep(2)
require_proxy('HTTPEnable : 1','HTTPSEnable : 1','HTTPPort : 18681','HTTPSPort : 18681')
get('system-http',url)
get('system-https','https://'+ip+':18682/')
check(net+['-setwebproxystate',service,'off'])
check(net+['-setsecurewebproxystate',service,'off'])
check(net+['-setautoproxyurl',service,proxy+'/p.pac'])
check(net+['-setautoproxystate',service,'on'])
time.sleep(2)
require_proxy('ProxyAutoConfigEnable : 1',proxy+'/p.pac')
get('pac',url)
check(net+['-setautoproxystate',service,'off'])
o=base+'/deps/openssl35/bin/openssl'
def ssl(*args): check([o]+list(args),stderr=open('openssl.log','a'))
ssl('req','-x509','-newkey','rsa:2048','-nodes','-subj','/CN=Comparison Root','-days','2','-keyout','root.key','-out','root.pem','-addext','basicConstraints=critical,CA:TRUE')
for child,parent,ext in [('issuer','root','basicConstraints=critical,CA:TRUE'),('localhost','issuer','subjectAltName=DNS:localhost')]:
    ssl('req','-new','-newkey','rsa:2048','-nodes','-subj','/CN='+child,'-keyout',child+'.key','-out',child+'.csr')
    open('ext','w').write(ext+'\n')
    ssl('x509','-req','-in',child+'.csr','-CA',parent+'.pem','-CAkey',parent+'.key','-CAcreateserial','-days','1','-extfile','ext','-out',child+'.pem')
s=sp.Popen([o,'s_server','-accept','127.0.0.1:18682','-www','-tls1_2','-cert','localhost.pem','-key','localhost.key','-cert_chain','issuer.pem'],stdout=open('server.log','w'),stderr=sp.STDOUT)
time.sleep(1)
url='https://localhost:18682/'
def refresh(): check([base+'/deps/ca-certs/libexec/ca-certs-compile','--standalone'])
def setting(action,name):
    check(['sudo','-n','security','add-trusted-cert','-d','-p','ssl','-r',action,'-k','/Library/Keychains/System.keychain',name+'.pem'])
    time.sleep(6)
try:
    get('unknown',url)
    setting('trustRoot','root')
    get('trusted-before-refresh',url)
    refresh()
    get('trusted-after-refresh',url)
    check(['sudo','-n','security','add-trusted-cert','-d','-p','ssl','-s','localhost','-r','deny','-k','/Library/Keychains/System.keychain','issuer.pem'])
    time.sleep(6)
    refresh()
    get('denied-host-only',url)
    agent=os.path.abspath('refresh.plist')
    label='org.example.myapp.refresh-trust'
    link=base+'/deps/ca-certs/var/trust/uid/'+str(os.getuid())+'/current'
    def changed(previous):
        for i in range(45):
            current=os.readlink(link)
            if previous!=current:
                print('published',previous,current)
                return current
            time.sleep(1)
        sys.exit('no refresh: '+open('refresh.log').read())
    open(agent,'w').write(template.replace('/absolute/path/to/ca-certs',base+'/deps/ca-certs').replace('/absolute/path/to/private/log/refresh-trust.log',os.path.abspath('refresh.log')).replace('300</integer>','15</integer>'))
    check(['plutil','-lint',agent])
    prior=os.readlink(link)
    check(['launchctl','load',agent])
    initial=changed(prior)
    tick=changed(initial)
    check(['launchctl','start',label])
    manual=changed(tick)
    setting('deny','issuer')
    changed(manual)
    get('after-agent',url)
    check(['launchctl','unload',agent])
    check(['sudo','-n','security','remove-trusted-cert','-d','issuer.pem'])
    time.sleep(5)
    refresh()
    get('after-removal',url)
    setting('deny','issuer')
    get('denied-before-refresh',url)
    refresh()
    get('denied-after-refresh',url)
    get('denied-explicit-ca',url,['--cacert','root.pem'])
finally:
    s.terminate()
