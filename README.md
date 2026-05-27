# Spring Cloud 微服務架構學習筆記

---

## 📌 學習路線圖

```
① Eureka 叢集                ← 理解高可用概念              ✅ 完成
│
▼
② OpenFeign                   ← 取代 RestTemplate，必學     ✅ 完成
│
▼
③ Spring Cloud Gateway        ← 統一入口，必學              ✅ 完成
│
▼
④ Resilience4j                ← 服務容錯，生產環境必備      ✅ 完成
│
▼
⑤ Config Server               ← 統一配置管理               ✅ 完成
│
▼
⑥ Docker / Docker Compose     ← 容器化部署                 ✅ 完成
│
▼
⑦ 鏈路追蹤 + 監控              ← 可觀測性                  ✅ 完成
│
▼
⑧ 訊息隊列（Kafka / RabbitMQ） ← 非同步通訊                🔲 待進行
│
▼
⑨ Kubernetes                  ← 容器編排，進階             🔲 待進行
```

---

## 🏗️ 架構總覽

```
                              ┌──────────────────┐
               外部請求 ─────▶│  Gateway  9527   │
                              └────────┬─────────┘
                                       │ 路由分發
                         ┌─────────────┼─────────────┐
                         ▼                             ▼
                  Consumer 9001                 Provider 8001
                 /api/consumer/**              /api/member/**
                         │                             │
                         │        OpenFeign            │
                         └────────────────────────────▶│
                                                       │
                                                       ▼
                                                    MySQL 3306

        ┌─── Eureka 7001 ───┐         ┌──────────────────┐
        │                    │         │  Config Server    │
        │   互相註冊（peer）  │         │     8888          │
        │                    │         │  (集中設定管理)    │
        └─── Eureka 7002 ───┘         └──────────────────┘

        ┌─────────┐     ┌────────────┐     ┌─────────┐
        │ Zipkin   │     │ Prometheus │     │ Grafana │
        │  9411    │     │   9090     │     │  3000   │
        │(鏈路追蹤)│     │ (指標收集)  │     │(視覺化) │
        └─────────┘     └────────────┘     └─────────┘
```

---

## 🔧 技術棧

| 類別       | 技術                         | 說明                     |
| ---------- | ---------------------------- | ------------------------ |
| 服務註冊   | Eureka                       | 服務註冊與發現（叢集）    |
| 服務呼叫   | OpenFeign                    | 聲明式 HTTP 客戶端        |
| 負載均衡   | Spring Cloud LoadBalancer     | 客戶端負載均衡            |
| API 閘道   | Spring Cloud Gateway          | 路由轉發、統一入口        |
| 服務容錯   | Resilience4j                  | 斷路器、降級、限流        |
| 配置中心   | Spring Cloud Config            | 集中配置管理              |
| 鏈路追蹤   | Micrometer Tracing + Zipkin    | 分散式請求追蹤            |
| 監控       | Prometheus + Grafana           | 指標收集 + 視覺化看板     |
| 容器化     | Docker + Docker Compose        | 一鍵部署所有服務          |
| 資料庫     | MySQL 8.0                      | 資料持久化               |
| 熱部署     | Spring Boot DevTools           | 開發環境自動重啟          |

---

## ⚙️ 環境部署

### 前置需求

- Java 21
- Maven
- MySQL 8.0
- Docker Desktop（容器化部署時需要）

### hosts 設定

Eureka 叢集在本機執行時，需修改 hosts 檔案以解析自訂 hostname：

- **Windows**：`C:\Windows\System32\drivers\etc\hosts`（以系統管理員開啟）
- **Mac / Linux**：`/etc/hosts`

在檔案最後加入：

```
127.0.0.1  eureka7001
127.0.0.1  eureka7002
```

> ⚠️ **為什麼不能用 localhost？**
> Eureka 用 `eureka.instance.hostname` 判斷對方是否為自己。
> 若兩台 hostname 都是 `localhost`，Eureka 會認為 peer 就是自己，跳過同步複製。
> Docker 環境中不需要改 hosts，Docker Network 會自動解析容器名稱。

### Eclipse 啟動設定（Spring Profile）

```
右鍵啟動類 → Run As → Run Configurations → Arguments Tab → Program arguments
```

| 實例        | Program arguments                     |
| ----------- | ------------------------------------- |
| Eureka 7001 | `--spring.profiles.active=eureka7001` |
| Eureka 7002 | `--spring.profiles.active=eureka7002` |

驗證 Profile 生效：Console 開頭應出現：

```
The following 1 profile is active: "eureka7001"
Tomcat started on port 7001
```

---

## 🚀 啟動方式

### 方式一：本機開發（手動啟動）

#### 啟動順序

```
① Eureka 7001   （port 7001）  ← 註冊中心
② Eureka 7002   （port 7002）  ← 註冊中心
③ Config Server  （port 8888）  ← 配置中心（業務服務之前啟動）
④ Provider       （port 8001）  ← 服務提供者
⑤ Consumer       （port 9001）  ← 服務消費者
⑥ Gateway        （port 9527）  ← API 閘道
```

> 💡 啟動 7001 時會報連不到 7002 的錯誤，這是正常的，等 7002 啟動後會自動連上。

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

# 6. 停止並清除資料（包含 MySQL、Prometheus、Grafana 資料）
docker-compose down -v
```

#### Docker 啟動順序（自動管理）

```
mysql             → 最先啟動
eureka7001/7002   → 等 mysql 之後
config-server     → 等 eureka 就緒
zipkin            → 獨立啟動
provider          → 等 config-server + mysql + zipkin 就緒
consumer          → 等 config-server + zipkin 就緒
gateway           → 等 config-server + zipkin 就緒
prometheus        → 等 provider / consumer / gateway 啟動
grafana           → 等 prometheus 啟動
```

---

## 🔌 API 測試

### 直接呼叫 Provider（port 8001）

| 方法 | URL                                | 說明     |
| ---- | ---------------------------------- | -------- |
| GET  | `http://localhost:8001/member/list` | 查詢全部 |
| GET  | `http://localhost:8001/member/1`   | 查詢單筆 |
| POST | `http://localhost:8001/member/add` | 新增     |

### 透過 Consumer（port 9001）

| 方法 | URL                                          | 說明     |
| ---- | -------------------------------------------- | -------- |
| GET  | `http://localhost:9001/consumer/member/list`  | 查詢全部 |
| GET  | `http://localhost:9001/consumer/member/1`    | 查詢單筆 |
| POST | `http://localhost:9001/consumer/member/add`  | 新增     |

### 透過 Gateway（port 9527）

| 方法 | URL                                                | 轉發目標          |
| ---- | -------------------------------------------------- | ----------------- |
| GET  | `http://localhost:9527/api/member/list`             | Provider 查詢全部 |
| GET  | `http://localhost:9527/api/member/1`               | Provider 查詢單筆 |
| POST | `http://localhost:9527/api/member/add`             | Provider 新增     |
| GET  | `http://localhost:9527/api/consumer/member/list`   | Consumer 查詢全部 |
| GET  | `http://localhost:9527/api/consumer/member/1`      | Consumer 查詢單筆 |

#### Gateway 路由轉發邏輯

```
外部請求                          Gateway 處理                     轉發目標

GET  /api/member/list        → StripPrefix=1 去掉 /api →    Provider 8001 /member/list
GET  /api/consumer/member/1  → StripPrefix=1 去掉 /api →    Consumer 9001 /consumer/member/1
POST /api/member/add         → StripPrefix=1 去掉 /api →    Provider 8001 /member/add
```

---

## 🔄 Resilience4j 斷路器

### 斷路器三種狀態

```
           成功率正常
      ┌──────────────────┐
      │                  │
      ▼                  │
   CLOSED ──失敗率超標──▶ OPEN ──等待時間到──▶ HALF_OPEN
   (正常放行)           (全部拒絕,走fallback)  (放少量請求測試)
                                                 │
                                      ┌──────────┴──────────┐
                                      │                      │
                                  成功 → CLOSED          失敗 → OPEN
```

### 測試斷路器

1. **正常情況**：所有服務啟動 → `GET /consumer/member/list` → 返回正常資料
2. **Provider 掛掉**：關閉 Provider → 同一請求 → 返回 fallback 降級資料
3. **Provider 恢復**：重啟 Provider → 等待約 10 秒 → 自動恢復正常

### 降級回應範例

```json
[
    {
        "memberId": 0,
        "memberName": "服務暫時不可用（fallback）",
        "email": "N/A",
        "dbSource": "N/A"
    }
]
```

### 參數設定

| 參數                                      | 設定值     | 說明                          |
| ----------------------------------------- | ---------- | ----------------------------- |
| `sliding-window-size`                     | 10         | 統計最近 10 次請求            |
| `minimum-number-of-calls`                 | 5          | 最少呼叫 5 次才開始判斷       |
| `failure-rate-threshold`                  | 50         | 失敗率達 50% 觸發熔斷         |
| `wait-duration-in-open-state`             | 10s        | OPEN 狀態維持 10 秒           |
| `permitted-number-of-calls-in-half-open`  | 3          | HALF_OPEN 時放行 3 個請求測試 |
| `timeout-duration`                        | 3s         | 超過 3 秒視為失敗             |

---

## 📊 監控與觀測

### 工具入口

| 工具           | URL                          | 用途                         | 帳密          |
| -------------- | ---------------------------- | ---------------------------- | ------------- |
| **Eureka 7001** | `http://localhost:7001`     | 服務註冊中心 Dashboard        | 無需登入      |
| **Eureka 7002** | `http://localhost:7002`     | 服務註冊中心 Dashboard        | 無需登入      |
| **Config Server** | `http://localhost:8888`   | 配置中心                     | 無需登入      |
| **Zipkin**      | `http://localhost:9411`     | 鏈路追蹤，查看請求路徑與耗時  | 無需登入      |
| **Prometheus**  | `http://localhost:9090`     | 指標收集，查看原始數據        | 無需登入      |
| **Grafana**     | `http://localhost:3000`     | 視覺化監控看板               | admin / admin |

### Actuator 端點

| URL                                          | 說明             |
| -------------------------------------------- | ---------------- |
| `http://localhost:8001/actuator/health`       | Provider 健康檢查 |
| `http://localhost:8001/actuator/prometheus`   | Provider 指標數據 |
| `http://localhost:9001/actuator/health`       | Consumer 健康檢查 |
| `http://localhost:9527/actuator/health`       | Gateway 健康檢查  |

### Config Server 驗證

瀏覽器直接訪問，應返回對應的設定 JSON：

```
http://localhost:8888/provider/dev
http://localhost:8888/consumer/dev
http://localhost:8888/gateway/dev
```

### Zipkin 使用方式

1. 先發送幾個 API 請求
2. 打開 `http://localhost:9411`
3. 點選 **Run Query** → 出現追蹤記錄列表
4. 點進某一條記錄，可看到完整鏈路與每段耗時

```
Gateway (5ms)
  └── Consumer (3ms)
        └── Provider (15ms)
              └── DB Query (8ms)
```

### Grafana 設定

1. 登入 `http://localhost:3000`（admin / admin）
2. 新增資料來源：`Connections → Data Sources → Prometheus → URL: http://prometheus:9090 → Save & Test`
3. 匯入 Dashboard：`Dashboards → Import → 輸入 ID: 19004 → Load → Import`

### 常用監控指標

| 指標                                  | 說明                |
| ------------------------------------- | ------------------- |
| `jvm_memory_used_bytes`               | JVM 記憶體使用量     |
| `http_server_requests_seconds`        | HTTP 請求耗時        |
| `http_server_requests_active`         | 當前活躍請求數       |
| `system_cpu_usage`                    | CPU 使用率           |
| `hikaricp_connections_active`         | 資料庫活躍連線數     |
| `resilience4j_circuitbreaker_state`   | 斷路器狀態           |

---

## 📊 Eureka Dashboard

### 自我保護模式（Self-Preservation）

當 Dashboard 出現紅色警告：

> EMERGENCY! EUREKA MAY BE INCORRECTLY CLAIMING INSTANCES ARE UP WHEN THEY'RE NOT.

這是 Eureka 的安全機制，**不是錯誤**。

| 項目     | 說明                                                 |
| -------- | ---------------------------------------------------- |
| 觸發原因 | `Renews (last min)` < `Renews threshold`              |
| 影響     | Eureka 不會移除任何實例，即使服務已下線                |
| 開發環境 | 可關閉：`eureka.server.enable-self-preservation=false` |
| 生產環境 | **不要關閉**，防止網路抖動導致服務被誤刪               |

### DS Replicas 狀態

| 狀態                        | 說明                                      |
| --------------------------- | ----------------------------------------- |
| `available-replicas` 有值   | ✅ 叢集配對成功                            |
| `unavailable-replicas` 有值 | ❌ 叢集配對失敗，檢查 hostname 與 hosts 設定 |
| DS Replicas 空白            | ❌ 未設定 peer，或 defaultZone 指向自己      |

### 預期註冊的服務清單

```
MICROSERVICECLOUD-MEMBER    - UP (1) - provider-member-8001
MICROSERVICECLOUD-CONSUMER  - UP (1) - consumer-9001
MICROSERVICECLOUD-GATEWAY   - UP (1) - gateway-9527
MICROSERVICECLOUD-CONFIG    - UP (1) - config-server-8888
```

---

## ❗ 常見問題

### 1. `-parameters` 編譯旗標

**錯誤訊息**：

```
java.lang.IllegalArgumentException:
Name for argument of type [java.lang.Long] not specified,
and parameter name information not available via reflection.
Ensure that the compiler uses the '-parameters' flag.
```

**原因**：Spring 6.x 不再自動從 bytecode 推斷參數名。

**解法一**（推薦）：在註解中明確指定名稱

```java
@GetMapping("/member/{id}")
public Member getMember(@PathVariable("id") Long id) { ... }
```

**解法二**：Maven 加編譯參數

```xml
<plugin>
    <groupId>org.apache.maven.plugins</groupId>
    <artifactId>maven-compiler-plugin</artifactId>
    <configuration>
        <parameters>true</parameters>
    </configuration>
</plugin>
```

### 2. No instances available

**錯誤訊息**：

```
java.lang.IllegalStateException:
No instances available for MICROSERVICECLOUD-MEMBER
```

**排查清單**：

| 檢查項目                               | 確認方式                                     |
| -------------------------------------- | -------------------------------------------- |
| Eureka Server 是否啟動                  | 瀏覽 `http://localhost:7001`                 |
| Provider 是否出現在 Eureka Dashboard    | 看 Instances 列表                            |
| Consumer 的 `fetch-registry` 是否 true  | 檢查 `application.properties`                |
| `defaultZone` 是否指向同一個 Eureka     | 比對 Provider 和 Consumer 的設定             |
| `spring.application.name` 是否一致      | 比對大小寫                                   |
| `RestTemplate` 是否加了 `@LoadBalanced` | 檢查 Config 類（使用 Feign 則不需要）         |
| 啟動順序是否正確                        | Eureka → Provider → Consumer                |

### 3. Not a managed type: Entity 掃描不到

**錯誤訊息**：

```
Not a managed type: class com.anthonyfu.entity.Member
```

**原因**：啟動類與 Entity 不在同一個 package 樹下，JPA 掃描不到。

**解法**：將啟動類移到上層 package `com.anthonyfu`，使其能掃描到所有子 package。

```
com.anthonyfu/
├── ProviderMemberApp.java    ← 啟動類放在這裡
├── provider/                 ← ✅ 被掃描到
│   ├── controller/
│   ├── service/
│   └── repository/
└── entity/                   ← ✅ 也被掃描到
    └── Member.java
```

### 4. Gateway 注意事項

- Gateway 基於 **WebFlux（響應式）**，**不能加 `spring-boot-starter-web`** 依賴，否則啟動失敗
- 路由中 `lb://` 前綴代表透過 **LoadBalancer** 從 Eureka 取得服務位址

### 5. Maven 打包 JAR 名稱錯誤

**現象**：所有子模組產生相同的 jar 名稱（如 `microservicecloud.jar`）

**原因**：母專案 `pom.xml` 中設定了 `<finalName>microservicecloud</finalName>`

**解法**：刪除 `<finalName>` 或改為：

```xml
<finalName>${project.artifactId}-${project.version}</finalName>
```

### 6. `fork` 參數警告

**警告訊息**：

```
WARNING: Parameter 'fork' is unknown for plugin 'maven-resources-plugin:3.3.1'
```

**原因**：Spring Boot 3.x 已移除 `fork` 參數（預設就是 fork 模式）

**解法**：刪除 `spring-boot-maven-plugin` 中的 `<configuration><fork>true</fork></configuration>`

---

## 📁 專案結構

```
microservicecloud/                              （母專案）
│
├── docker-compose.yml                          （Docker Compose 編排）
├── .dockerignore
│
├── prometheus/
│   └── prometheus.yml                          （Prometheus 設定）
│
├── microservicecloud-api/                      （共用 Entity / DTO）
│   └── src/main/java/com/anthonyfu/
│       └── entity/
│           └── Member.java
│
├── microservicecloud-eureka/                   （Eureka 註冊中心 - 7001/7002）
│   ├── Dockerfile
│   └── src/main/
│       ├── java/com/anthonyfu/
│       │   └── eureka/
│       │       └── EurekaServerApp.java
│       └── resources/
│           ├── application.properties
│           ├── application-eureka7001.properties
│           └── application-eureka7002.properties
│
├── microservicecloud-config/                   （Config Server - 8888）
│   ├── Dockerfile
│   └── src/main/
│       ├── java/com/anthonyfu/
│       │   └── config/
│       │       └── ConfigServerApplication.java
│       └── resources/
│           ├── application.properties
│           └── config-repo/                    （集中設定檔）
│               ├── provider-dev.properties
│               ├── consumer-dev.properties
│               └── gateway-dev.properties
│
├── microservicecloud-provider/                 （服務提供者 - 8001）
│   ├── Dockerfile
│   └── src/main/
│       ├── java/com/anthonyfu/
│       │   ├── ProviderMemberApp.java
│       │   └── provider/
│       │       ├── controller/MemberController.java
│       │       ├── service/MemberService.java
│       │       └── repository/MemberRepository.java
│       └── resources/
│           └── application.properties
│
├── microservicecloud-consumer/                 （服務消費者 - 9001）
│   ├── Dockerfile
│   └── src/main/
│       ├── java/com/anthonyfu/
│       │   ├── ConsumerApplication.java
│       │   └── consumer/
│       │       ├── controller/MemberConsumerController.java
│       │       └── feign/
│       │           ├── MemberFeignClient.java
│       │           ├── MemberFeignClientFallback.java
│       │           └── MemberFeignClientFallbackFactory.java
│       └── resources/
│           └── application.properties
│
└── microservicecloud-gateway/                  （API 閘道 - 9527）
    ├── Dockerfile
    └── src/main/
        ├── java/com/anthonyfu/
        │   └── gateway/
        │       └── GatewayApplication.java
        └── resources/
            └── application.properties
```

---

## 🔗 Port 對照表

| 服務              | Port | 說明             |
| ----------------- | ---- | ---------------- |
| Eureka 7001       | 7001 | 註冊中心 #1       |
| Eureka 7002       | 7002 | 註冊中心 #2       |
| Config Server     | 8888 | 配置中心          |
| Provider          | 8001 | 服務提供者        |
| Consumer          | 9001 | 服務消費者        |
| Gateway           | 9527 | API 閘道          |
| MySQL             | 3306 | 資料庫（Docker: 3307） |
| Zipkin            | 9411 | 鏈路追蹤 UI       |
| Prometheus        | 9090 | 指標收集          |
| Grafana           | 3000 | 視覺化監控看板     |

---

## 🐳 Docker 環境 vs 本機開發

| 項目              | 本機開發                     | Docker                          |
| ----------------- | --------------------------- | ------------------------------- |
| MySQL 位址        | `localhost:3306`            | `mysql:3306`（容器名）           |
| Eureka 位址       | `localhost:7001`            | `eureka7001:7001`（容器名）      |
| Config Server     | `localhost:8888`            | `config-server:8888`（容器名）   |
| Zipkin            | `localhost:9411`            | `zipkin:9411`（容器名）          |
| 啟動方式          | 手動逐一啟動                 | `docker-compose up -d` 一鍵啟動 |
| hosts 設定        | 需要修改                     | 不需要（Docker Network 自動解析）|
| DS Replicas       | 需改 hosts 才能 available    | 自動正常配對                     |
