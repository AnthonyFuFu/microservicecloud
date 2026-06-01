#!/bin/bash
# ============================================================
# K8s Master 節點初始化腳本
# 適用：CentOS Stream 10，K8s v1.26.0
# 執行：sudo bash k8s/setup-k8s-master.sh <MASTER_IP>
# ============================================================
set -e

MASTER_IP="${1:-$(hostname -I | awk '{print $1}')}"
echo "Master IP: $MASTER_IP"

echo "── [1/9] 停用 swap、SELinux、firewall ──────────────────────"
swapoff -a && sed -i '/swap/d' /etc/fstab
setenforce 0 2>/dev/null; sed -i 's/^SELINUX=enforcing/SELINUX=permissive/' /etc/selinux/config
systemctl stop firewalld 2>/dev/null; systemctl disable firewalld 2>/dev/null

echo "── [2/9] 核心模組 ──────────────────────────────────────────"
modprobe overlay && modprobe br_netfilter
tee /etc/modules-load.d/k8s.conf <<'EOF'
overlay
br_netfilter
EOF
tee /etc/sysctl.d/k8s.conf <<'EOF'
net.bridge.bridge-nf-call-iptables  = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward                 = 1
EOF
sysctl --system

echo "── [3/9] containerd 設定（SystemdCgroup=true）──────────────"
containerd config default | tee /etc/containerd/config.toml > /dev/null
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
systemctl restart containerd

echo "── [4/9] 安裝 K8s 套件 ─────────────────────────────────────"
rm -f /etc/yum.repos.d/kubernetes.repo
tee /etc/yum.repos.d/kubernetes.repo <<'EOF'
[kubernetes]
name=Kubernetes
baseurl=https://pkgs.k8s.io/core:/stable:/v1.26/rpm/
enabled=1
gpgcheck=1
gpgkey=https://pkgs.k8s.io/core:/stable:/v1.26/rpm/repodata/repomd.xml.key
EOF
dnf install -y kubelet-1.26.0 cri-tools conntrack-tools socat kubernetes-cni \
  --disableexcludes=kubernetes
systemctl enable kubelet

echo "── [5/9] kubelet drop-in（關鍵）───────────────────────────"
mkdir -p /etc/systemd/system/kubelet.service.d
tee /etc/systemd/system/kubelet.service.d/10-kubeadm.conf <<'EOF'
[Service]
Environment="KUBELET_KUBECONFIG_ARGS=--bootstrap-kubeconfig=/etc/kubernetes/bootstrap-kubelet.conf --kubeconfig=/etc/kubernetes/kubelet.conf"
Environment="KUBELET_CONFIG_ARGS=--config=/var/lib/kubelet/config.yaml"
EnvironmentFile=-/var/lib/kubelet/kubeadm-flags.env
EnvironmentFile=-/etc/sysconfig/kubelet
ExecStart=
ExecStart=/usr/bin/kubelet $KUBELET_KUBECONFIG_ARGS $KUBELET_CONFIG_ARGS $KUBELET_KUBEADM_ARGS $KUBELET_EXTRA_ARGS
EOF
systemctl daemon-reload

mkdir -p /etc/sysconfig
echo 'KUBELET_EXTRA_ARGS=--container-runtime-endpoint=unix:///var/run/containerd/containerd.sock' \
  > /etc/sysconfig/kubelet

echo "── [6/9] kubeadm init ──────────────────────────────────────"
kubeadm init \
  --pod-network-cidr=10.244.0.0/16 \
  --kubernetes-version=v1.26.0 \
  --apiserver-advertise-address="${MASTER_IP}" \
  --cri-socket=unix:///var/run/containerd/containerd.sock \
  2>&1 | tee /tmp/kubeadm-init.log

echo "── [7/9] 設定 kubectl ──────────────────────────────────────"
mkdir -p /root/.kube
cp /etc/kubernetes/admin.conf /root/.kube/config

echo "── [8/9] Flannel CNI + local-path-provisioner ──────────────"
kubectl apply -f https://github.com/flannel-io/flannel/releases/latest/download/kube-flannel.yml
kubectl apply -f https://raw.githubusercontent.com/rancher/local-path-provisioner/master/deploy/local-path-storage.yaml
kubectl patch storageclass local-path \
  -p '{"metadata":{"annotations":{"storageclass.kubernetes.io/is-default-class":"true"}}}'

echo "── [9/9] 安裝 Java 21 + Maven ──────────────────────────────"
dnf install -y java-21-openjdk-devel
curl -fsSL https://downloads.apache.org/maven/maven-3/3.9.9/binaries/apache-maven-3.9.9-bin.tar.gz \
  | tar -xz -C /opt
ln -sf /opt/apache-maven-3.9.9/bin/mvn /usr/local/bin/mvn

echo ""
echo "══════════════════════════════════════════════════════"
echo " Master 初始化完成！"
echo "══════════════════════════════════════════════════════"
echo ""
echo "請將下方 join 指令複製到 node1、node2 執行："
echo ""
grep "kubeadm join" /tmp/kubeadm-init.log -A 2
echo ""
echo "確認節點（等 1-2 分鐘）："
echo "  kubectl get nodes"
