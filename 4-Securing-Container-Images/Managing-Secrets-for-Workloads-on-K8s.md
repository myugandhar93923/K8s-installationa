# Managing Secrets for Workloads on Kubernetes


Kubernetes provides encryption at rest for secrets stored in etcd. It supports multiple encryption providers:
- **AES-CBC**: AES encryption in CBC mode.
- **AES-GCM**: AES encryption in GCM mode (recommended for better security and performance).
- **Secretbox**: NaCl Secretbox for authenticated encryption.
- **Identity**: No encryption (data is stored as plain text).

The encryption providers and their keys are configured in an encryption configuration file, which the `kube-apiserver` uses.

> NOTE: Ensure the encryption key is securely backed up. If lost, the encrypted data cannot be recovered


```bash
# generate encryption key
# a 32-byte key is required
head -c 32 /dev/urandom | base64

ywHojK3TG0GvJULP7MpXJ/Q/hM1eTin/XcOyk8hbh9A=

# Create EncryptionConfiguration: Save the key and configure encryption for secrets in a file (e.g., `/etc/kubernetes/encryption-config.yaml`)
vim /etc/kubernetes/encryption-config.yaml

sudo chmod 600 /etc/kubernetes/encryption-config.yaml
sudo chown root:root /etc/kubernetes/encryption-config.yaml
```

```yaml
apiVersion: apiserver.config.k8s.io/v1
kind: EncryptionConfiguration
resources:
- resources:
  - secrets
  providers:
  - aescbc:
      keys:
      - name: key1
        secret: <base64-encoded-key> # Replace `<base64-encoded-key>` with the generated key.
  - identity: {}


apiVersion: apiserver.config.k8s.io/v1
kind: EncryptionConfiguration
resources:
- resources:
  - secrets
  providers:
  - aesgcm:
      keys:
      - name: key1
        secret: ywHojK3TG0GvJULP7MpXJ/Q/hM1eTin/XcOyk8hbh9A=
  - identity: {}

```

**Edit `kube-apiserver` Manifest**: Update the `kube-apiserver` static pod manifest (`/etc/kubernetes/manifests/kube-apiserver.yaml`) to include:

```yaml
- --encryption-provider-config=/etc/kubernetes/encryption-config.yaml


  volumeMounts:
    - mountPath: /etc/kubernetes/encryption-config.yaml
      name: encryption-config
      readOnly: true

  volumes:
  - hostPath:
      path: /etc/kubernetes/encryption-config.yaml
      type: File
    name: encryption-config
```

- check the api server logs to confirm encryption is enabled:

```bash
# Check the logs of the `kube-apiserver` to confirm that the encryption provider configuration has been loaded successfully
kubectl logs -n kube-system $(kubectl get pods -n kube-system -l component=kube-apiserver -o name)

# Look for messages indicating that the `EncryptionConfiguration` file has been loaded

```


**Verify Encryption**: Use `etcdctl` to confirm that secrets are encrypted

```bash
wget https://github.com/etcd-io/etcd/releases/download/v3.5.17/etcd-v3.5.17-linux-amd64.tar.gz

tar -xvzf etcd-v3.5.17-linux-amd64.tar.gz

sudo mv etcd-v3.5.17-linux-amd64/etcdctl /usr/local/bin/etcdctl

export ETCDCTL_API=3

etcdctl version

sudo etcdctl \
    --endpoints=https://127.0.0.1:2379 \
    --cert=/etc/kubernetes/pki/etcd/server.crt \
    --key=/etc/kubernetes/pki/etcd/server.key \
    --cacert=/etc/kubernetes/pki/etcd/ca.crt \
    get / --prefix --keys-only



# **Check the Logs**: Confirm that the `EncryptionConfiguration` was loaded successfully
kubectl logs -n kube-system $(kubectl get pods -n kube-system -l component=kube-apiserver -o name)

# **Inspect Encrypted Secrets in etcd**: Use `etcdctl` to check if secrets are stored in encrypted form:

# **Focus on Secrets**: The resources most commonly encrypted are **Secrets**. From the etcdctl output, some example keys include
/registry/secrets/calico-apiserver/calico-apiserver-certs
/registry/secrets/calico-system/node-certs
/registry/secrets/gitlab-agent-k8s-agent/k8s-agent-gitlab-agent-token

# **Inspect a Secret in etcd**: Use `etcdctl` to retrieve the value of one of these secrets. For example
sudo etcdctl \
    --endpoints=https://127.0.0.1:2379 \
    --cert=/etc/kubernetes/pki/etcd/server.crt \
    --key=/etc/kubernetes/pki/etcd/server.key \
    --cacert=/etc/kubernetes/pki/etcd/ca.crt \
    get /registry/secrets/calico-apiserver/calico-apiserver-certs

# If encryption is enabled, the values will appear as **base64-encoded ciphertext**, not plaintext.

```


---

### **1. Use Kubernetes Secrets Object**

- **Built-in Support**: Use Kubernetes Secrets (`apiVersion: v1`) to store sensitive data such as API keys, passwords, and certificates.
- **Encrypted by Default**: Starting from Kubernetes 1.13, secrets are base64-encoded at rest but can be encrypted using [encryption at rest](https://kubernetes.io/docs/tasks/administer-cluster/encrypt-data/).

---

### **2. Enable Encryption at Rest**

- **Protect Secrets on Disk**: Enable etcd encryption at rest to ensure secrets stored in etcd are encrypted.
- **Configuration**:
    - Add an encryption provider to the Kubernetes API server configuration.
    - Example configuration:

```yaml
kind: EncryptionConfiguration
apiVersion: apiserver.config.k8s.io/v1
resources:
  - resources:
	  - secrets
	providers:
	  - aescbc:
		  keys:
			- name: key1
			  secret: <base64-encoded-secret>
	  - identity: {}
```


---

### **3. Use Role-Based Access Control (RBAC)**

- **Restrict Access**: Apply the principle of least privilege to secrets.
- **Fine-Grained Policies**:
    - Only grant access to secrets to namespaces, service accounts, or users that need them.
    - Example Role for secret access:

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  namespace: default
  name: secret-reader
rules:
- apiGroups: [""]
  resources: ["secrets"]
  verbs: ["get"]
```


---

### **4. Use External Secret Management Systems**

- **Integrate with Vaults**: Use external secret management tools for enhanced security and features, such as:
    - **HashiCorp Vault**
    - **AWS Secrets Manager**
    - **Azure Key Vault**
    - **Google Secret Manager**
- **Benefits**:
    - Automated secret rotation.
    - Centralized secret storage.
    - Fine-grained access control.

---

### **5. Use Secret Injection Tools**

- **Dynamic Injection**: Tools like **External Secrets Operator**, **Secrets Store CSI Driver**, or **Vault Agent Injector** can dynamically inject secrets into pods without exposing them as Kubernetes Secrets.
- **Example with Secrets Store CSI Driver**:
    - Define a `SecretProviderClass` to fetch secrets from an external store.
    - Mount the secrets directly as files in the pod.

---

### **6. Avoid Hardcoding or Committing Secrets**

- **Environment Variables or ConfigMaps**: Never hardcode secrets in application code or store them in ConfigMaps or version control.
- **Audit Repositories**: Use tools like `git-secrets` or `truffleHog` to detect secret leaks.

---

### **7. Rotate Secrets Regularly**

- **Automate Rotation**: Use external tools or CI/CD pipelines to rotate secrets regularly.
- **Update Pods Automatically**: Use an operator or automation to restart pods when secrets change.

---

### **8. Protect Secrets in Transit**

- **Enable TLS**: Always communicate with the Kubernetes API server over TLS to protect secrets during API calls.
- **Use Service Meshes**: Employ a service mesh like Istio or Linkerd to secure communication between workloads.

---

### **9. Secure Workloads**

- **Pod Security Contexts**: Apply restrictive security contexts to minimize the risk of exposure if a pod is compromised.
- **Service Account**: Use distinct service accounts per workload to limit the scope of access.

---

### **10. Monitor and Audit Access**

- **Audit Logs**: Enable Kubernetes audit logs to track who accessed secrets.
- **Monitoring**: Use monitoring tools like Prometheus or Datadog to alert on unusual activity.

---

### **11. Apply Network Policies**

- **Restrict Pod Communication**: Use Network Policies to limit pod-to-pod or pod-to-service communication, reducing the blast radius of a potential breach.

---

### **12. Avoid Excessive Secret Size**

- **Kubernetes Limits**: Keep secrets under the size limit of 1MB. If larger, consider storing them externally.

---

### **13. Leverage Kubernetes Namespaces**

- **Isolation**: Use namespaces to isolate sensitive workloads and their secrets from other workloads.

---

### **14. Use Immutable Secrets**

- Mark secrets as immutable to prevent accidental updates:

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: my-secret
immutable: true
```


---

### **15. Validate and Backup Secrets**

- **Validation**: Use tools like OPA (Open Policy Agent) or Kyverno to enforce security policies on secret usage.
- **Backup**: Backup secrets securely, especially when using etcd encryption.
