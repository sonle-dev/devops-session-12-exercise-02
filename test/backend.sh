#!/bin/sh
# Giả lập Spring Boot xuất báo cáo mất 90 giây
while read -r line; do [ "$(printf %s "$line" | tr -d '\r')" = "" ] && break; done
sleep 90
printf 'HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 13\r\nConnection: close\r\n\r\nBao cao xong\n'
