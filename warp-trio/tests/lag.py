#!/usr/bin/env python3
"""UDP 中继: lag.py 监听端口 目标端口 延迟ms 抖动ms 丢包% [断网起点s 断网时长s]  模拟虚拟组网"""
import heapq, random, select, socket, sys, time
lp, tp, d, j, loss = int(sys.argv[1]), int(sys.argv[2]), float(sys.argv[3]) / 1e3, float(sys.argv[4]) / 1e3, float(sys.argv[5]) / 100
bs, bl = (float(sys.argv[6]), float(sys.argv[7])) if len(sys.argv) > 7 else (1e9, 0)
ls = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); ls.bind(("127.0.0.1", lp))
up = {}; back = {}; q = []; n = 0; t0 = time.time()
while True:
    now = time.time(); to = max(0, min(0.5, q[0][0] - now)) if q else 0.5
    for s in select.select([ls] + list(up.values()), [], [], to)[0]:
        try: data, a = s.recvfrom(65535)
        except OSError: continue
        now = time.time()
        if s is ls:
            if a not in up:
                u = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); u.bind(("127.0.0.1", 0)); up[a] = u; back[u] = a
            out, dst = up[a], ("127.0.0.1", tp)
        else: out, dst = ls, back[s]
        if random.random() < loss or bs < now - t0 < bs + bl: continue
        n += 1; heapq.heappush(q, (now + d + random.random() * j, n, out, dst, data))
    now = time.time()
    while q and q[0][0] <= now:
        _, _, out, dst, data = heapq.heappop(q)
        try: out.sendto(data, dst)
        except OSError: pass
