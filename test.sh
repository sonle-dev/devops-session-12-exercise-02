#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
fail() { echo "FAIL: $1"; exit 1; }
# Kiểm tra bằng Docker: ./test.sh
# Mất khoảng 95 giây vì phải chờ thật: Backend giả lập xử lý 90 giây.
C=s12e2
trap 'docker rm -f $C >/dev/null 2>&1' EXIT
docker rm -f $C >/dev/null 2>&1 || true
docker create --name $C -p 8102:80 -p 8112:81 nginx:alpine >/dev/null
docker cp -q api.example.com.conf $C:/etc/nginx/conf.d/default.conf
docker cp -q test/truoc-khi-sua.conf $C:/etc/nginx/conf.d/truoc.conf
docker cp -q test/backend.sh $C:/backend.sh
docker start $C >/dev/null
# Cho localhost chỉ ứng với 127.0.0.1, giống file /etc/hosts mặc định của Ubuntu
docker exec $C sh -c 'grep -v "^::1" /etc/hosts > /tmp/h; cat /tmp/h > /etc/hosts; nginx -s reload' 2>/dev/null
docker exec -d $C sh -c 'nc -lk -p 8080 -e sh /backend.sh'
sleep 2
echo "== 1. nginx -t"; docker exec $C nginx -t 2>&1

T=$(mktemp -d)
call() { curl -s -o "$T/$1.body" -w '%{http_code} %{time_total}' -H 'Host: api.example.com' "http://localhost:$2/api/export/bao-cao" > "$T/$1"; }
call truoc 8112 & call sau 8102 & wait
echo "== 2. Backend xử lý 90 giây"
read -r c1 t1 < "$T/truoc" || true; read -r c2 t2 < "$T/sau" || true
echo "Cấu hình cũ : HTTP $c1 sau ${t1}s"
echo "Cấu hình mới: HTTP $c2 sau ${t2}s, nội dung: $(cat "$T/sau.body")"
rm -rf "$T"
[[ $c1 == 504 && $c2 == 200 ]] || fail "kết quả khác dự đoán"
docker logs $C 2>&1 | grep -m1 'upstream timed out'
echo "== PASS"
