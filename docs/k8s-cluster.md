# 🖥️ Kubernetes 叢集（VMware 三節點）

> 把 `<MASTER_IP>`、`<NODE1_IP>`、`<NODE2_IP>` 換成自己 VM 的 IP。

## 🖥️ 日常使用（K8s 叢集已建好）

> VM IP：**master** `<MASTER_IP>`、**node1** `<NODE1_IP>`、**node2** `<NODE2_IP>`

### 啟動步驟

```
① 打開 VMware，依序開機：master → node1 → node2
② 等待約 3 分鐘讓 K8s 叢集穩定
③ SSH 進入 master：
```

```bash
ssh master@<MASTER_IP>
```

```bash
# 確認所有服務都是 1/1 Running（可能需要再等 2-3 分鐘）
kubectl -n microservice get pods
```

```bash
# 若 gateway 路由失效（冷開機後偶發），重啟它即可
kubectl -n microservice rollout restart deployment/gateway
```

### 關閉步驟

```bash
# 方式一（推薦）：直接在 VMware 點「Suspend」暫停所有 VM
# 下次啟動最快，K8s 狀態完整保留

# 方式二：優雅關機（在 master 執行後，再去 VMware 關機）
sudo shutdown -h now    # master
# 同樣操作 node1、node2
```

### 服務連結（開機後直接使用）

| 服務 | URL | 帳密 |
|------|-----|------|
| **Gateway API 入口** | http://<MASTER_IP>:30527 | — |
| **Eureka 7001** | http://<MASTER_IP>:30701 | — |
| **Eureka 7002** | http://<MASTER_IP>:30702 | — |
| **Zipkin 鏈路追蹤** | http://<MASTER_IP>:30411 | — |
| **RabbitMQ Dashboard** | http://<MASTER_IP>:30672 | guest / guest |
| **Prometheus** | http://<MASTER_IP>:30090 | — |
| **Grafana 監控** | http://<MASTER_IP>:30030 | admin / admin |

### API 快速測試

```bash
# 查詢所有會員
curl http://<MASTER_IP>:30527/api/member/list

# 新增會員
curl -X POST http://<MASTER_IP>:30527/api/member/add \
  -H "Content-Type: application/json" \
  -d '{"memberName":"Anthony","email":"anthony@example.com"}'

# 透過 Consumer 查詢（含 Feign 熔斷保護）
curl http://<MASTER_IP>:30527/api/consumer/member/list
```

### Grafana 首次設定（只需做一次）

```
1. 登入 http://<MASTER_IP>:30030（admin / admin）
2. Connections → Data Sources → Prometheus
   URL：http://prometheus:9090 → Save & Test
3. Dashboards → Import → ID: 4701（JVM）或 19004（Spring Boot）→ Import
```

---


## 🖥️ K8s 叢集完整安裝指南（VMware）

> 適用於全新的 CentOS Stream 10 VM，已在以下環境實際驗證：
> - VMware Workstation Pro + NAT 網路
> - CentOS Stream 10（kernel 6.12）
> - K8s v1.26.0 + containerd v2.x

### 硬體需求

| 角色 | vCPU | RAM | 說明 |
|------|------|-----|------|
| master | 2+ | 4 GB+ | 控制平面（API Server、etcd、Scheduler） |
| node1 | 2+ | 4 GB+ | 工作節點 |
| node2 | 2+ | 4 GB+ | 工作節點 |

---

### 第一步：Master 節點初始化

在 **master** 執行以下所有指令：

```bash
# ── 1. 系統準備：停用 swap、SELinux、firewall ──────────────────
sudo swapoff -a && sudo sed -i '/swap/d' /etc/fstab
sudo setenforce 0 2>/dev/null
sudo sed -i 's/^SELINUX=enforcing/SELINUX=permissive/' /etc/selinux/config
sudo systemctl stop firewalld 2>/dev/null; sudo systemctl disable firewalld 2>/dev/null

# ── 2. 載入必要核心模組 ────────────────────────────────────────
sudo modprobe overlay && sudo modprobe br_netfilter
sudo tee /etc/modules-load.d/k8s.conf <<'EOF'
overlay
br_netfilter
EOF
sudo tee /etc/sysctl.d/k8s.conf <<'EOF'
net.bridge.bridge-nf-call-iptables  = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward                 = 1
EOF
sudo sysctl --system
```

```bash
# ── 3. 設定 containerd（SystemdCgroup 必須為 true）──────────────
sudo containerd config default | sudo tee /etc/containerd/config.toml > /dev/null
sudo sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
sudo systemctl restart containerd
```

```bash
# ── 4. 安裝 K8s 套件（修正損壞的舊 repo）──────────────────────
sudo rm -f /etc/yum.repos.d/kubernetes.repo
sudo tee /etc/yum.repos.d/kubernetes.repo <<'EOF'
[kubernetes]
name=Kubernetes
baseurl=https://pkgs.k8s.io/core:/stable:/v1.26/rpm/
enabled=1
gpgcheck=1
gpgkey=https://pkgs.k8s.io/core:/stable:/v1.26/rpm/repodata/repomd.xml.key
EOF

sudo dnf install -y kubelet-1.26.0 cri-tools conntrack-tools socat kubernetes-cni \
  --disableexcludes=kubernetes
sudo systemctl enable kubelet
```

```bash
# ── 5. 關鍵步驟：建立 kubelet drop-in ─────────────────────────
# pkgs.k8s.io 的 kubelet.service 是最簡版，不會自動讀取 kubeadm 產生的 flags
# 必須手動建立此 drop-in，否則 kubelet 啟動後立即崩潰
sudo mkdir -p /etc/systemd/system/kubelet.service.d
sudo tee /etc/systemd/system/kubelet.service.d/10-kubeadm.conf <<'EOF'
[Service]
Environment="KUBELET_KUBECONFIG_ARGS=--bootstrap-kubeconfig=/etc/kubernetes/bootstrap-kubelet.conf --kubeconfig=/etc/kubernetes/kubelet.conf"
Environment="KUBELET_CONFIG_ARGS=--config=/var/lib/kubelet/config.yaml"
EnvironmentFile=-/var/lib/kubelet/kubeadm-flags.env
EnvironmentFile=-/etc/sysconfig/kubelet
ExecStart=
ExecStart=/usr/bin/kubelet $KUBELET_KUBECONFIG_ARGS $KUBELET_CONFIG_ARGS $KUBELET_KUBEADM_ARGS $KUBELET_EXTRA_ARGS
EOF

sudo systemctl daemon-reload

# 指定 containerd socket 路徑
sudo mkdir -p /etc/sysconfig
echo 'KUBELET_EXTRA_ARGS=--container-runtime-endpoint=unix:///var/run/containerd/containerd.sock' \
  | sudo tee /etc/sysconfig/kubelet
```

```bash
# ── 6. 初始化叢集 ──────────────────────────────────────────────
# 將 <MASTER_IP> 換成你的 master 實際 IP
sudo kubeadm init \
  --pod-network-cidr=10.244.0.0/16 \
  --kubernetes-version=v1.26.0 \
  --apiserver-advertise-address=<MASTER_IP> \
  --cri-socket=unix:///var/run/containerd/containerd.sock \
  2>&1 | tee /tmp/kubeadm-init.log

# ⚠️ 複製螢幕最後印出的 kubeadm join ... 指令，node1/node2 會用到
```

```bash
# ── 7. 設定 kubectl ────────────────────────────────────────────
mkdir -p $HOME/.kube
sudo cp -i /etc/kubernetes/admin.conf $HOME/.kube/config
sudo chown $(id -u):$(id -g) $HOME/.kube/config
```

```bash
# ── 8. 安裝網路插件（Flannel）與 PVC 動態配置 ─────────────────
kubectl apply -f https://github.com/flannel-io/flannel/releases/latest/download/kube-flannel.yml

kubectl apply -f https://raw.githubusercontent.com/rancher/local-path-provisioner/master/deploy/local-path-storage.yaml
kubectl patch storageclass local-path \
  -p '{"metadata":{"annotations":{"storageclass.kubernetes.io/is-default-class":"true"}}}'
```

```bash
# ── 9. 安裝 Java 21 + Maven（建置 Image 用）──────────────────
sudo dnf install -y java-21-openjdk-devel

curl -fsSL https://downloads.apache.org/maven/maven-3/3.9.9/binaries/apache-maven-3.9.9-bin.tar.gz \
  | sudo tar -xz -C /opt
sudo ln -sf /opt/apache-maven-3.9.9/bin/mvn /usr/local/bin/mvn

# 確認
java -version && mvn -v
```

---

### 第二步：Worker 節點初始化（node1 / node2 各自執行）

```bash
# ── 1. 系統準備 ────────────────────────────────────────────────
sudo swapoff -a && sudo sed -i '/swap/d' /etc/fstab
sudo setenforce 0 2>/dev/null
sudo sed -i 's/^SELINUX=enforcing/SELINUX=permissive/' /etc/selinux/config
sudo systemctl stop firewalld 2>/dev/null; sudo systemctl disable firewalld 2>/dev/null

sudo modprobe overlay && sudo modprobe br_netfilter
sudo tee /etc/modules-load.d/k8s.conf <<'EOF'
overlay
br_netfilter
EOF
sudo tee /etc/sysctl.d/k8s.conf <<'EOF'
net.bridge.bridge-nf-call-iptables  = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward                 = 1
EOF
sudo sysctl --system
```

```bash
# ── 2. 安裝 containerd（從 Docker 官方 repo）─────────────────
sudo dnf config-manager --add-repo https://download.docker.com/linux/centos/docker-ce.repo
sudo dnf install -y containerd.io

sudo containerd config default | sudo tee /etc/containerd/config.toml > /dev/null
sudo sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
sudo systemctl enable --now containerd
```

```bash
# ── 3. 安裝 K8s 套件 ───────────────────────────────────────────
sudo tee /etc/yum.repos.d/kubernetes.repo <<'EOF'
[kubernetes]
name=Kubernetes
baseurl=https://pkgs.k8s.io/core:/stable:/v1.26/rpm/
enabled=1
gpgcheck=1
gpgkey=https://pkgs.k8s.io/core:/stable:/v1.26/rpm/repodata/repomd.xml.key
EOF

sudo dnf install -y kubeadm-1.26.0 kubelet-1.26.0 kubectl-1.26.0 \
  --disableexcludes=kubernetes
sudo systemctl enable kubelet
```

```bash
# ── 4. 關鍵步驟：建立 kubelet drop-in（與 master 相同原因）──
sudo mkdir -p /etc/systemd/system/kubelet.service.d
sudo tee /etc/systemd/system/kubelet.service.d/10-kubeadm.conf <<'EOF'
[Service]
Environment="KUBELET_KUBECONFIG_ARGS=--bootstrap-kubeconfig=/etc/kubernetes/bootstrap-kubelet.conf --kubeconfig=/etc/kubernetes/kubelet.conf"
Environment="KUBELET_CONFIG_ARGS=--config=/var/lib/kubelet/config.yaml"
EnvironmentFile=-/var/lib/kubelet/kubeadm-flags.env
EnvironmentFile=-/etc/sysconfig/kubelet
ExecStart=
ExecStart=/usr/bin/kubelet $KUBELET_KUBECONFIG_ARGS $KUBELET_CONFIG_ARGS $KUBELET_KUBEADM_ARGS $KUBELET_EXTRA_ARGS
EOF

sudo systemctl daemon-reload

sudo mkdir -p /etc/sysconfig
echo 'KUBELET_EXTRA_ARGS=--container-runtime-endpoint=unix:///var/run/containerd/containerd.sock' \
  | sudo tee /etc/sysconfig/kubelet
```

```bash
# ── 5. 加入叢集（貼上 master 印出的 kubeadm join 指令）────────
sudo kubeadm join <MASTER_IP>:6443 --token <TOKEN> \
    --discovery-token-ca-cert-hash sha256:<HASH> \
    --cri-socket=unix:///var/run/containerd/containerd.sock
```

---

### 第三步：確認叢集狀態（在 master 執行）

```bash
kubectl get nodes
# 預期輸出：
# NAME     STATUS   ROLES           AGE   VERSION
# master   Ready    control-plane   ...   v1.26.0
# node1    Ready    <none>          ...   v1.26.0
# node2    Ready    <none>          ...   v1.26.0

kubectl get pods -n kube-flannel
# 三個 flannel Pod 都應為 Running
```

---

### 第四步：傳送專案 + 建置 Image

```bash
# 在 Windows PowerShell 執行（將專案傳到 master）
scp -r "C:\path\to\microservicecloud" master@<MASTER_IP>:/opt/microservicecloud
```

```bash
# 在 master 執行（build-images.sh 已預設填入 node1/node2 IP）
cd /opt/microservicecloud
bash k8s/build-images.sh
```

---

### 第五步：部署所有微服務

```bash
# 在 master 執行
cd /opt/microservicecloud
bash k8s/deploy.sh

# 確認部署狀態
kubectl -n microservice get pods
```

---

### 常見問題排除

| 症狀 | 原因 | 解法 |
|------|------|------|
| `kubelet` 反覆崩潰：`container runtime endpoint not specified` | 缺少 kubelet drop-in 設定檔 | 建立 `/etc/systemd/system/kubelet.service.d/10-kubeadm.conf`（見上方第 5 步） |
| `kubeadm init` 找不到 `crictl` / `conntrack` | 手動安裝的 kubeadm 缺少依賴 | `dnf install cri-tools conntrack-tools socat kubernetes-cni` |
| K8s repo 404 錯誤 | 舊 `packages.cloud.google.com` repo 已停用 | 改用 `pkgs.k8s.io`（見上方第 4 步） |
| `PersistentVolumeClaim` 卡在 Pending | 沒有 StorageClass | 安裝 `local-path-provisioner` 並設為 default |
| `kubeadm join` 後節點卡在 NotReady | Flannel 尚未就緒 | 等待 `kubectl get pods -n kube-flannel` 全部 Running |

---

---

[← 回到 README](../README.md)
