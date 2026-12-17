"""Print every slot of a batch's dates, with slot ids and source hashes, for reading."""
import sys, os, datetime as dt
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import coverage as c
n = int(sys.argv[1]); root = sys.argv[2] if len(sys.argv) > 2 else "C:/PleaseRemainOnTheLine"
s, e = {k: (a, b) for k, a, b in c.batch_windows()}[n]
dates = {(s + dt.timedelta(days=i)).isoformat() for i in range((e - s).days + 1)}
slots = c.load_slots(root)
for k in sorted(slots, key=lambda k: (k[:10], k)):
    if k[:10] in dates:
        v = slots[k]
        print(f"## {k} [{c.sha(v)}]")
        print(c.render_value(v).replace("\n>\n", "\n"))
