#!/usr/bin/env python3
"""UDP 中继：给联机测试加上延迟、抖动、丢包，模拟虚拟局域网。
用法：lag_proxy.py 监听端口 目标端口 单程延迟ms 抖动ms 丢包率%"""
import asyncio
import random
import sys

LP, TP, D, J, L = (float(a) for a in sys.argv[1:6])
biggest = 0


class Up(asyncio.DatagramProtocol):
    def __init__(self, down, addr):
        self.down, self.addr = down, addr

    def datagram_received(self, data, _):
        send(self.down, data, self.addr)


def send(tr, data, addr=None):
    global biggest
    biggest = max(biggest, len(data))
    if random.random() * 100 < L:
        return
    asyncio.get_running_loop().call_later(max(0, D + random.uniform(-J, J)) / 1000, lambda: tr.is_closing() or tr.sendto(data, addr))


class Down(asyncio.DatagramProtocol):
    def __init__(self):
        self.ups = {}

    def connection_made(self, tr):
        self.tr = tr

    def datagram_received(self, data, addr):
        if addr in self.ups:
            send(self.ups[addr], data)
        else:
            self.ups[addr] = None
            asyncio.ensure_future(self.open(data, addr))

    async def open(self, data, addr):
        t, _ = await asyncio.get_running_loop().create_datagram_endpoint(lambda: Up(self.tr, addr), remote_addr=('127.0.0.1', int(TP)))
        self.ups[addr] = t
        send(t, data)


async def main():
    await asyncio.get_running_loop().create_datagram_endpoint(Down, local_addr=('127.0.0.1', int(LP)))
    try:
        await asyncio.sleep(400)
    finally:
        print('最大数据包 %d 字节' % biggest, flush=True)

import signal
signal.signal(signal.SIGTERM, lambda *_: (print('最大数据包 %d 字节' % biggest, flush=True), sys.exit(0)))
asyncio.run(main())
