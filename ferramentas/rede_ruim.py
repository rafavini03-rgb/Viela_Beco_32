"""Simula rede ruim entre dois jogos: python rede_ruim.py PORTA_ENTRADA PORTA_HOST ATRASO_MS VARIACAO_MS PERDA_% SEGUNDOS
O atraso vale para cada sentido."""
import heapq, random, select, socket, sys, time
ent, host, atraso, var, perda, dur = int(sys.argv[1]), int(sys.argv[2]), *map(float, sys.argv[3:7])
a = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); a.bind(("127.0.0.1", ent))
b = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); b.bind(("127.0.0.1", 0))
cliente, fila, n, fim = None, [], 0, time.time() + dur
while time.time() < fim:
    espera = max(0, min(0.01, fila[0][0] - time.time())) if fila else 0.01
    for s in select.select([a, b], [], [], espera)[0]:
        try:
            d, de = s.recvfrom(65535)
        except ConnectionResetError:
            continue
        if s is a: cliente = de
        if random.random() * 100 >= perda:
            n += 1
            heapq.heappush(fila, (time.time() + (atraso + random.uniform(-var, var)) / 1000, n, s is a, d))
    while fila and fila[0][0] <= time.time():
        _, _, vai, d = heapq.heappop(fila)
        if vai: b.sendto(d, ("127.0.0.1", host))
        elif cliente: a.sendto(d, cliente)
