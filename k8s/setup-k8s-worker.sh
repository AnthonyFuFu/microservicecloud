#!/bin/bash
# ============================================================
# K8s Worker 節點完整初始化腳本
# 適用：CentOS Stream 10，K8s v1.26.0
#
# 執行前：先在 master 跑完 setup-k8s-master.sh，
#         把 kubeadm join 輸出的 TOKEN 和 HASH 填到下方。
#
# 執行方式：
#   sudo bash setup-k8s-worker.sh
# ============================================================

# ============================================================
# ★ 請填入以下三個值（從 master 的 kubeadm init 輸出取得）
# ============================================================
MASTER_IP="192.168.126.128"
JOIN_TOKEN=""       # 例如：1i1xvw.4lafha9l9x7t4gip
JOIN_HASH=""        # 例如：867dfc5662acb1c74b444b5d72bb767c280d1a6ddbaea7da79ed0008ef11b23f
# ============================================================

set -e

# ── 檢查是否以 root / sudo 執行 ─────────────────────────────
if [[ $EUID -ne 0 ]]; then
  echo "請用 sudo 執行此腳本：sudo bash $0"
  exit 1
fi

# ── 檢查必填變數 ─────────────────────────────────────────────
if [[ -z "$JOIN_TOKEN" || -z "$JOIN_HASH" ]]; then
  echo "錯誤：請先填入 JOIN_TOKEN 和 JOIN_HASH（從 master 的 kubeadm init 輸出取得）"
  exit 1
fi

echo ""
echo "══════════════════════════════════════════════════════════"
echo " K8s Worker 節點初始化開始"
echo " Master IP : $MASTER_IP"
echo "══════════════════════════════════════════════════════════"

# ─────────────────────────────────────────────────────────────
echo ""
echo "── [1/6] 停用 Swap ─────────────────────────────────────"
# K8s 要求關閉 swap，否則 kubelet 無法啟動
swapoff -a
sed -i '/swap/d' /etc/fstab
echo "  swap 已停用"

# ─────────────────────────────────────────────────────────────
echo ""
echo "── [2/6] 關閉 SELinux 與 Firewall ──────────────────────"
setenforce 0 2>/dev/null || true
sed -i 's/^SELINUX=enforcing/SELINUX=permissive/' /etc/selinux/config
systemctl stop firewalld  2>/dev/null || true
systemctl disable firewalld 2>/dev/null || true
echo "  SELinux → permissive，firewalld → disabled"

# ─────────────────────────────────────────────────────────────
echo ""
echo "── [3/6] 載入核心模組與網路參數 ────────────────────────"
modprobe overlay
modprobe br_netfilter

tee /etc/modules-load.d/k8s.conf > /dev/null <<'EOF'
overlay
br_netfilter
EOF

tee /etc/sysctl.d/k8s.conf > /dev/null <<'EOF'
net.bridge.bridge-nf-call-iptables  = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward                 = 1
EOF

sysctl --system 2>&1 | grep -E "ip_forward|iptables"
echo "  核心參數設定完成"

# ─────────────────────────────────────────────────────────────
echo ""
echo "── [4/6] 安裝 containerd ────────────────────────────────"
# 從 Docker 官方 repo 安裝 containerd.io（CentOS Stream 10 適用）
dnf config-manager --add-repo https://download.docker.com/linux/centos/docker-ce.repo 2>/dev/null || true
dnf install -y containerd.io

# 產生預設設定並啟用 SystemdCgroup（K8s 與 containerd 整合必須）
containerd config default | tee /etc/containerd/config.toml > /dev/null
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml

systemctl enable --now containerd
echo "  containerd 狀態：$(systemctl is-active containerd)"
echo "  SystemdCgroup  ：$(grep SystemdCgroup /etc/containerd/config.toml | xargs)"

# ─────────────────────────────────────────────────────────────
echo ""
echo "── [5/6] 安裝 kubeadm / kubelet / kubectl v1.26.0 ──────"
# 舊版 packages.cloud.google.com repo 已失效，改用 pkgs.k8s.io
tee /etc/yum.repos.d/kubernetes.repo > /dev/null <<'EOF'
[kubernetes]
name=Kubernetes
baseurl=https://pkgs.k8s.io/core:/stable:/v1.26/rpm/
enabled=1
gpgcheck=1
gpgkey=https://pkgs.k8s.io/core:/stable:/v1.26/rpm/repodata/repomd.xml.key
EOF

dnf install -y \
  kubeadm-1.26.0 \
  kubelet-1.26.0 \
  kubectl-1.26.0 \
  --disableexcludes=kubernetes

systemctl enable kubelet
echo "  kubeadm：$(kubeadm version --output short 2>/dev/null)"

# ─────────────────────────────────────────────────────────────
echo ""
echo "── [6/6] kubelet drop-in 與 containerd socket 設定 ─────"
# 關鍵：pkgs.k8s.io 的 kubelet.service 為最簡版（ExecStart=/usr/bin/kubelet 無任何參數）
# 沒有此 drop-in，kubelet 啟動後立即崩潰並報告：
#   "container runtime endpoint address was not specified or empty"
mkdir -p /etc/systemd/system/kubelet.service.d
tee /etc/systemd/system/kubelet.service.d/10-kubeadm.conf > /dev/null <<'EOF'
[Service]
Environment="KUBELET_KUBECONFIG_ARGS=--bootstrap-kubeconfig=/etc/kubernetes/bootstrap-kubelet.conf --kubeconfig=/etc/kubernetes/kubelet.conf"
Environment="KUBELET_CONFIG_ARGS=--config=/var/lib/kubelet/config.yaml"
EnvironmentFile=-/var/lib/kubelet/kubeadm-flags.env
EnvironmentFile=-/etc/sysconfig/kubelet
ExecStart=
ExecStart=/usr/bin/kubelet $KUBELET_KUBECONFIG_ARGS $KUBELET_CONFIG_ARGS $KUBELET_KUBEADM_ARGS $KUBELET_EXTRA_ARGS
EOF

# 告訴 kubelet 使用 containerd 的 socket 路徑
mkdir -p /etc/sysconfig
echo 'KUBELET_EXTRA_ARGS=--container-runtime-endpoint=unix:///var/run/containerd/containerd.sock' \
  > /etc/sysconfig/kubelet

systemctl daemon-reload
echo "  drop-in 建立完成"

# ─────────────────────────────────────────────────────────────
echo ""
echo "── [加入叢集] kubeadm join ──────────────────────────────"
kubeadm join "${MASTER_IP}:6443" \
  --token "${JOIN_TOKEN}" \
  --discovery-token-ca-cert-hash "sha256:${JOIN_HASH}" \
  --cri-socket=unix:///var/run/containerd/containerd.sock

# ─────────────────────────────────────────────────────────────
echo ""
echo "══════════════════════════════════════════════════════════"
echo " Worker 節點初始化完成！"
echo "══════════════════════════════════════════════════════════"
echo ""
echo "請在 master 執行以下指令確認此節點已加入："
echo "  kubectl get nodes"
echo ""
echo "正常狀態應顯示（等待約 30 秒）："
echo "  NAME     STATUS   ROLES    AGE   VERSION"
echo "  master   Ready    control-plane  ..."
echo "  node1    Ready    <none>         ..."
echo "  node2    Ready    <none>         ..."
