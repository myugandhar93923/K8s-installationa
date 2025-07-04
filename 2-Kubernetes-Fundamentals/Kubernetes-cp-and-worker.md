# Kubernetes Control Plane and Worker Nodes

## Commands to run on the control plane node
```bash

k config view

k config get-contexts

k config set-context --current --namespace vault

# get the type of request for getting the version
k version -v 6

systemctl status kubelet

# this service points to the API server
# for kubelets and controllers to call API and monitor resources
# 
k get svc

k get ep kubernetes

k -n kube-system get po -o wide

k -n kube-system get ds

# kube-proxy applies iptables rules to ensure traffic from pod to pod

# look at the admin.conf
cd /etc/kubernetes

# get the cluster IP
# copy the ip address
k cluster-info

# curl the API
curl https://<copied-ip-address>:6443 --cacert ca --cert crt --key key

# get kube config
k config view --raw

echo "20384080377ws" | base64 -d > ca
echo "20384080377ws" | base64 -d > crt
echo "20384080377ws" | base64 -d > key

# curl the API with authentication
curl https://<copied-ip-address>:6443 --cacert ca --cert crt --key key

# get a list of running pods
curl https://192.168.1.2:6443/api/v1/pods --cacert ca --cert crt --key key


```