#!/bin/bash

# Initialize Kubernetes control-plane node
sudo kubeadm init --pod-network-cidr=192.168.0.0/16 --cri-socket=unix:///run/containerd/containerd.sock

# Set up kubeconfig
sudo mkdir -p $HOME/.kube
sudo cp -i /etc/kubernetes/admin.conf $HOME/.kube/config
sudo chown $(id -u):$(id -g) $HOME/.kube/config

# Create alias for kubectl command
echo "alias k=kubectl" >> $HOME/.bashrc
source $HOME/.bashrc

echo "Kubernetes initialization complete! Use 'k' as an alias for kubectl."