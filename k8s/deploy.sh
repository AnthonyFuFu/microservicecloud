#!/bin/bash
echo "🚀 開始部署微服務到 Kubernetes..."

echo "📦 Step 1: Namespace + Config"
kubectl apply -f k8s/namespace.yml
kubectl apply -f k8s/secret.yml
kubectl apply -f k8s/configmap.yml

echo "🗄️ Step 2: 基礎設施"
kubectl apply -f k8s/mysql.yml
kubectl apply -f k8s/rabbitmq.yml
kubectl apply -f k8s/zipkin.yml

echo "⏳ 等待基礎設施就緒..."
kubectl -n microservice wait --for=condition=ready pod -l app=mysql --timeout=120s
kubectl -n microservice wait --for=condition=ready pod -l app=rabbitmq --timeout=120s

echo "🔍 Step 3: Eureka + Config Server"
kubectl apply -f k8s/eureka.yml
kubectl apply -f k8s/config-server.yml

echo "⏳ 等待就緒..."
sleep 30

echo "⚙️ Step 4: 業務服務"
kubectl apply -f k8s/provider.yml
kubectl apply -f k8s/consumer.yml
kubectl apply -f k8s/gateway.yml

echo "📊 Step 5: 監控"
kubectl apply -f k8s/prometheus-configmap.yml
kubectl apply -f k8s/prometheus-deployment.yml
kubectl apply -f k8s/prometheus-service.yml
kubectl apply -f k8s/grafana.yml

echo "✅ 部署完成！"
echo ""
echo "📋 Pod 狀態："
kubectl -n microservice get pods
echo ""
echo "🔗 存取地址："
echo "   Gateway:    http://localhost:30527"
echo "   Zipkin:     http://localhost:30411"
echo "   Prometheus: http://localhost:30090"
echo "   Grafana:    http://localhost:30030"
