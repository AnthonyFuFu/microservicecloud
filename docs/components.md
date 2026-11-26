# 🧩 元件說明與測試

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

| 方法 | URL                                              | 轉發目標          |
| ---- | ------------------------------------------------ | ----------------- |
| GET  | `http://localhost:9527/api/member/list`           | Provider 查詢全部 |
| GET  | `http://localhost:9527/api/member/1`             | Provider 查詢單筆 |
| POST | `http://localhost:9527/api/member/add`           | Provider 新增     |
| GET  | `http://localhost:9527/api/consumer/member/list` | Consumer 查詢全部 |
| GET  | `http://localhost:9527/api/consumer/member/1`   | Consumer 查詢單筆 |

### Gateway 路由轉發邏輯

```
外部請求                         Gateway 處理                      轉發目標

GET  /api/member/list       → StripPrefix=1 去掉 /api →    Provider /member/list
GET  /api/consumer/member/1 → StripPrefix=1 去掉 /api →    Consumer /consumer/member/1
POST /api/member/add        → StripPrefix=1 去掉 /api →    Provider /member/add
```

---

## 🔄 Resilience4j 斷路器

### 三種狀態

```
           成功率正常
      ┌──────────────────┐
      │                  │
      ▼                  │
   CLOSED ──失敗率超標──▶ OPEN ──等待時間到──▶ HALF_OPEN
  (正常放行)           (拒絕請求,走fallback)  (放少量請求測試)
                                                │
                                     ┌──────────┴──────────┐
                                     │                      │
                                 成功 → CLOSED          失敗 → OPEN
```

### 測試步驟

| 步驟 | 操作                  | 預期結果             |
| ---- | --------------------- | -------------------- |
| 1    | 所有服務啟動，發送請求 | 返回正常資料          |
| 2    | 關閉 Provider，發送請求 | 返回 fallback 降級資料 |
| 3    | 重啟 Provider，等 10 秒 | 自動恢復正常          |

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

| 參數                                     | 設定值 | 說明                          |
| ---------------------------------------- | ------ | ----------------------------- |
| `sliding-window-size`                    | 10     | 統計最近 10 次請求            |
| `minimum-number-of-calls`                | 5      | 最少呼叫 5 次才開始判斷       |
| `failure-rate-threshold`                 | 50     | 失敗率達 50% 觸發熔斷         |
| `wait-duration-in-open-state`            | 10s    | OPEN 狀態維持 10 秒           |
| `permitted-number-of-calls-in-half-open` | 3      | HALF_OPEN 時放行 3 個請求測試 |
| `timeout-duration`                       | 3s     | 超過 3 秒視為失敗             |

---

## 📨 RabbitMQ 訊息隊列

### 訊息流程

```
新增會員 API
     │
     ▼
┌──────────┐     寫入 DB      ┌───────┐
│ Provider │ ───────────────▶ │ MySQL │
│   8001   │                  └───────┘
└────┬─────┘
     │ 發送事件
     ▼
┌──────────┐
│ RabbitMQ │  Exchange → Routing Key → Queue
│   5672   │
└────┬─────┘
     │ 消費事件
     ▼
┌──────────┐
│ Consumer │  📧 發送歡迎郵件
│   9001   │  📝 記錄操作日誌
│          │  🔔 推播通知
└──────────┘
```

### 核心概念

```
Producer (Provider)
     │
     │ 發送訊息
     ▼
┌────────────────────────────────────────┐
│          Exchange (Topic)              │
│       member.exchange                  │
│                                        │
│  Routing Key        →     Queue        │
│  member.created     →  member.created.queue │
└───────────────────────────┬────────────┘
                            │
                            ▼
                      Consumer (監聽)
```

| 概念            | 說明                                    |
| --------------- | --------------------------------------- |
| **Producer**    | 訊息發送方（Provider）                   |
| **Exchange**    | 訊息交換器，根據規則分發到 Queue          |
| **Queue**       | 訊息佇列，暫存訊息等待消費               |
| **Consumer**    | 訊息消費方，監聽 Queue 並處理             |
| **Routing Key** | 路由鍵，決定訊息送到哪個 Queue            |
| **Binding**     | Exchange 與 Queue 的綁定關係              |

### 測試驗證

```bash
# 1. 新增一筆會員
POST http://localhost:9527/api/member/add
Content-Type: application/json

{
    "memberName": "Anthony",
    "email": "anthony@example.com",
    "dbSource": "microservice_db"
}

# 2. 檢查 Provider Console
# INFO 📤 發送會員建立事件：MemberCreatedEvent{memberId=1, memberName='Anthony'...}
# INFO ✅ 事件已發送到 RabbitMQ

# 3. 檢查 Consumer Console
# INFO 📩 收到會員建立事件：MemberCreatedEvent{memberId=1, memberName='Anthony'...}
# INFO 📧 發送歡迎郵件給：anthony@example.com
# INFO ✅ 事件處理完成
```

---

## 📊 監控與觀測

### 工具入口總覽

| 工具              | URL                       | 用途                        | 帳密           |
| ----------------- | ------------------------- | --------------------------- | -------------- |
| **Eureka 7001**   | `http://localhost:7001`   | 服務註冊中心 Dashboard       | 無需登入       |
| **Eureka 7002**   | `http://localhost:7002`   | 服務註冊中心 Dashboard       | 無需登入       |
| **Config Server** | `http://localhost:8888`   | 配置中心                    | 無需登入       |
| **RabbitMQ**      | `http://localhost:15672`  | 訊息隊列 Dashboard           | guest / guest  |
| **Zipkin**        | `http://localhost:9411`   | 鏈路追蹤                    | 無需登入       |
| **Prometheus**    | `http://localhost:9090`   | 指標收集                    | 無需登入       |
| **Grafana**       | `http://localhost:3000`   | 視覺化監控看板               | admin / admin  |

### Actuator 端點

| URL                                        | 說明              |
| ------------------------------------------ | ----------------- |
| `http://localhost:8001/actuator/health`     | Provider 健康檢查 |
| `http://localhost:8001/actuator/prometheus` | Provider 指標數據 |
| `http://localhost:9001/actuator/health`     | Consumer 健康檢查 |
| `http://localhost:9527/actuator/health`     | Gateway 健康檢查  |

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

### Grafana 設定步驟

1. 登入 `http://localhost:3000`（admin / admin）
2. 新增資料來源：`Connections → Data Sources → Prometheus`
   - URL：`http://prometheus:9090`
   - 點 **Save & Test**
3. 匯入 Dashboard：`Dashboards → Import → 輸入 ID: 19004 → Load → Import`

### 常用監控指標

| 指標                                | 說明              |
| ----------------------------------- | ----------------- |
| `jvm_memory_used_bytes`             | JVM 記憶體使用量   |
| `http_server_requests_seconds`      | HTTP 請求耗時      |
| `http_server_requests_active`       | 當前活躍請求數     |
| `system_cpu_usage`                  | CPU 使用率         |
| `hikaricp_connections_active`       | 資料庫活躍連線數   |
| `resilience4j_circuitbreaker_state` | 斷路器狀態         |

---

## 📊 Eureka Dashboard

### 自我保護模式（Self-Preservation）

當 Dashboard 出現紅色警告：

> EMERGENCY! EUREKA MAY BE INCORRECTLY CLAIMING INSTANCES ARE UP WHEN THEY'RE NOT.

這是 Eureka 的安全機制，**不是錯誤**。

| 項目     | 說明                                                  |
| -------- | ----------------------------------------------------- |
| 觸發原因 | `Renews (last min)` < `Renews threshold`               |
| 影響     | Eureka 不會移除任何實例，即使服務已下線                  |
| 開發環境 | 可關閉：`eureka.server.enable-self-preservation=false`  |
| 生產環境 | **不要關閉**，防止網路抖動導致服務被誤刪                 |

### DS Replicas 狀態

| 狀態                        | 說明                                       |
| --------------------------- | ------------------------------------------ |
| `available-replicas` 有值   | ✅ 叢集配對成功                              |
| `unavailable-replicas` 有值 | ❌ 叢集配對失敗，檢查 hostname 與 hosts 設定  |
| DS Replicas 空白            | ❌ 未設定 peer，或 defaultZone 指向自己       |

### 預期註冊的服務清單

```
MICROSERVICECLOUD-MEMBER    - UP (1) - provider-member-8001
MICROSERVICECLOUD-CONSUMER  - UP (1) - consumer-9001
MICROSERVICECLOUD-GATEWAY   - UP (1) - gateway-9527
MICROSERVICECLOUD-CONFIG    - UP (1) - config-server-8888
```

---

---

[← 回到 README](../README.md)
