#!/usr/bin/env bash
set -euo pipefail
prefix=ghcr.io/oumaymabelgharib-a11y/lab17-user-service
for tag in user-service:1.0 product-service:1.0 order-service:1.0 user-service:1.1; do
  docker push "${prefix}:${tag/:/-}"
  docker pull "${prefix}:${tag/:/-}"
done
