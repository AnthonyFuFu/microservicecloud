# 🚀 部署方式

## ⚙️ 環境部署

### 前置需求

| 工具             | 版本   | 用途                     |
| ---------------- | ------ | ------------------------ |
| Java             | 21     | 執行環境                  |
| Maven            | 3.8+   | 專案建置與打包            |
| MySQL            | 8.0    | 資料庫                    |
| Docker Desktop   | latest | 容器化部署 + K8s          |

### hosts 設定

Eureka 叢集在本機執行時，需修改 hosts 檔案以解析自訂 hostname：

- **Windows**：`C:\Windows\System32\drivers\etc\hosts`（以**系統管理員**開啟）
- **Mac / Linux**：`/etc/hosts`

在檔案最後加入：

```
127.0.0.1  eureka7001
127.0.0.1  eureka7002
```

> ⚠️ **為什麼不能用 localhost？**
> Eureka 用 `eureka.instance.hostname` 判斷對方是否為自己。
> 若兩台 hostname 都是 `localhost`，Eureka 會認為 peer 就是自己，跳過同步複製。
>
> 💡 Docker / K8s 環境中**不需要改 hosts**，容器名稱會自動解析。

### Eclipse 啟動設定（Spring Profile）

```
右鍵啟動類 → Run As → Run Configurations → Arguments Tab → Program arguments
```

| 實例        | Program arguments                     |
| ----------- | ------------------------------------- |
| Eureka 7001 | `--spring.profiles.active=eureka7001` |
| Eureka 7002 | `--spring.profiles.active=eureka7002` |

驗證 Profile 生效 — Console 開頭應出現：

```
The following 1 profile is active: "eureka7001"
Tomcat started on port 7001
```

---

## 🚀 啟動方式

### 方式一：本機開發（手動啟動）

```
① Eureka 7001    （port 7001）   ← 註冊中心
② Eureka 7002    （port 7002）   ← 註冊中心
③ Config Server   （port 8888）   ← 配置中心（業務服務之前啟動）
④ RabbitMQ        （port 5672）   ← 訊息隊列（Docker 啟動）
⑤ Provider        （port 8001）   ← 服務提供者
⑥ Consumer        （port 9001）   ← 服務消費者
⑦ Gateway         （port 9527）   ← API 閘道
```

> 💡 啟動 7001 時會報連不到 7002 的錯誤，這是正常的，等 7002 啟動後會自動連上。

RabbitMQ 本機啟動：

```bash
docker run -d --name rabbitmq -p 5672:5672 -p 15672:15672 rabbitmq:3-management
```

---

### 方式二：Docker Compose（一鍵啟動）

```bash
# 1. 打包所有模組
mvn clean package -DskipTests

# 2. 建置 Image + 啟動所有容器
docker-compose up -d --build

# 3. 查看所有容器狀態
docker-compose ps

# 4. 查看特定服務日誌
docker-compose logs -f provider

# 5. 停止所有容器
docker-compose down

# 6. 停止並清除所有資料
docker-compose down -v
```

Docker 啟動順序（自動管理）：

```
mysql              → 最先啟動
eureka7001/7002    → 等 mysql 之後
config-server      → 等 eureka 就緒
zipkin / rabbitmq  → 獨立啟動
provider           → 等 config-server + mysql + zipkin + rabbitmq 就緒
consumer           → 等 config-server + zipkin + rabbitmq 就緒
gateway            → 等 config-server + zipkin 就緒
prometheus         → 等業務服務啟動
grafana            → 等 prometheus 啟動
```

---

### 方式三：Kubernetes（容器編排）

> 完整叢集建立方式見 [K8s 叢集安裝指南](k8s-cluster.md)。
> 以下為叢集建好後的部署操作。

#### 一鍵部署

```bash
# 使用部署腳本
chmod +x k8s/deploy.sh
./k8s/deploy.sh
```

或手動按順序部署：

```bash
# Step 1: Namespace + Config
kubectl apply -f k8s/namespace.yml
kubectl apply -f k8s/secret.yml
kubectl apply -f k8s/configmap.yml

# Step 2: 基礎設施
kubectl apply -f k8s/mysql.yml
kubectl apply -f k8s/rabbitmq.yml
kubectl apply -f k8s/zipkin.yml

# Step 3: 等待基礎設施就緒
kubectl -n microservice wait --for=condition=ready pod -l app=mysql --timeout=120s
kubectl -n microservice wait --for=condition=ready pod -l app=rabbitmq --timeout=120s

# Step 4: 註冊中心 + 配置中心
kubectl apply -f k8s/eureka.yml
kubectl apply -f k8s/config-server.yml

# Step 5: 等待就緒
kubectl -n microservice wait --for=condition=ready pod -l app=eureka-7001 --timeout=120s
kubectl -n microservice wait --for=condition=ready pod -l app=eureka-7002 --timeout=120s
kubectl -n microservice wait --for=condition=ready pod -l app=config-server --timeout=120s

# Step 6: 業務服務
kubectl apply -f k8s/provider.yml
kubectl apply -f k8s/consumer.yml
kubectl apply -f k8s/gateway.yml

# Step 7: 監控
kubectl apply -f k8s/prometheus-configmap.yml
kubectl apply -f k8s/prometheus-deployment.yml
kubectl apply -f k8s/prometheus-service.yml
kubectl apply -f k8s/grafana.yml
```

#### 常用 kubectl 指令

```bash
# 查看所有 Pod
kubectl -n microservice get pods

# 查看所有 Service
kubectl -n microservice get svc

# 查看日誌
kubectl -n microservice logs -f deployment/provider

# 擴縮容（Provider 擴展為 3 個副本）
kubectl -n microservice scale deployment provider --replicas=3

# 滾動更新
kubectl -n microservice rollout restart deployment provider

# Port Forward（存取未暴露的服務）
kubectl -n microservice port-forward svc/eureka 7001:7001
kubectl -n microservice port-forward svc/rabbitmq 15672:15672

# 刪除所有資源
kubectl delete namespace microservice
```

---


## 🐳 三種部署方式對比

| 項目       | 本機開發           | Docker Compose              | Kubernetes                   |
| ---------- | ------------------ | --------------------------- | ---------------------------- |
| 啟動方式   | 手動逐一啟動       | `docker-compose up -d`      | `kubectl apply -f k8s/`     |
| 擴縮容     | ❌ 不支援          | 手動改 replicas + 重啟       | `kubectl scale` 即時生效     |
| 自癒       | ❌ 掛了就掛了      | ❌ 需額外設定                | ✅ 自動重啟 Pod              |
| 滾動更新   | ❌ 需停機          | ❌ 需停機                    | ✅ 不停機滾動更新            |
| 設定管理   | properties 檔案    | environment 環境變數         | ConfigMap + Secret           |
| 服務發現   | Eureka             | Docker Network + Eureka      | K8s Service DNS + Eureka     |
| 資源限制   | 無                 | 無                           | resources.limits             |
| hosts 設定 | 需要修改           | 不需要                       | 不需要                       |
| 適用場景   | 開發               | 開發 / 測試                  | 正式環境                     |

---

[← 回到 README](../README.md)
