# Kubernetes Network Security Policies

Network security policies in Kubernetes are rules that control the flow of network traffic between pods and other network endpoints within a Kubernetes cluster. These policies, called **NetworkPolicies**, enable you to specify which ingress (incoming) and egress (outgoing) traffic is allowed to and from pods. They are an essential part of Kubernetes security, helping to ensure that communication between pods adheres to defined rules and limits exposure to potential threats.

- don't forget to open the pipeline editor and change to `k apply -f manifests/`


```bash

k -n default get po -o wide

k -n restricted exec -it # then delete

k -n restricted get po

k -n restricted exec -it # insert pod name to exec 



```

- add a deny-all rule
```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-ingress
  namespace: restriced
spec:
  podSelector: {}
  policyTypes:
  - Ingress
  - Egress
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-ingress
  namespace: default
spec:
  podSelector: {}
  policyTypes:
  - Ingress
  - Egress

```

- create another app in the default namespace, which tries to communicate with the restricted pod
```bash
apiVersion: v1
kind: Pod
metadata:
  creationTimestamp: null
  labels:
    run: nginx
  name: nginx
  namespace: default
spec:
  containers:
  - image: nginx
    name: nginx
    ports:
    - containerPort: 8080
```

- create a specific netpol for that pod to pod communication using https://editor.networkpolicy.io/:
```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-to-restricted-netpol
  namespace: default
spec:
  podSelector: {}
  ingress:
    - from:
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: default
    - from:
        - podSelector:
            matchLabels:
              run: nginx
      ports:
        - port: 8080
  egress:
    - to:
        - podSelector:
            matchLabels:
              app: nginx-secure
      ports:
        - port: 8080
    - to:
        - namespaceSelector:
            matchLabels:
              pod-security.kubernetes.io/enforce: restricted

```

the other way:
```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: restricted-to-default-netpol
  namespace: restricted
spec:
  podSelector: {}
  ingress:
    - from:
        - podSelector:
            matchLabels:
              run: nginx
      ports:
        - port: 8080
    - from:
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: default
  egress:
    - to:
        - podSelector:
            matchLabels:
              run: nginx
      ports:
        - port: 8080
    - to:
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: default
```


test from default pod to restricted pod:
```bash
k -n restricted get po -o wide

k -n default exec -it nginx -- sh
# curl http://10.109.48.113:8080


```

test from restricted pod to default pod:
```bash
k -n default get po -o wide

k -n restricted exec -it nginx-secure-659c5bd888-9hv5n -- sh
# curl http://192.168.142.94:8080


```



---


### Key Features of NetworkPolicies

1. **Pod Selector**:
    
    - NetworkPolicies use labels to select pods to which the policy applies.
    - You define rules based on pod labels, so the policy dynamically applies as pods are added or removed.
2. **Traffic Direction**:
    
    - **Ingress**: Controls traffic into the selected pods.
    - **Egress**: Controls traffic leaving the selected pods.
3. **Rules for Traffic Control**:
    
    - Based on source/destination (IP blocks, namespaces, or other pods).
    - Based on protocol and port (e.g., TCP on port 80).
4. **Default Deny Behavior**:
    
    - If a pod is selected by one or more NetworkPolicies, it defaults to **deny-all** unless explicitly allowed by the rules.

### Components of a NetworkPolicy

1. **Pod Selector**: Specifies which pods the policy applies to.
2. **Policy Types**:
    - `Ingress`: Governs incoming traffic.
    - `Egress`: Governs outgoing traffic.
3. **Rules**:
    - Specify conditions for allowed traffic, such as source, destination, and ports.

### Example NetworkPolicy YAML

This example allows HTTP traffic only from pods with the label `role=frontend` to a group of pods labeled `role=backend`:

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-frontend-to-backend
  namespace: my-namespace
spec:
  podSelector:
    matchLabels:
      role: backend
  policyTypes:
  - Ingress
  ingress:
  - from:
    - podSelector:
        matchLabels:
          role: frontend
    ports:
    - protocol: TCP
      port: 80
```

### Implementation Details

- **CNI Plugin Support**: NetworkPolicies are enforced by the Container Network Interface (CNI) plugin used in your cluster (e.g., Calico, Cilium, Weave Net). Not all CNI plugins support NetworkPolicies.
    
- **Namespace Isolation**: NetworkPolicies are namespace-scoped, meaning they only apply to pods within the same namespace.
    

### Best Practices for Using NetworkPolicies

1. **Least Privilege**: Start with a "deny-all" policy and incrementally allow required traffic.
2. **Namespace Separation**: Use namespaces and policies together to enforce boundaries between environments (e.g., dev, staging, production).
3. **Monitor and Audit**: Regularly review policies to ensure they align with current application requirements and security standards.
4. **Test Policies**: Use tools like `netpol` validators to simulate traffic and verify that policies are effective.

NetworkPolicies are a powerful way to manage network security in Kubernetes, allowing for fine-grained control over communication between workloads and reducing the attack surface of your applications.