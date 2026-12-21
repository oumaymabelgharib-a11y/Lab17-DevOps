#!/usr/bin/env bash
set -euo pipefail
prefix=ghcr.io/oumaymabelgharib-a11y/lab17-devops
docker network create lab17
trap 'docker rm -f user-service product-service order-service user-v2; docker network rm lab17' EXIT
for tag in user-service:1.0 product-service:1.0 order-service:1.0 user-service:1.1; do
  docker build --label "org.opencontainers.image.source=https://github.com/oumaymabelgharib-a11y/Lab17-DevOps" \
    --build-arg VERSION="${tag##*:}" -t "${prefix}:${tag/:/-}" "${tag%:*}"
done
for service in user product order; do
  case "$service" in user) port=8081;; product) port=8082;; order) port=8083;; esac
  docker run --network lab17 --name "$service-service" -d -p "127.0.0.1:$port:$port" \
    -e USER_SERVICE_URL=http://user-service:8081 -e PRODUCT_SERVICE_URL=http://product-service:8082 \
    "${prefix}:$service-service-1.0"
  curl -fsS --retry 30 --retry-delay 2 --retry-all-errors "http://localhost:$port/actuator/health" | jq -e '.status=="UP"'
done
curl -fsS http://localhost:8083/orders | jq -e '.[0].users[0].name=="Lina" and .[0].products[0].id==42'
docker run -d --name user-v2 -p 127.0.0.1:8084:8081 "${prefix}:user-service-1.1"
curl -fsS --retry 30 --retry-delay 2 --retry-all-errors http://localhost:8084/users | jq -e '.[0].version=="1.1"'
for tag in user-service:1.0 product-service:1.0 order-service:1.0 user-service:1.1; do
  docker push "${prefix}:${tag/:/-}"
  docker pull "${prefix}:${tag/:/-}"
done
