#!/usr/bin/env bash
set -euo pipefail
test "$(kubectl config current-context)" = minikube
kubectl cluster-info
kubectl get nodes
prefix=ghcr.io/oumaymabelgharib-a11y/lab17-user-service
for tag in user-service:1.0 product-service:1.0 order-service:1.0 user-service:1.1; do
  minikube image load "${prefix}:${tag/:/-}"
done
cd k8s-manifests
k() { kubectl -n microservices-lab "$@"; }
kubectl apply -f namespace.yaml
kubectl apply -f config.yaml
kubectl apply -f .
check() {
  local app=$1 count=$2
  k rollout status "deployment/$app-service" --timeout=300s
  for attempt in {1..60}; do
    if [[ $(k get pods -l "app=$app-service" -o name | wc -l) -eq $count &&
          $(k get deployment "$app-service" -o jsonpath='{.status.readyReplicas}') == "$count" ]]; then
      k wait --for=condition=Ready pods -l "app=$app-service" --timeout=120s
      echo "PASS $app ready=$count"
      return
    fi
    sleep 2
  done
  return 1
}
for app in user product order; do check "$app" 2; done
k get pods,deployments,services
k logs -l app=user-service --tail=8
k run temp-curl --restart=Never --image=curlimages/curl:8.12.1 --command -- sleep 1800
k wait --for=condition=Ready pod/temp-curl --timeout=150s
internal() { k exec temp-curl -- curl -fsS --max-time 15 "http://$1"; }
for host in user-service:8081 product-service:8082 order-service:8083; do
  internal "$host/health" | jq -e '.status=="UP"'
  internal "$host/actuator/health" | jq -e '.status=="UP"'
done
internal user-service:8081/users | jq -e '.[0].name=="Lina"'
internal product-service:8082/products | jq -e '.[0].id==42'
orders() {
  internal order-service:8083/orders | tee /dev/stderr | jq -e '.[0].users[0].name=="Lina" and .[0].products[0].name=="Clavier"'
  echo "PASS DNS and aggregated orders"
}
orders
url="http://$(minikube ip):30081/users"
version() {
  curl -fsS --max-time 10 "$url" | jq -e --arg v "$1" '.[0].version==$v'
  echo "PASS gateway 30081 version=$1"
}
version 1.0
for count in 4 1; do
  k scale deployment product-service --replicas="$count"
  check product "$count"
  k get pods -l app=product-service
done
names() { k get pods -l app=user-service -o name | sort; }
before=$(names)
old=$(head -1 <<< "$before")
k delete "$old"
check user 2
after=$(names)
new=$(comm -13 <(echo "$before") <(echo "$after"))
test -n "$new"
echo "PASS self-healing $old -> $new"
k describe "$new"
dep=deployment/user-service
sed 's/user-service-1.0/user-service-1.1/' user-deployment.yaml | k apply -f -
samples=0
for i in {1..300}; do
  curl -fsS --max-time 5 "$url" | jq -e '.[0].name=="Lina"' >/dev/null
  samples=$((samples+1))
  if k rollout status "$dep" --watch=false | grep -q 'successfully rolled out'; then break; fi
  sleep 1
done
check user 2
version 1.1
echo "PASS rolling update HTTP samples=$samples"
code=$(curl -sS -o /dev/null -w '%{http_code}' "$url?simulateError=true")
test "$code" = 500
echo "PASS simulated regression HTTP $code"
k rollout history "$dep"
k rollout undo "$dep"
check user 2
version 1.0
curl -fsS "$url?simulateError=true" | jq -e '.[0].version=="1.0"'
images=$(k get pods -l app=user-service -o jsonpath='{.items[*].spec.containers[*].image}')
test "$images" = "${prefix}:user-service-1.0 ${prefix}:user-service-1.0"
echo "PASS rollback HTTP 200 $images"
orders
k rollout history "$dep"
k describe "$dep"
k get events --sort-by=.lastTimestamp
k delete pod temp-curl
