# Restricting Access to the Kubernetes API

- Now that we've learned about restricted traffic from pod to pod, let's talk about restricting access to the API server!
- Talk mostly about API server access (network access to API on 6443, anonymous auth, etc.). The `--secure-port` in `/etc/kubernetes/manifests/kube-apiserver.yaml`
- Set up API server audit logs to monitor and detect unauthorized or suspicious access attempts. Configure policies to capture events at an appropriate verbosity level.

```bash
# create backup of kube-apiserver.yaml
sudo cp /etc/kubernetes/manifests/kube-apiserver.yaml ~/kube-apiserver.yaml

# open the file and search 6443
sudo vim /etc/kubernetes/manifests/kube-apiserver.yaml
```

```yaml
spec:
  containers:
  - command:
    - kube-apiserver
    - --advertise-address=10.1.0.2
    - --allow-privileged=true
    - --authorization-mode=Node,RBAC
    - --anonymous-auth=false # ADD THIS LINE
    - --client-ca-file=/etc/kubernetes/pki/ca.crt
    - --enable-admission-plugins=NodeRestriction,PodSecurity,MutatingAdmissionWebhook,ValidatingAdmissionWebhook
    - --enable-bootstrap-token-auth=true

```

check the api container:
```bash
sudo crictl ps

```

Check the API server logs to ensure it started correctly and is listening on the specified port:
```bash
journalctl -u kubelet | grep kube-apiserver

```

Enable audit logging in the `kube-apiserver.yaml` 

```bash

# create audit log directory
sudo mkdir -p /var/log/kubernetes

# change permissions on directory, 755 is 7(OWNER), 5(GROUP), 5(OTHERS)
# 7 = read (4) + write (2) + execute (1)
# 5 = read (4) + execute (1)
sudo chmod 755 /var/log/kubernetes

# Ensure that the `kube-apiserver` process has permission to write to the directory
sudo chown root:root /var/log/kubernetes

# create the audit policy file
# This policy logs metadata for any action involving Pods
sudo vim /etc/kubernetes/audit-policy.yaml

# set permissions for policy file
# 6 = 4 (read) + 2 (write)
# 4 = 4 (read)
sudo chmod 644 /etc/kubernetes/audit-policy.yaml
sudo chown root:root /etc/kubernetes/audit-policy.yaml
```

```yaml
# audit-policy.yaml
apiVersion: audit.k8s.io/v1
kind: Policy
rules:
  - level: Metadata
    resources:
      - group: ""
        resources: ["pods"]

```

```yaml
# Once the log file reaches maxsize 100 MB, it is rotated, and the older log files are kept as backups
# maxage = 30 days
# maxbackup = 10 most recent backup files are kept
spec:
  containers:
  - command:
    - kube-apiserver
    - --audit-log-path=/var/log/kubernetes/audit.log
    - --audit-log-maxage=30
    - --audit-log-maxbackup=10
    - --audit-log-maxsize=100
    - --audit-policy-file=/etc/kubernetes/audit-policy.yaml

  volumeMounts:
    - mountPath: /etc/kubernetes/audit-policy.yaml
      name: audit-policy
      readOnly: true
    - mountPath: /var/log/kubernetes
      name: audit-log
      readOnly: false

  volumes:
  - hostPath:
      path: /etc/kubernetes/audit-policy.yaml
      type: File
    name: audit-policy
  - hostPath:
      path: /var/log/kubernetes
      type: Directory
    name: audit-log
```

```bash
sudo crictl ps

# if api server doesn't start, check the logs
sudo journalctl -u kubelet | grep kube-apiserver
```

Generate Audit Events:
```bash
k run test-audit --image=nginx

k get po -A

k delete pod test-audit

# tail the audit log file 
sudo tail -f /var/log/kubernetes/audit.log

```



---




Restricting access to the Kubernetes API involves implementing a combination of best practices, network policies, role-based access control (RBAC), and other security measures. Here’s a breakdown of the steps you can take to secure your Kubernetes API.


---

To further restrict access to the Kubernetes API server and enhance its security, consider implementing the following strategies:

### 1. **API Server Authentication Methods**

- **Use Client Certificate Authentication**: Configure the API server to accept requests only from clients presenting valid X.509 client certificates signed by a trusted Certificate Authority (CA).
- **Enable OAuth or OIDC Authentication**: Use an external identity provider that supports OAuth2 or OIDC to restrict access to authenticated users only.

### 2. **IP Whitelisting**

- Use network policies or firewall rules to limit access to the API server to a specific set of trusted IP addresses or ranges.

### 3. **TLS and Secure Connections**

- **Enforce Strict TLS Settings**: Ensure all communication with the API server is encrypted using strong TLS configurations.
- **Certificate Rotation**: Regularly rotate TLS certificates to minimize exposure to compromised keys.

### 4. **API Server Configuration Options**

- **Set `--insecure-port=0`**: Disable the insecure port to ensure that only secure communication (via `--secure-port`) is allowed.
- **Set `--anonymous-auth=false`**: Disable anonymous access to prevent unauthenticated requests.
- **Disable Unused Features**: Turn off any features you don’t use with the `--disable-admission-plugins` and `--disable-feature-gates` flags.

### 5. **Network Security Controls**

- **Private Endpoint Access**: Use private endpoints (e.g., private link services or VPN) for API server access, isolating it from the public internet.
- **Ingress Security Groups**: Apply strict security groups or network ACLs to allow access only from specific trusted subnets or addresses.

### 6. **API Server Audit Logging**

- **Enable and Configure Audit Logging**: Set up API server audit logs to monitor and detect unauthorized or suspicious access attempts. Configure policies to capture events at an appropriate verbosity level.

### 7. **API Rate Limiting and Quotas**

- **Enable API Rate Limiting**: Prevent abuse by configuring API server rate limits using the `--max-requests-inflight` and `--max-mutating-requests-inflight` flags.

### 8. **Disable Token Authentication**

- Use only short-lived credentials like certificates or external identity tokens by disabling long-lived static tokens with `--token-auth-file` if used.

### 9. **Restrict Kubernetes Admission**

- **Admission Controllers**: Use admission controllers like `AlwaysDeny`, `NodeRestriction`, or `NamespaceLifecycle` to control how and who can interact with resources.

### 10. **DNS Restrictions**

- Avoid exposing the API server DNS to public or easily guessable names. Keep it behind private DNS or within secure networks.

### 11. **Restrict HTTP Methods**

- Use Web Application Firewalls (WAFs) or API Gateways to filter allowed HTTP methods (e.g., GET, POST) based on use-case needs.

### 12. **Control API Server Proxies**

- If proxies are used to access the API server, ensure they are configured securely with authentication and access controls.

These measures complement restricted network access and disabled anonymous authentication, providing a robust defense-in-depth approach to securing the Kubernetes API server.









---

### 2. **Restrict API Server Network Access**

- **Use a Private Network**: Ensure the Kubernetes API server is only accessible from within a private network or trusted IP ranges.
- **Control Access via Firewalls**: Use firewalls or security groups to allow access to the API server only from trusted IPs.
- **Ingress Whitelisting**: Restrict access to the API server with an ingress controller (if public exposure is necessary).

Example:

- On cloud platforms like AWS or GCP, configure security groups to allow access to `443/TCP` from a restricted set of IPs.

---

### 3. **Enable Authentication Mechanisms**

Ensure only authenticated users or systems can access the API.

- **Disable Anonymous Access**: Add the following flag to the API server:
    
```
--anonymous-auth=false
```
    
- **Use Secure Authentication**: Configure secure authentication methods such as X.509 certificates, OpenID Connect (OIDC), or tokens.

---

### 4. **Limit API Server Permissions for Service Accounts**

- Bind minimal roles to service accounts.
- Use `--use-service-account-credentials` in controllers to ensure they use restricted service account tokens.
- Set up `PodSecurityPolicy` or `Pod Security Admission` (in newer Kubernetes versions) to ensure pods don't gain excessive permissions.

---

### 5. **Enable Network Policies**

Network Policies can be used to control pod-to-API-server communication.

- Example NetworkPolicy to restrict API server communication:

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: restrict-api-access
  namespace: default
spec:
  podSelector:
    matchLabels: {}
  policyTypes:
  - Egress
  egress:
  - to:
    - ipBlock:
        cidr: 192.168.1.0/24 # Restrict to specific CIDR blocks
    ports:
    - protocol: TCP
      port: 443
```

---

### 6. **Restrict External Access**

- Use a load balancer with private IPs for internal-only access.
- For external access, consider using VPNs or bastion hosts to create a secure gateway.

---

### 7. **Audit and Monitor API Server Usage**

Enable API server audit logs to track access and detect unusual behavior.

- Example configuration in `kube-apiserver`:
    
```
--audit-log-path=/var/log/kubernetes/audit.log
--audit-log-maxage=30
--audit-log-maxbackup=10
--audit-log-maxsize=100
```
    

---

### 8. **Enable API Rate Limiting**

Prevent abuse or denial of service by configuring the API server to limit the number of requests.

- Example:
    
```
--max-requests-inflight=400
--max-mutating-requests-inflight=200
```
    

---

### 9. **Use Admission Controllers**

- Enable admission controllers such as `NodeRestriction`, `PodSecurity`, and `DenyEscalatingExec` to enforce policies at the API server level.
- Example to restrict external users from creating privileged pods:
    
```
--enable-admission-plugins=NodeRestriction,PodSecurity
```
    

---

### 10. **Secure Communication**

- Use TLS for all API server communication.
- Rotate certificates regularly using tools like `cert-manager`.

