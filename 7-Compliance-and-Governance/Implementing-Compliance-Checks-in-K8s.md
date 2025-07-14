# Implementing Compliance Checks in Kubernetes and GitLab


To install and run `kube-bench` in your Kubernetes cluster using GitLab Pipelines, you can follow these steps:

```yaml
apiVersion: batch/v1
kind: Job
metadata:
  name: kube-bench
  namespace: kube-system
spec:
  template:
    metadata:
      labels:
        app: kube-bench
    spec:
      serviceAccountName: kube-bench
      containers:
      - name: kube-bench
        image: docker.io/aquasec/kube-bench:v0.9.4
        command: ["kube-bench"]
        volumeMounts:
        - name: var-lib-kubelet
          mountPath: /var/lib/kubelet
          readOnly: true
        - name: etc-systemd
          mountPath: /etc/systemd
          readOnly: true
        - name: etc-kubernetes
          mountPath: /etc/kubernetes
          readOnly: true
        securityContext:
          runAsUser: 0
      restartPolicy: Never
      volumes:
      - name: var-lib-kubelet
        hostPath:
          path: /var/lib/kubelet
      - name: etc-systemd
        hostPath:
          path: /etc/systemd
      - name: etc-kubernetes
        hostPath:
          path: /etc/kubernetes
  backoffLimit: 1
```

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  namespace: kube-system
  name: kube-bench-role
rules:
- apiGroups: [""]
  resources: ["nodes"]
  verbs: ["get", "list", "watch"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: kube-bench-rolebinding
  namespace: kube-system
subjects:
- kind: ServiceAccount
  name: kube-bench
  namespace: kube-system
roleRef:
  kind: Role
  name: kube-bench-role
  apiGroup: rbac.authorization.k8s.io
```

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: kube-bench
  namespace: kube-system
```