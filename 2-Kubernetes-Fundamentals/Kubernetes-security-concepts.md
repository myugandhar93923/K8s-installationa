# Kubernetes Security Concepts

## Kubernetes (K8S) Security
- Secure the API using RBAC
- Handling mutation and validation
- Encrypt Secrets
- Secure node to node traffic
- Patch node OS vulnerabilities
- Patch Kubernetes vulnerabilities

## Kubectl-proxy
- [Warning about kubeconfig file](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/create-cluster-kubeadm/#more-information)

```bash
kubectl proxy

curl 127.0.0.1:8080/api

# admin.conf
ls /etc/kubernetes/

```

## Creating a new user

```yaml
# config.yaml
apiVersion: kubeadm.k8s.io/v1beta3
kind: ClusterConfiguration
# Will be used as the target "cluster" in the kubeconfig
clusterName: "kubernetes"
# Will be used as the "server" (IP or DNS name) of this cluster in the kubeconfig
controlPlaneEndpoint: "172.30.1.2:6443"
# The cluster CA key and certificate will be loaded from this local directory
certificatesDir: "/etc/kubernetes/pki"
```

```bash
kubeadm kubeconfig user --config config.yaml --client-name admin --validity-period 999h > ~/.kube/admin-config

export KUBECONFIG=~/.kube/admin-config:~/.kube/config-backup

k config get-contexts

k config view --raw --flatten > ~/.kube/config

export KUBECONFIG=~/.kube/config

k config get-contexts

k config use-context admin@kubernetes

```

## Upgrade using Kubeadm

- [Upgrading the cluster using kubadm - K8s docs](https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/kubeadm-upgrade/)

```bash
kubeadm upgrade plan

kubeadm upgrade apply v1.30.3
```

## Create a new user in Killercoda

- [Create a new user in Kubernetes](https://killercoda.com/chadmcrowell/course/cka/kubernetes-create-user)