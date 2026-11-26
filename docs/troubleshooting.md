# ❗ 常見問題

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

---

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

---

### 3. Not a managed type: Entity 掃描不到

**錯誤訊息**：

```
Not a managed type: class com.anthonyfu.entity.Member
```

**原因**：啟動類與 Entity 不在同一個 package 樹下，JPA 掃描不到。

**解法**：將啟動類移到上層 package `com.anthonyfu`，自動掃描所有子 package：

```
com.anthonyfu/
├── ProviderMemberApp.java     ← 啟動類放在這裡
├── provider/                  ← ✅ 被掃描到
│   ├── controller/
│   ├── service/
│   └── repository/
└── entity/                    ← ✅ 也被掃描到
    └── Member.java
```

---

### 4. Gateway 注意事項

- 基於 **WebFlux（響應式）**，**不能加 `spring-boot-starter-web`** 依賴，否則啟動失敗
- 路由中 `lb://` 前綴代表透過 **LoadBalancer** 從 Eureka 取得服務位址

---

### 5. Maven 打包 JAR 名稱錯誤

**現象**：所有子模組產生相同的 jar 名稱

**原因**：母專案 `pom.xml` 中設定了固定的 `<finalName>`

**解法**：刪除 `<finalName>` 或改為：

```xml
<finalName>${project.artifactId}-${project.version}</finalName>
```

---

### 6. `fork` 參數警告

**警告**：`Parameter 'fork' is unknown for plugin 'maven-resources-plugin'`

**原因**：Spring Boot 3.x 已移除 `fork` 參數

**解法**：刪除 `spring-boot-maven-plugin` 中的 `<configuration><fork>true</fork></configuration>`

---

---

[← 回到 README](../README.md)
