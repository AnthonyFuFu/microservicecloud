#!/bin/bash
# ============================================================
# 在 master 節點上：建置 Spring Boot JAR + Docker Image
# 並分發到所有 worker 節點
#
# 前置條件（master）：
#   - Java 21、Maven 已安裝
#   - Docker 已安裝（用來 build image）
#   - SSH key 已設定到 node1/node2（ssh-keygen + ssh-copy-id）
#   - node1/node2 已設定 ctr 免密碼 sudo
#
# 執行方式（在 /opt/microservicecloud 目錄下）：
#   bash k8s/build-images.sh
# ============================================================

# ============================================================
# ★ 請依實際環境修改
# ============================================================
PROJECT_DIR="/opt/microservicecloud"
NODE1_IP="192.168.126.129"
NODE1_USER="node1"
NODE2_IP="192.168.126.130"
NODE2_USER="node2"
TMP_DIR="/tmp/k8s-images"
# ============================================================

IMAGES=(
  "microservicecloud-eureka"
  "microservicecloud-config"
  "microservicecloud-provider"
  "microservicecloud-consumer"
  "microservicecloud-gateway"
)

MODULE_MAP=(
  "microservicecloud-eureka:eureka"
  "microservicecloud-config:config"
  "microservicecloud-provider:provider"
  "microservicecloud-consumer:consumer"
  "microservicecloud-gateway:gateway"
)

mkdir -p "$TMP_DIR"

echo "=================================================="
echo " [1/4] Maven 建置所有模組"
echo "=================================================="
cd "$PROJECT_DIR"
mvn clean package -DskipTests -q
echo "Maven 建置完成"

echo "=================================================="
echo " [2/4] Docker 建置 Image"
echo "=================================================="
for entry in "${MODULE_MAP[@]}"; do
  IMAGE="${entry%%:*}"
  MODULE="${entry##*:}"
  echo "Building $IMAGE from $MODULE/ ..."
  docker build -t "${IMAGE}:latest" "${PROJECT_DIR}/${MODULE}/"
done
echo "Image 建置完成"

echo "=================================================="
echo " [3/4] 在 master 本身匯入 Image 到 containerd"
echo "=================================================="
for IMAGE in "${IMAGES[@]}"; do
  echo "Saving $IMAGE ..."
  docker save "${IMAGE}:latest" -o "${TMP_DIR}/${IMAGE}.tar"
  echo "Importing $IMAGE into master containerd ..."
  sudo ctr -n k8s.io images import "${TMP_DIR}/${IMAGE}.tar"
done
echo "master 匯入完成"

echo "=================================================="
echo " [4/4] 分發 Image 到 node1、node2"
echo "=================================================="
for ENTRY in "${NODE1_USER}@${NODE1_IP}" "${NODE2_USER}@${NODE2_IP}"; do
  echo ""
  echo "--- 傳送到 $ENTRY ---"
  for IMAGE in "${IMAGES[@]}"; do
    echo "  scp $IMAGE ..."
    scp "${TMP_DIR}/${IMAGE}.tar" "${ENTRY}:/tmp/"
    echo "  import $IMAGE on $ENTRY ..."
    ssh "$ENTRY" "sudo ctr -n k8s.io images import /tmp/${IMAGE}.tar && rm /tmp/${IMAGE}.tar"
  done
done

# 清理暫存
rm -rf "$TMP_DIR"

echo ""
echo "=================================================="
echo " 所有 Image 分發完成！"
echo "=================================================="
echo ""
echo "確認 Image 已在 master："
sudo ctr -n k8s.io images list | grep microservicecloud
