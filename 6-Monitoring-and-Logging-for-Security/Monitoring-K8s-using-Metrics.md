# Monitoring Kubernetes Clusters using Metrics Server

The **Metrics Server** can be used for monitoring basic resource usage in a Kubernetes cluster, but it has specific use cases and limitations compared to full-fledged monitoring solutions like **Prometheus**. Below is a detailed explanation of how Metrics Server fits into the Kubernetes monitoring ecosystem:

---

### **What is the Metrics Server?**

- **Metrics Server** is a lightweight, Kubernetes-native component that provides resource usage metrics (CPU and memory) for nodes and pods.
- It collects these metrics from the Kubernetes API (via the kubelet and cAdvisor) and exposes them through the Kubernetes `metrics.k8s.io` API.

### **Use Cases for Metrics Server**

1. **Cluster Autoscaling:**
    - The **Horizontal Pod Autoscaler (HPA)** uses Metrics Server to get CPU/memory metrics and make scaling decisions.
    - The **Vertical Pod Autoscaler (VPA)** can also use Metrics Server to adjust pod resource requests/limits.
    - The **Cluster Autoscaler** uses it indirectly to ensure proper scaling of nodes.
2. **Basic Monitoring and Debugging:**
    - You can use `kubectl top` to retrieve basic metrics about resource consumption for pods and nodes:
        - `kubectl top nodes` – View node-level CPU and memory usage.
        - `kubectl top pods` – View pod-level CPU and memory usage.
    - Useful for quick troubleshooting when debugging resource-related issues in your cluster.
3. **Lightweight Resource Tracking:**
    - For small-scale clusters where detailed monitoring is not required, Metrics Server provides enough visibility into resource usage without the overhead of setting up tools like Prometheus.

---

### **Limitations of Metrics Server**

While Metrics Server is useful for lightweight use cases, it has significant limitations:

1. **No Historical Data:**
- Metrics Server only provides **real-time metrics**. It does not store metrics over time, so it cannot be used for historical analysis or trend visualization.
2. **Limited Scope:**
- Metrics Server only supports CPU and memory metrics. It does not provide detailed metrics for other resources like disk I/O, network usage, or custom application metrics.
3. **Not for Detailed Monitoring or Alerting:**
- Metrics Server is not designed for comprehensive monitoring or creating alerts. It lacks the flexibility and extensibility of solutions like Prometheus.
4. **No Visualization:**    
- Metrics Server does not provide dashboards or visualization tools. You'll need to rely on `kubectl top` or integrate it with other tools.
5. **Scalability:**
- While suitable for small to medium clusters, Metrics Server might struggle in large clusters due to resource constraints.

---

### **When to Use Metrics Server**

- For lightweight use cases where you need **real-time metrics** but don't require historical data or advanced monitoring features.
- For enabling Kubernetes features like **HPA**, **VPA**, and quick, CLI-based resource monitoring.

---

### **When to Use Other Monitoring Tools**

If your use case requires historical data, advanced metrics, alerting, or visualization, consider integrating a full monitoring stack like **Prometheus**, **Grafana**, and **Loki**. These tools provide:

- Custom metric collection using application instrumentation.
- Long-term storage of metrics.
- Advanced visualization and alerting capabilities.
- Monitoring of additional resources (e.g., disk, network, custom app metrics).

---

In summary, Metrics Server is a good starting point for resource monitoring in Kubernetes, but for production-grade monitoring, it is typically complemented by more robust tools like Prometheus and Grafana.


## Install metrics server

```bash
wget https://gitlab.com/chadmcrowell/container-security-course/-/raw/main/5-Securing-K8s-Microservices/metrics-server.yaml


watch k get po -A

kubectl top nodes
kubectl top pods
```


```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  labels:
    k8s-app: metrics-server
  name: metrics-server
  namespace: kube-system
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  labels:
    k8s-app: metrics-server
    rbac.authorization.k8s.io/aggregate-to-admin: "true"
    rbac.authorization.k8s.io/aggregate-to-edit: "true"
    rbac.authorization.k8s.io/aggregate-to-view: "true"
  name: system:aggregated-metrics-reader
rules:
- apiGroups:
  - metrics.k8s.io
  resources:
  - pods
  - nodes
  verbs:
  - get
  - list
  - watch
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  labels:
    k8s-app: metrics-server
  name: system:metrics-server
rules:
- apiGroups:
  - ""
  resources:
  - nodes/metrics
  verbs:
  - get
- apiGroups:
  - ""
  resources:
  - pods
  - nodes
  verbs:
  - get
  - list
  - watch
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  labels:
    k8s-app: metrics-server
  name: metrics-server-auth-reader
  namespace: kube-system
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: Role
  name: extension-apiserver-authentication-reader
subjects:
- kind: ServiceAccount
  name: metrics-server
  namespace: kube-system
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  labels:
    k8s-app: metrics-server
  name: metrics-server:system:auth-delegator
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: system:auth-delegator
subjects:
- kind: ServiceAccount
  name: metrics-server
  namespace: kube-system
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  labels:
    k8s-app: metrics-server
  name: system:metrics-server
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: system:metrics-server
subjects:
- kind: ServiceAccount
  name: metrics-server
  namespace: kube-system
---
apiVersion: v1
kind: Service
metadata:
  labels:
    k8s-app: metrics-server
  name: metrics-server
  namespace: kube-system
spec:
  ports:
  - name: https
    port: 443
    protocol: TCP
    targetPort: https
  selector:
    k8s-app: metrics-server
---
apiVersion: apps/v1
kind: Deployment
metadata:
  labels:
    k8s-app: metrics-server
  name: metrics-server
  namespace: kube-system
spec:
  selector:
    matchLabels:
      k8s-app: metrics-server
  strategy:
    rollingUpdate:
      maxUnavailable: 0
  template:
    metadata:
      labels:
        k8s-app: metrics-server
    spec:
      containers:
      - args:
        - --cert-dir=/tmp
        - --secure-port=10250
        - --kubelet-preferred-address-types=InternalIP,ExternalIP,Hostname
        - --kubelet-use-node-status-port
        - --metric-resolution=15s
        - --kubelet-insecure-tls
        image: registry.k8s.io/metrics-server/metrics-server:v0.7.2
        imagePullPolicy: IfNotPresent
        livenessProbe:
          failureThreshold: 3
          httpGet:
            path: /livez
            port: https
            scheme: HTTPS
          periodSeconds: 10
        name: metrics-server
        ports:
        - containerPort: 10250
          name: https
          protocol: TCP
        readinessProbe:
          failureThreshold: 3
          httpGet:
            path: /readyz
            port: https
            scheme: HTTPS
          initialDelaySeconds: 20
          periodSeconds: 10
        resources:
          requests:
            cpu: 100m
            memory: 200Mi
        securityContext:
          allowPrivilegeEscalation: false
          capabilities:
            drop:
            - ALL
          readOnlyRootFilesystem: true
          runAsNonRoot: true
          runAsUser: 1000
          seccompProfile:
            type: RuntimeDefault
        volumeMounts:
        - mountPath: /tmp
          name: tmp-dir
      nodeSelector:
        kubernetes.io/os: linux
      priorityClassName: system-cluster-critical
      serviceAccountName: metrics-server
      volumes:
      - emptyDir: {}
        name: tmp-dir
---
apiVersion: apiregistration.k8s.io/v1
kind: APIService
metadata:
  labels:
    k8s-app: metrics-server
  name: v1beta1.metrics.k8s.io
spec:
  group: metrics.k8s.io
  groupPriorityMinimum: 100
  insecureSkipTLSVerify: true
  service:
    name: metrics-server
    namespace: kube-system
  version: v1beta1
  versionPriority: 100
```