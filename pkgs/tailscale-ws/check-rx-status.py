"""Compare the two CLI snapshots of a new, idle, unauthenticated daemon."""
import json
from pathlib import Path
import sys

status = json.loads(Path(sys.argv[1]).read_text())
if status.get("EphemeralRequested") is not True or status.get("Ephemeral", False) is not None:
    sys.exit("expected a local ephemeral request without a server report")
print("check: ephemeral requested, server report unknown")
name = "magicsock_udp_rxq_overflows"
values = [line.split()[1:] for line in Path(sys.argv[2]).read_text().splitlines()
          if line.split()[:1] == [name]]
key = "UDPReceiveQueueDrops"
if not values:
    if key in status:
        sys.exit("status reports UDP receive drops but the metric is absent")
    print("check: UDP receive counter not registered; status field absent")
elif len(values) != 1 or len(values[0]) != 1 or not values[0][0].isascii() or not values[0][0].isdecimal():
    sys.exit("unexpected UDP receive metric")
elif type(status.get(key)) is not int or status[key] != int(values[0][0]):
    sys.exit("status and debug metrics differ for the UDP receive counter")
else:
    print(f"check: UDP receive counter {status[key]} in status and debug metrics")
