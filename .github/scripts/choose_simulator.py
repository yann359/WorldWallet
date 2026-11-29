import json
import sys


runtimes = json.load(sys.stdin)['devices']
iphones = [
    (tuple(map(int, runtime.split('.iOS-')[-1].split('-'))), device)
    for runtime, devices in runtimes.items() if '.iOS-' in runtime
    for device in devices if device['isAvailable'] and device['name'].startswith('iPhone')
]
if not iphones:
    raise SystemExit('No available iPhone simulator on this runner')
_, device = max(iphones, key=lambda pair: (pair[0], pair[1]['name'].endswith('Pro Max'), pair[1]['name']))
print(device['udid'])
