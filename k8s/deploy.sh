#!/bin/bash
# ============================================================
# 微服務 K8s 部署腳本
# 執行位置：在 microservicecloud/ 專案根目錄執行
#   bash k8s/deploy.sh
# ============================================================
set -e

NS="microservice"
K8S="k8s"

wait_ready() {
  local label=$1
  local timeout=${2:-180s}
  echo "  等待 $label 就緒 (timeout: $timeout)..."
  kubectl -n $NS wait --for=condition=ready pod -l "app=$label" --timeout=$timeout
}

echo "======================================================"
echo " Step 1: Namespace + Secret + ConfigMap"
echo "======================================================"
kubectl apply -f $K8S/namespace.yml
kubectl apply -f $K8S/secret.yml
kubectl apply -f $K8S/configmap.yml

echo ""
echo "======================================================"
echo " Step 2: 基礎設施 (MySQL / RabbitMQ / Zipkin)"
echo "======================================================"
kubectl apply -f $K8S/mysql.yml
kubectl apply -f $K8S/rabbitmq.yml
kubectl apply -f $K8S/zipkin.yml

wait_ready "mysql"     "180s"
wait_ready "rabbitmq"  "180s"
wait_ready "zipkin"    "120s"

echo ""
echo "======================================================"
echo " Step 3: Eureka 服務發現"
echo "======================================================"
kubectl apply -f $K8S/eureka.yml

wait_ready "eureka-7001" "120s"
wait_ready "eureka-7002" "120s"

echo ""
echo "======================================================"
echo " Step 4: Config Server"
echo "======================================================"
kubectl apply -f $K8S/config-server.yml

wait_ready "config-server" "120s"

echo ""
echo "======================================================"
echo " Step 5: 業務服務 (Provider / Consumer / Gateway)"
echo "======================================================"
kubectl apply -f $K8S/provider.yml
kubectl apply -f $K8S/consumer.yml
kubectl apply -f $K8S/gateway.yml

wait_ready "provider" "180s"
wait_ready "consumer" "180s"
wait_ready "gateway"  "180s"

echo ""
echo "======================================================"
echo " Step 6: 監控 (Prometheus / Grafana)"
echo "======================================================"
kubectl apply -f $K8S/prometheus-configmap.yml
kubectl apply -f $K8S/prometheus-deployment.yml
kubectl apply -f $K8S/prometheus-service.yml
kubectl apply -f $K8S/grafana.yml

echo ""
echo "======================================================"
echo " 部署完成！"
echo "======================================================"
echo ""
echo "Pod 狀態："
kubectl -n $NS get pods -o wide
echo ""
echo "Service 狀態："
kubectl -n $NS get svc
echo ""

# 取得任一 Node IP
NODE_IP=$(kubectl get nodes -o jsonpath='{.items[0].status.addresses[?(@.type=="InternalIP")].address}')
echo "存取地址 (Node IP: $NODE_IP)："
echo "   Gateway:        http://$NODE_IP:30527"
echo "   Eureka 7001:    http://$NODE_IP:30701"
echo "   Eureka 7002:    http://$NODE_IP:30702"
echo "   Zipkin:         http://$NODE_IP:30411"
echo "   RabbitMQ UI:    http://$NODE_IP:30672"
echo "   Prometheus:     http://$NODE_IP:30090"
echo "   Grafana:        http://$NODE_IP:30030"
