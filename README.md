<div align="center">

# 🌐 microservicecloud（Spring Cloud 微服務實戰）

**從服務註冊、閘道、熔斷到訊息佇列與監控，部署到自建三節點 Kubernetes 叢集的完整微服務專案**

[![Java](https://img.shields.io/badge/Java-21-ED8B00?logo=openjdk&logoColor=white)](https://openjdk.org/)
[![Spring Boot](https://img.shields.io/badge/Spring_Boot-3.4-6DB33F?logo=springboot&logoColor=white)](https://spring.io/projects/spring-boot)
[![Spring Cloud](https://img.shields.io/badge/Spring_Cloud-2024.0-6DB33F?logo=spring&logoColor=white)](https://spring.io/projects/spring-cloud)
[![RabbitMQ](https://img.shields.io/badge/RabbitMQ-FF6600?logo=rabbitmq&logoColor=white)](https://www.rabbitmq.com/)
[![MySQL](https://img.shields.io/badge/MySQL-8.0-4479A1?logo=mysql&logoColor=white)](https://www.mysql.com/)
[![Docker](https://img.shields.io/badge/Docker_Compose-2496ED?logo=docker&logoColor=white)](https://docs.docker.com/compose/)
[![Kubernetes](https://img.shields.io/badge/Kubernetes-v1.26-326CE5?logo=kubernetes&logoColor=white)](https://kubernetes.io/)
[![Prometheus](https://img.shields.io/badge/Prometheus-E6522C?logo=prometheus&logoColor=white)](https://prometheus.io/)
[![Grafana](https://img.shields.io/badge/Grafana-F46800?logo=grafana&logoColor=white)](https://grafana.com/)

[學習路線](#-學習路線) ・
[架構](#️-架構) ・
[實作重點](#-實作重點) ・
[快速開始](#-快速開始) ・
[Port 對照](#-port-對照表) ・
[詳細文件](#-詳細文件)

</div>

---

## 📖 專案簡介

以「會員服務」為情境，一步步把單體應用拆成微服務：**Provider** 負責會員資料，**Consumer** 透過 OpenFeign 呼叫 Provider 並訂閱會員事件，所有外部請求經由 **Gateway** 進入。同一套程式提供三種執行方式：IDE 本機開發、Docker Compose 單機啟動、**VMware 三節點 Kubernetes 叢集**。

## 📌 學習路線

| # | 主題 | 解決的問題 | 狀態 |
|:-:|------|-----------|:----:|
| 1 | **Eureka 叢集** | 服務註冊與發現，兩台互相註冊達成高可用 | ✅ |
| 2 | **OpenFeign** | 以介面宣告取代 RestTemplate 的 HTTP 呼叫 | ✅ |
| 3 | **Spring Cloud Gateway** | 統一入口、路由轉發、負載均衡 | ✅ |
| 4 | **Resilience4j** | 斷路器、逾時與降級，避免雪崩 | ✅ |
| 5 | **Config Server** | 集中管理各服務設定 | ✅ |
| 6 | **Docker / Compose** | 容器化，一鍵啟動所有服務 | ✅ |
| 7 | **Zipkin + Prometheus + Grafana** | 鏈路追蹤與指標監控 | ✅ |
| 8 | **RabbitMQ** | 事件驅動的非同步通訊 | ✅ |
| 9 | **Kubernetes** | 容器編排、自癒、擴縮容、滾動更新 | ✅ |

## 🏗️ 架構

```mermaid
flowchart LR
    U(["外部請求"]) --> GW["Gateway :9527"]
    GW -->|"/api/member/**"| P["Provider :8001"]
    GW -->|"/api/consumer/**"| C["Consumer :9001"]
    C -->|"OpenFeign + 熔斷"| P
    P --> DB[("MySQL")]
    P -->|"MemberCreatedEvent"| MQ[["RabbitMQ"]]
    MQ -->|"非同步消費"| C
```

```mermaid
flowchart LR
    subgraph REG ["註冊與設定"]
        E1["Eureka 7001"] <-->|"peer"| E2["Eureka 7002"]
        CFG["Config Server 8888"]
    end
    subgraph OBS ["可觀測性"]
        Z["Zipkin 9411"]
        PR["Prometheus 9090"] --> GF["Grafana 3000"]
    end
```

## 🧠 實作重點

| 主題 | 做法 |
|------|------|
| **服務註冊** | Eureka 7001 / 7002 以 Profile 啟動兩個實例並互相註冊；各服務同時註冊到兩台 |
| **閘道路由** | `lb://MICROSERVICECLOUD-MEMBER` 透過 LoadBalancer 轉發，`StripPrefix=1` 去掉 `/api` 前綴 |
| **服務呼叫** | `MemberFeignClient` 宣告式呼叫 Provider；`FallbackFactory` 取得失敗原因並回傳降級結果 |
| **斷路器** | Resilience4j：最近 10 次中至少 5 次呼叫、失敗率 ≥ 50% 即斷開，10 秒後半開試探 3 次；逾時 3 秒 |
| **設定中心** | Config Server 以 `native` 模式讀取 `config-repo/*-dev.properties` |
| **事件驅動** | Provider 新增會員後發送 `MemberCreatedEvent` 到 **Topic Exchange**，Consumer 監聽持久化 Queue 處理後續（如歡迎信） |
| **共用模組** | `api` 模組放 `Member` Entity 與事件類別，Provider、Consumer 共同依賴 |
| **鏈路追蹤** | Micrometer Tracing + Zipkin，一個請求跨 Gateway → Consumer → Provider 的完整耗時 |
| **監控** | Actuator 暴露 `/actuator/prometheus`，Prometheus 收集、Grafana 視覺化 |
| **K8s 部署** | Namespace、ConfigMap、Secret、PVC；Shell 腳本自動化節點初始化、建置映像、依序部署 |

## 🚀 快速開始

| | 本機開發 | Docker Compose | Kubernetes |
|---|---|---|---|
| 啟動 | IDE 逐一啟動 | `docker-compose up -d` | `bash k8s/deploy.sh` |
| 擴縮容 | ❌ | 手動 | `kubectl scale` 即時生效 |
| 自癒 / 滾動更新 | ❌ | ❌ | ✅ |
| 設定 | properties | 環境變數 | ConfigMap + Secret |
| 適合 | 開發 | 開發 / 測試 | 接近正式環境 |

### Docker Compose（最快）

```bash
mvn clean package -DskipTests
docker-compose up -d --build
docker-compose ps
```

### 本機開發

啟動順序：`Eureka 7001 / 7002` → `Config Server` → `RabbitMQ` → `Provider` → `Consumer` → `Gateway`

需要在 hosts 加入 `127.0.0.1 eureka7001`、`127.0.0.1 eureka7002`，詳見 [部署方式](docs/deployment.md)。

### Kubernetes（VMware 三節點）

```text
① master：系統準備 → containerd → K8s 套件 → kubeadm init
② node1 / node2：系統準備 → containerd → K8s 套件 → kubeadm join
③ master：確認 Ready → 安裝 Java / Maven → 傳送專案 → bash k8s/build-images.sh
④ master：bash k8s/deploy.sh
```

完整步驟見 [K8s 叢集安裝指南](docs/k8s-cluster.md)。

### API 測試

```bash
curl http://localhost:9527/api/member/list                      # 經 Gateway → Provider
curl http://localhost:9527/api/consumer/member/list             # 經 Gateway → Consumer → Feign → Provider
curl -X POST http://localhost:9527/api/member/add \
     -H "Content-Type: application/json" \
     -d '{"memberName":"Anthony","email":"anthony@example.com"}'      # 新增會員並觸發 RabbitMQ 事件
```

關掉 Provider 再呼叫 Consumer，就能看到熔斷降級的回應。

## 🔗 Port 對照表

| 服務 | 本機 / Compose | K8s NodePort |
|------|:--------------:|:------------:|
| Gateway（API 入口） | 9527 | 30527 |
| Eureka #1 / #2 | 7001 / 7002 | 30701 / 30702 |
| Config Server | 8888 | — |
| Provider | 8001 | — |
| Consumer | 9001 | — |
| MySQL | 3306（Compose：3307） | — |
| RabbitMQ AMQP / UI | 5672 / 15672 | — / 30672 |
| Zipkin | 9411 | 30411 |
| Prometheus | 9090 | 30090 |
| Grafana | 3000 | 30030 |

## 📚 詳細文件

| 文件 | 內容 |
|------|------|
| [🚀 部署方式](docs/deployment.md) | 前置需求、hosts、Spring Profile、本機 / Compose / K8s 啟動與常用指令 |
| [🧩 元件說明與測試](docs/components.md) | Gateway 路由、Resilience4j 狀態與參數、RabbitMQ 流程、監控工具、Eureka 自我保護 |
| [🖥️ K8s 叢集安裝指南](docs/k8s-cluster.md) | 日常開關機、VMware 三節點從零建立叢集、部署與排錯 |
| [❗ 常見問題](docs/troubleshooting.md) | `-parameters` 編譯旗標、No instances available、Entity 掃描、JAR 名稱 |

## 📂 專案結構

```text
microservicecloud/
├── api/              # 共用模組：Member Entity、MemberCreatedEvent
├── eureka/           # 註冊中心（7001 / 7002 兩個 Profile）
├── config/           # Config Server，config-repo/ 放各服務設定
├── provider/         # 會員服務：JPA、REST API、發送 RabbitMQ 事件
├── consumer/         # 消費者：OpenFeign + FallbackFactory、事件監聽
├── gateway/          # API 閘道
├── prometheus/       # Prometheus 抓取設定
├── k8s/              # K8s YAML 與腳本：節點初始化、建置映像、一鍵部署
├── docs/             # 詳細文件
├── docker-compose.yml
└── DB.sql
```

> 專案中的資料庫、RabbitMQ、Grafana 密碼皆為本機練習用的預設值，部署到正式環境前請改用 Secret 管理並更換。
