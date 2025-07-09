# System Hardening for Kubernetes

- now that we've talked about securing the API, network policies, and pod security policy, let's talk about RBAC

```bash
# Audit and Remove Unnecessary Permissions: Regularly audit the `ClusterRole` and `Role` bindings
k get clusterrole

k get role -A

k get clusterrolebinding

k get rolebindings -A

# get user kubernetes-admin
k config view --minify -o jsonpath='{.users[0].name}'

# list permissions
k auth can-i --list

kubectl auth can-i '*' '*'

# get the certificate data from 
sudo KUBECONFIG=/etc/kubernetes/admin.conf kubectl config view --raw -o jsonpath='{.users[0].user.client-certificate-data}' | base64 -d > /tmp/kubernetes-admin.crt

# view the certificate, looking for cluster-admins
openssl x509 -in /tmp/kubernetes-admin.crt -noout -text

# inspect the clusterrolebindings to find the cluster-admins
kubectl get clusterrolebindings -o yaml | grep -a5 "kubeadm:cluster-admins"

kubectl get clusterrolebindings kubeadm:cluster-admins -o yaml



```


- https://kubernetes.io/docs/reference/access-authn-authz/rbac/
- [hardening guide](https://kubernetes.io/docs/concepts/security/hardening-guide/authentication-mechanisms/)


```bash

# generate a new certificate for the user.
# Generate Private Key and Certificate Signing Request (CSR)
openssl genrsa -out chad.key 2048
openssl req -new -key chad.key -out chad.csr -subj "/CN=chad/O=custom-view-users"

# Sign the CSR with the Kubernetes cluster’s Certificate Authority (CA). Run the following on the control plane node
# This generates a `chad.crt` signed by the cluster’s CA
sudo openssl x509 -req -in chad.csr -CA /etc/kubernetes/pki/ca.crt -CAkey /etc/kubernetes/pki/ca.key -CAcreateserial -out chad.crt -days 365 -sha256

# To allow the new user to authenticate with the cluster, create a new kubeconfig file
kubectl config set-cluster kubernetes-cluster \
  --certificate-authority=/etc/kubernetes/pki/ca.crt \
  --embed-certs=true \
  --server=https://192.168.1.2:6443 \
  --kubeconfig=chad-config

kubectl config set-credentials chad \
  --client-certificate=chad.crt \
  --client-key=chad.key \
  --embed-certs=true \
  --kubeconfig=chad-config

kubectl config set-context chad-context \
  --cluster=kubernetes-cluster \
  --namespace=default \
  --user=chad \
  --kubeconfig=chad-config

kubectl config use-context chad-context --kubeconfig=chad-config

# Bind the chad User to the `view` ClusterRole
# Now, grant the `view` role to the `chad-user`
kubectl create clusterrolebinding chad-view-binding \
  --clusterrole=view \
  --user=chad

kubectl create rolebinding chad-view-binding \
  --role=view \
  --user=chad \
  --namespace=default

# test with user
kubectl --kubeconfig=chad-config get pods

# test unauthorized
kubectl --kubeconfig=chad-config run nginx2 --image nginx

# switch back to kubernetes-admin
k config use-context kubernetes-admin@kubernetes


```



### 0. **Enable Role-Based Access Control (RBAC)**

RBAC allows you to define granular permissions for users, groups, and service accounts.

- **Audit and Remove Unnecessary Permissions**: Regularly audit the `ClusterRole` and `Role` bindings.
- **Use the Principle of Least Privilege**: Grant only the necessary permissions required for a specific role or user.

For example:

```yaml
kind: Role
apiVersion: rbac.authorization.k8s.io/v1
metadata:
  namespace: default
  name: pod-reader
rules:
- apiGroups: [""]
  resources: ["pods"]
  verbs: ["get", "watch", "list"]
```


To determine which user you are and what role you are assigned in a Kubernetes cluster using `kubectl`, you can follow these steps:

### 1. **Identify the User**

- The user you are authenticated as is determined by the credentials in your current kubeconfig file. Use the following command to see your user:

```bash
kubectl config view --minify -o jsonpath='{.users[0].name}'
```

This will output the name of the user configured in your kubeconfig.

### 2. **Check Your Permissions (Role)**

- To see what permissions (roles) are assigned to you, use the following command:
    
    ```bash
    kubectl auth can-i --list
    ```
    
    This command lists all the API verbs and resources you are allowed to access with your current credentials.

### 3. **Get Detailed Information About Roles and RoleBindings**

- If you need to see which specific `Role` or `ClusterRole` is bound to your user, you can inspect `RoleBinding` and `ClusterRoleBinding` resources:
    
    ```bash
    kubectl get rolebindings --all-namespaces -o yaml | grep -A 10 -B 10 "<username>"
    kubectl get clusterrolebindings -o yaml | grep -A 10 -B 10 "<username>"
    ```
    
    Replace `<username>` with the name of the user from step 1.
    
- Alternatively, filter based on your user directly:
    
    ```bash
    kubectl get rolebindings,clusterrolebindings --all-namespaces -o wide | grep <username>
    ```
    

### 4. **Test Specific Permissions**

- To test if you can perform a specific action on a resource, use:
    
    ```bash
    kubectl auth can-i <verb> <resource>
    ```
    
    For example:
    
    ```bash
    kubectl auth can-i create pods
    ```
    

These commands will give you a clear understanding of your user identity and associated permissions within the Kubernetes cluster. Let me know if you need help interpreting the output!


---

System hardening for a Kubernetes cluster involves securing its components and environment to minimize vulnerabilities and reduce the attack surface. Here’s a comprehensive guide to hardening your Kubernetes cluster.

### **1. Kubernetes Configuration Hardening**

- **Use Role-Based Access Control (RBAC):**  
    Configure RBAC to enforce the principle of least privilege for users, applications, and services.
- **Enable Audit Logging:**  
    Use Kubernetes audit logs to track access and changes to the cluster.
- **Restrict API Server Access:**  
    Use network policies, firewalls, and secure endpoints to limit access to the Kubernetes API.
- **Use Pod Security Standards (PSS):**  
    Enforce pod security admission policies to restrict pod configurations, such as privileged pods or containers running as root.

---

### **2. Network Security**

- **Implement Network Policies:**  
    Use Kubernetes network policies to control traffic flow between pods and external endpoints.
- **Secure Kubernetes Control Plane Communication:**  
    Encrypt communication between control plane components using TLS.
- **Enable CNI Plugins for Network Security:**  
    Use plugins like Calico or Cilium to implement micro-segmentation and secure networking.

---

### **3. Node Security**

- **Use Minimal Base Images:**  
    Use lightweight operating systems like Flatcar, Bottlerocket, or Ubuntu Minimal to reduce attack surfaces.
- **Limit Node Access:**  
    Disable SSH access or limit it to essential personnel only.
- **Keep Nodes Updated:**  
    Regularly patch and update the operating system and Kubernetes binaries.

---

### **4. Container and Runtime Security**

- **Run Non-Root Containers:**  
    Configure containers to run as non-root users.
- **Use Seccomp and AppArmor:**  
    Apply seccomp profiles and AppArmor policies to isolate container behavior.
- **Use Image Scanning Tools:**  
    Scan container images for vulnerabilities using tools like Trivy or Clair.
- **Restrict Privileged Containers:**  
    Avoid using privileged containers unless absolutely necessary.

---

### **5. Data Security**

- **Encrypt Secrets:**  
    Use a key management system (KMS) to encrypt Kubernetes secrets at rest.
- **Restrict Secret Access:**  
    Use RBAC to limit access to sensitive information stored in secrets.
- **Encrypt Persistent Storage:**  
    Ensure persistent volumes and underlying storage are encrypted.

---

### **6. Secure External Dependencies**

- **Harden etcd:**  
    Encrypt etcd data at rest and secure communication to etcd with TLS.
- **Limit External Access:**  
    Avoid exposing etcd or other critical services directly to the public internet.

---

### **7. Monitoring and Logging**

- **Use Security Monitoring Tools:**  
    Deploy tools like Falco, Sysdig, or Kube-bench to detect anomalies and policy violations.
- **Centralized Logging:**  
    Aggregate logs from all components and monitor for suspicious activity using tools like ELK or Loki.

---

### **8. Supply Chain Security**

- **Verify Image Provenance:**  
    Use tools like Cosign or Notary to sign and verify container images.
- **Restrict Image Sources:**  
    Configure Kubernetes to pull images only from trusted registries.
- **Automate Updates:**  
    Automate dependency and patch updates to ensure vulnerabilities are addressed quickly.

---

### **9. Secure CI/CD Pipelines**

- **Use Dedicated Service Accounts:**  
    Grant CI/CD pipelines minimal access using Kubernetes service accounts.
- **Scan CI/CD Outputs:**  
    Scan generated artifacts and manifests for security issues.
- **Validate Manifests:**  
    Use tools like OPA Gatekeeper or Kyverno to enforce policy checks on manifests before deployment.

---

### **10. General Security Best Practices**

- **Enable API Rate Limiting:**  
    Protect the API server from denial-of-service attacks by configuring rate limits.
- **Implement Multi-Factor Authentication (MFA):**  
    Enforce MFA for access to the Kubernetes API and supporting tools.
- **Conduct Regular Penetration Testing:**  
    Simulate attacks to identify and fix vulnerabilities in the cluster.

