"""弱网代理: python3 tools/lagproxy.py 监听端口 目标端口 延迟ms 抖动ms 丢包率 秒数"""
import socket,sys,time,random,heapq,select
lp,tp,d,j,loss,T=int(sys.argv[1]),int(sys.argv[2]),float(sys.argv[3])/1e3,float(sys.argv[4])/1e3,float(sys.argv[5]),float(sys.argv[6])
a=socket.socket(socket.AF_INET,socket.SOCK_DGRAM); a.bind(('127.0.0.1',lp)); up={}; q=[]; n=0; big=0; end=time.time()+T
while time.time()<end:
    r,_,_=select.select([a]+list(up.values()),[],[],max(0,min(.005,q[0][0]-time.time() if q else .005)))
    for s in r:
        try: b,f=s.recvfrom(65535)
        except OSError: continue
        big=max(big,len(b))
        if s is a:
            if f not in up: u=socket.socket(socket.AF_INET,socket.SOCK_DGRAM); u.bind(('127.0.0.1',0)); up[f]=u
            job=(up[f],b,('127.0.0.1',tp))
        else: job=(a,b,next(k for k,v in up.items() if v is s))
        if random.random()<loss: continue
        n+=1; heapq.heappush(q,(time.time()+d+random.random()*j,n)+job)
    while q and q[0][0]<=time.time(): _,_,s,b,t=heapq.heappop(q); s.sendto(b,t)
print('packets',n,'max size',big)
