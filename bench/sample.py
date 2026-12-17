import json, subprocess, threading, time

def sh(*a):
    return subprocess.run(['kubectl', '--request-timeout=15s', *a], capture_output=True, text=True).stdout

nodes = [n.split('/')[1] for n in sh('get', 'nodes', '-o', 'name').split()]
lock = threading.Lock()

def one(node, t):
    try:
        pods = json.loads(sh('get', '--raw', f'/api/v1/nodes/{node}/proxy/stats/summary')).get('pods', [])
    except ValueError:
        return
    for p in pods:
        ns, name = p['podRef']['namespace'], p['podRef']['name']
        if ns in ('bench', 'velero', 'plakar') and not name.startswith('virt-launcher'):
            with lock:
                print(f'{t:.0f}', node, ns, name, p.get('memory', {}).get('workingSetBytes', ''),
                      p.get('cpu', {}).get('usageCoreNanoSeconds', ''), sep='\t', flush=True)

while True:
    t = time.time()
    threads = [threading.Thread(target=one, args=(n, t)) for n in nodes]
    for x in threads:
        x.start()
    for x in threads:
        x.join()
    time.sleep(max(0, 5 - (time.time() - t)))
