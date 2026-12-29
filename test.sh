#!/bin/sh
# Runs all tests with two storages, SeaweedFS and Garage, in temporary containers that are removed afterwards.
#
# Environment variables: TERIUM is the Tetramorium executable, and CPUS the cores to use, like `11` or `0-3`.
set -e
cd "$(dirname "$0")"
terium=$(command -v "${TERIUM:-terium}")
work=$(mktemp -d)
one=s3-weed-$$ two=s3-garage-$$
trap 'docker rm -f -v "$one" "$two" >/dev/null 2>&1; rm -rf "$work"' EXIT
trap 'exit 1' INT TERM
key=GK0123456789abcdef01234567 secret=0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef

cat > "$work/weed.json" <<END
{"identities": [{"name": "me", "credentials": [{"accessKey": "$key", "secretKey": "$secret"}], "actions": ["Admin", "Read", "Write", "List", "Tagging"]}]}
END
cat > "$work/garage.toml" <<END
metadata_dir = "/tmp/meta"
data_dir = "/tmp/data"
db_engine = "sqlite"
replication_factor = 1
rpc_bind_addr = "[::]:3901"
rpc_secret = "$secret"
[s3_api]
s3_region = "garage"
api_bind_addr = "[::]:3900"
END
chmod 755 "$work"; chmod 644 "$work"/*
run="docker run -d ${CPUS:+--cpuset-cpus $CPUS} --memory 1g"
$run --name "$one" -p 127.0.0.1::8333 -v "$work/weed.json:/weed.json:ro" chrislusf/seaweedfs:latest server -dir=/data -s3 -s3.config=/weed.json -master.volumeSizeLimitMB=64 >/dev/null
$run --name "$two" -p 127.0.0.1::3900 -v "$work/garage.toml:/etc/garage.toml:ro" dxflrs/garage:v2.1.0 >/dev/null
port() { docker port "$1" "$2" | head -1 | sed 's/.*://'; }

tries=0
until docker exec "$two" /garage status >/dev/null 2>&1; do tries=$((tries + 1)); [ $tries -lt 100 ] || { docker logs "$two"; exit 1; }; sleep 0.3; done
garage() { docker exec "$two" /garage "$@" >/dev/null 2>&1; }
garage layout assign -z a -c 1G "$(docker exec "$two" /garage node id -q | cut -d@ -f1)"
garage layout apply --version 1
garage key import --yes "$key" "$secret"
garage bucket create things
garage bucket allow --read --write --owner things --key "$key"
tries=0
until echo "s3.bucket.create -name things" | docker exec -i "$one" weed shell 2>/dev/null | grep -q "things"; do tries=$((tries + 1)); [ $tries -lt 100 ] || { docker logs "$one"; exit 1; }; sleep 0.5; done
tries=0
until curl -s -o /dev/null "http://127.0.0.1:$(port "$one" 8333)/"; do tries=$((tries + 1)); [ $tries -lt 100 ] || exit 1; sleep 0.3; done

export S3_KEY=$key S3_SECRET=$secret S3_MUST=1 S3_MANY=1
echo "SeaweedFS"; S3_ENDPOINT="http://127.0.0.1:$(port "$one" 8333)" ${CPUS:+taskset -c $CPUS} "$terium" test
echo "Garage"; S3_ENDPOINT="http://127.0.0.1:$(port "$two" 3900)" S3_REGION=garage ${CPUS:+taskset -c $CPUS} "$terium" test
