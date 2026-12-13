#!/usr/bin/env bash
# Use a MongoDB server the way an application does, so that its bundled libraries all run: WiredTiger with the
# snappy, zstd and zlib block compressors, text and geo indexes, Decimal128 arithmetic, regular expressions, the
# aggregation pipeline, server-side JavaScript, a transaction and a change stream (it runs as a one-member
# replica set), password hashing, and a full validation of the data files. Then it is stopped and started again
# on the same files, which replays the journal and re-reads every checksum.
#
#   mongodb-test.sh <mongod binary> [command to run it with...]
#   mongodb-test.sh ./mongod qemu-x86_64 -cpu Conroe
#
# Needs python3 with pymongo (Debian/Ubuntu: python3-pymongo). LIMIT=<seconds> for each wait, default 900.
# PORT=<port> to listen on, default 27817.
set -uo pipefail
bin=$(readlink -f "$1"); shift
run=("$@" "$bin")
LIMIT=${LIMIT:-900}
PORT=${PORT:-27817}
failed=0
check() {   # check <what> <command...>
  local what=$1 rc=0; shift
  "$@" || rc=$?
  if [ $rc -eq 0 ]; then echo "PASS  $what"; else echo "FAIL  $what (exit $rc)"; failed=1; fi
}

work=$(mktemp -d) && cd "$work" || exit 1
mkdir data

cat > use.py <<'EOF'
import datetime, decimal, sys, time
import pymongo
from bson.decimal128 import Decimal128

port, phase, limit = int(sys.argv[1]), sys.argv[2], int(sys.argv[3])
c = pymongo.MongoClient("127.0.0.1", port, directConnection=True,
                        serverSelectionTimeoutMS=limit * 1000, socketTimeoutMS=limit * 1000)
if phase == "first":
    try:
        c.admin.command("replSetInitiate", {"_id": "rs0", "members": [{"_id": 0, "host": "127.0.0.1:%d" % port}]})
    except pymongo.errors.OperationFailure as e:
        if "already initialized" not in str(e):
            raise
deadline = time.time() + limit
while not c.admin.command("hello").get("isWritablePrimary"):
    if time.time() > deadline:
        sys.exit("never became primary")
    time.sleep(1)
print("server", c.server_info()["version"], "is primary")
db = c.legacytest
col = db.things

if phase == "again":
    assert col.count_documents({}) == 2001, col.count_documents({})
    assert col.find_one({"_id": 1})["tx"] == 1
    for name in ("things", "c_snappy", "c_zstd", "c_zlib"):
        assert db.command("validate", name, full=True)["valid"], name
    print("OK after restart")
    sys.exit(0)

col.drop()
col.insert_many([{
    "_id": i, "n": i, "s": "item %d" % i, "tags": ["a", "b"] if i % 2 else ["c"],
    "price": Decimal128("%d.25" % i), "loc": {"type": "Point", "coordinates": [i % 90, i % 45]},
    "t": datetime.datetime(2026, 1, 1) + datetime.timedelta(hours=i), "blob": "x" * 500,
} for i in range(2000)])
col.create_index([("n", 1)])
col.create_index([("s", "text")])
col.create_index([("loc", "2dsphere")])
col.create_index([("tags", 1), ("n", -1)])
assert col.count_documents({"n": {"$gte": 1000}}) == 1000
assert col.count_documents({"$text": {"$search": "item"}}) == 2000
assert col.count_documents({"s": {"$regex": "^item 1[0-9]{2}$"}}) == 100
near = list(col.find({"loc": {"$near": {"$geometry": {"type": "Point", "coordinates": [10, 10]},
                                        "$maxDistance": 500000}}}).limit(5))
assert near and near[0]["loc"]["coordinates"] == [10, 10], near[:1]
print("indexes: b-tree, text, 2dsphere, compound")

r = list(col.aggregate([
    {"$match": {"n": {"$lt": 100}}},
    {"$group": {"_id": {"$mod": ["$n", 10]}, "total": {"$sum": "$price"}, "c": {"$sum": 1}}},
    {"$sort": {"_id": 1}}]))
assert len(r) == 10 and r[0]["c"] == 10 and r[0]["total"].to_decimal() == decimal.Decimal("452.5"), r[:1]
db.other.drop()
db.other.insert_many([{"k": i, "v": i * i} for i in range(100)])
r = list(col.aggregate([
    {"$match": {"n": {"$lt": 5}}},
    {"$lookup": {"from": "other", "localField": "n", "foreignField": "k", "as": "o"}},
    {"$project": {"v": {"$first": "$o.v"}, "d": {"$dateToString": {"format": "%Y-%m-%dT%H", "date": "$t"}}}},
    {"$sort": {"_id": 1}}]))
assert [x["v"] for x in r] == [0, 1, 4, 9, 16] and r[1]["d"] == "2026-01-01T01", r
print("aggregation: $group with Decimal128, $lookup, dates")

assert len(list(col.find({"$where": "this.n % 500 == 0"}))) == 4
body = ("function(n) { return [n * 6, JSON.stringify({a: n}), 'x'.repeat(3), Math.sqrt(49), "
        "/it(em)/.exec('item')[1], 'needle in a haystack'.indexOf('hay')].join('|') }")
r = list(col.aggregate([{"$match": {"n": 7}},
                        {"$project": {"f": {"$function": {"body": body, "args": ["$n"], "lang": "js"}}}}]))
assert r[0]["f"] == '42|{"a":7}|xxx|7|em|12', r
print("server-side JavaScript: $where, $function")

for comp in ("snappy", "zstd", "zlib"):
    name = "c_" + comp
    db[name].drop()
    db.create_collection(name, storageEngine={"wiredTiger": {"configString": "block_compressor=" + comp}})
    db[name].insert_many([{"i": i, "pad": ("lorem ipsum %d " % i) * 200} for i in range(500)])
    assert db[name].count_documents({}) == 500
print("block compressors: snappy, zstd, zlib")

with c.start_session() as s:
    with s.start_transaction():
        col.update_one({"_id": 1}, {"$set": {"tx": 1}}, session=s)
        db.other.insert_one({"k": 1000}, session=s)
assert col.find_one({"_id": 1})["tx"] == 1
with col.watch() as stream:
    col.insert_one({"_id": 99999})
    assert stream.next()["operationType"] == "insert"
print("transaction, change stream")

try:
    c.admin.command("dropUser", "legacy")
except pymongo.errors.OperationFailure:
    pass
c.admin.command("createUser", "legacy", pwd="secret", roles=["root"])
for name in ("things", "c_snappy", "c_zstd", "c_zlib"):
    assert db.command("validate", name, full=True)["valid"], name
c.admin.command("fsync")
print("OK")
EOF

# serve <log>: start the server in the background; its process id is in $pid.
serve() {
  "${run[@]}" --dbpath data --port "$PORT" --bind_ip 127.0.0.1 --replSet rs0 --nounixsocket \
    --wiredTigerCacheSizeGB 0.5 --logpath "$1" >"$1.out" 2>&1 &
  pid=$!
}
# stop: ask it to shut down as `systemctl stop` does; it must exit cleanly.
stop() {
  local i rc
  kill -TERM $pid 2>/dev/null
  for i in $(seq 1 "$LIMIT"); do kill -0 $pid 2>/dev/null || break; sleep 1; done
  if kill -0 $pid 2>/dev/null; then echo "  did not stop within ${LIMIT}s"; kill -9 $pid; wait $pid 2>/dev/null; return 1; fi
  wait $pid; rc=$?
  [ $rc -eq 0 ] || echo "  exit $rc"
  return $rc
}
# The client gives up if the server died meanwhile, instead of waiting out its own timeouts.
use() {
  python3 use.py "$PORT" "$1" "$LIMIT" &
  local py=$! rc
  while kill -0 $py 2>/dev/null; do
    kill -0 $pid 2>/dev/null || { echo "  the server exited"; kill $py 2>/dev/null; break; }
    sleep 2
  done
  wait $py; rc=$?
  return $rc
}

check "--version" bash -c '"$@" --version | grep -m1 "db version v[0-9]"' _ "${run[@]}"
serve first.log
check "store, index, query, aggregate, JavaScript, compress, transact" use first
check "clean shutdown" stop
serve again.log
check "restart on the same files: journal replay, every checksum" use again
check "clean shutdown again" stop

if grep -qsE 'Illegal instruction|SIGILL' ./*.log ./*.out; then
  echo "FAIL  the server crashed"; failed=1
fi
if [ $failed -ne 0 ]; then
  for f in first.log.out again.log.out first.log again.log; do
    [ -s "$f" ] && { echo "--- $f (end)"; tail -c 3000 "$f"; echo; }
  done
fi
cd / && rm -rf "$work"
exit $failed
