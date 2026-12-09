import os
import re
import json
import sys


runtimes = json.load(sys.stdin)['devices']
iphones = [
    (tuple(map(int, version.group(1).split('-'))), device)
    for runtime, devices in runtimes.items() if (version := re.search(r'\.iOS-(\d+(?:-\d+)*)', runtime))
    for device in devices if device['isAvailable'] and device['name'].startswith('iPhone')
]
major = os.environ.get('WW_IOS_MAJOR', '')
if major.isdigit():
    iphones = [item for item in iphones if item[0][0] == int(major)]
if not iphones:
    raise SystemExit('No available iPhone simulator on this runner')
_, device = max(iphones, key=lambda pair: (pair[0], pair[1]['name'].endswith('Pro Max'), pair[1]['name']))
print(device['udid'])
