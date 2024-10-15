#!/bin/bash

# Create deployment.yaml file with Nginx deployment configuration
cat <<EOF > ~/deployment.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  creationTimestamp: null
  labels:
    app: nginx
  name: nginx
spec:
  replicas: 1
  selector:
    matchLabels:
      app: nginx
  strategy: {}
  template:
    metadata:
      creationTimestamp: null
      labels:
        app: nginx
    spec:
      containers:
      - name: nginx
        image: nginx
        resources: {}
status: {}
EOF

echo "deployment.yaml created successfully."

# Apply the deployment using kubectl
kubectl create -f ~/deployment.yaml
kubectl get deploy
kubectl get po