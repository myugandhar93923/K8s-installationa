# Admission Controllers & Pod Security Admission in Kubernetes

- now that we've build, scanned and run our image in Kubernetes, let's go ahead and talk about the ways we can secure the app now running in Kubernetes with admission control
- setup ingress resources
	- install ingress controller
	- create ingress resource
	- create TLS certificate
- apply admission controllers
	- enable pod security admission 
	- configure validating and mutating admission webhooks 
	- define security policies for ingress
	- configure network policies  


## Enable Admission Controller

Applying **Admission Controllers** and **Pod Security Admission** to your Kubernetes application involves a step-by-step process to ensure security and compliance within your cluster. Below is a detailed guide on implementing these features in your **kubeadm** cluster.

Admission controllers are plugins that intercept requests to the Kubernetes API server before persistence. They validate or mutate requests based on policies.

1. **List Enabled Admission Controllers**: Check which admission controllers are already enabled:
```bash
kubectl get pods -n kube-system -l component=kube-apiserver -o yaml | grep enable-admission-plugins

```

The output will show a flag like:
```yaml
--enable-admission-plugins=NodeRestriction,NamespaceLifecycle
```


2. . **Modify the API Server Configuration**: To add or customize admission controllers:

   - Edit the **kube-apiserver manifest** file on the control plane node. The manifest is typically located at:
```bash
sudo vim /etc/kubernetes/manifests/kube-apiserver.yaml
```

 -  Add or modify the `--enable-admission-plugins` flag to include relevant controllers:
   
```yaml
- --enable-admission-plugins=PodSecurity,MutatingAdmissionWebhook,ValidatingAdmissionWebhook
```

3. **Reload the API Server**:

- After saving changes, the kubelet will restart the API server automatically.

5. **Verify**: Ensure the new plugins are active:
```bash
k -n kube-system get pods -l component=kube-apiserver -o yaml
```

## Implement Pod Security Admission

Pod Security Admission enforces security profiles at the namespace level, based on predefined security levels (Privileged, Baseline, Restricted).

Starting with Kubernetes 1.25, **Pod Security Admission** is applied using **labels** on namespaces, not annotations. The transition to using labels makes the implementation cleaner and easier to manage.

## Using Labels for Pod Security Admission

### 1. Apply a Pod Security Label to a Namespace

To enforce a security level (e.g., `restricted`) for a namespace, apply a label:

```bash
k create ns restricted

kubectl label namespace restricted \
  pod-security.kubernetes.io/enforce=restricted \
  --overwrite
```


### Optional Labels for Warnings and Audits

You can also set labels for `warn` and `audit` modes to monitor violations without enforcing them:

```bash
k create ns passive

kubectl label namespace passive \
  pod-security.kubernetes.io/warn=restricted \
  pod-security.kubernetes.io/audit=restricted \
  --overwrite
```

## Verify the Labels

To confirm that the labels were applied correctly, run:

```bash
k get ns restricted --show-labels

k get ns passive --show-labels
```


- **Pod Security Admission (Kubernetes Docs)**:  
 [https://kubernetes.io/docs/concepts/security/pod-security-admission/](https://kubernetes.io/docs/concepts/security/pod-security-admission/)


- add the namespace to the deploy step in the pipeline


```bash
k -n restricted get deploy,po

k -n restricted get events
```


change YAML from this:
```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  creationTimestamp: null
  labels:
    app: nginx
  name: nginx-secure
  namespace: restricted
spec:
  replicas: 1
  selector:
    matchLabels:
      app: nginx
  template:
    metadata:
      labels:
        app: nginx
    spec:
      containers:
      - image: IMAGE_PLACEHOLDER
        name: nginx
        ports:
        - containerPort: 8080
        securityContext:
          runAsUser: 100
          runAsGroup: 100
          allowPrivilegeEscalation: false
```

to this:
```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  labels:
    app: nginx
  name: nginx-secure
  namespace: restricted
spec:
  replicas: 1
  selector:
    matchLabels:
      app: nginx
  template:
    metadata:
      labels:
        app: nginx
    spec:
      containers:
      - image: IMAGE_PLACEHOLDER
        name: nginx
        ports:
        - containerPort: 8080
        securityContext:
          runAsUser: 1000  # Ensure this is not 0
          runAsGroup: 1000
          runAsNonRoot: true  # Must explicitly state the container will not run as root
          allowPrivilegeEscalation: false
          capabilities:
            drop:  # Drop all capabilities for maximum security
            - ALL
          seccompProfile:
            type: RuntimeDefault  # Use the RuntimeDefault seccomp profile for security

```





## Apply Webhooks for Admission Control

### Overview:

Admission webhooks can be used for custom validation or mutation logic.

### Steps:

1. **Deploy a Mutating Webhook**:
    
    - Example: Add labels to all pods.
    - Create the webhook configuration:
        
```yaml
apiVersion: admissionregistration.k8s.io/v1
kind: MutatingWebhookConfiguration
metadata:
  name: pod-labeler
webhooks:
- name: label-pods.example.com
  rules:
  - apiGroups: [""]
    apiVersions: ["v1"]
    resources: ["pods"]
    operations: ["CREATE"]
    scope: "Namespaced"  # Optional: can be "Cluster" or "Namespaced"
  clientConfig:
    service:
      name: webhook-service
      namespace: default
      path: /mutate
    caBundle: <BASE64-ENCODED-CERTIFICATE>
  admissionReviewVersions: ["v1"]  # Specify supported versions for AdmissionReview
  sideEffects: "None"  # Declare the side effects of the webhook

```

- Implement the webhook service to handle requests.

The `caBundle` is a **Base64-encoded certificate** that ensures secure communication between Kubernetes and your webhook service. Here's how you can generate or obtain it:

### Obtain `caBundle`

#### 1. **Generate a Self-Signed Certificate**
If you don’t already have a certificate, you can generate one for your webhook using tools like `openssl` or `cfssl`.

##### Using `openssl`:
1. Create a private key:
```bash
openssl genrsa -out webhook.key 2048
```
1. Create a certificate signing request (CSR):
```bash
openssl req -new -key webhook.key -subj "/CN=webhook-service.default.svc" -out webhook.csr
```

- Replace `webhook-service.default.svc` with your service’s DNS name in the cluster.

3. Generate a self-signed certificate:
```bash
openssl x509 -req -days 365 -in webhook.csr -signkey webhook.key -out webhook.crt
```

4. Base64-encode the certificate:
```bash
cat webhook.csr | base64 | tr -d '\n'

```

The output of this command is your `caBundle`.

#### Using Kubernetes’ CertificateSigningRequest (CSR) API
If you prefer a Kubernetes-native approach, you can generate a certificate signed by the Kubernetes cluster CA.

1. Create a CSR YAML:
```yaml
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata:
 name: webhook-service.default
spec:
 groups:
 - system:authenticated
 request: <BASE64_ENCODED_CSR>
 signerName: kubernetes.io/kube-apiserver-client
 usages:
 - digital signature
 - key encipherment
 - server auth
```

Replace `<BASE64_ENCODED_CSR>` with the Base64-encoded output of your CSR:
```bash
cat webhook.csr | base64 | tr -d '\n'

```

2. Apply the CSR to the cluster:
```bash
kubectl apply -f csr.yaml
```

3. Approve the CSR:
```bash
kubectl certificate approve webhook-service.default
```

4. Retrieve the signed certificate:
```bash
kubectl get csr webhook-service.default -o jsonpath='{.status.certificate}' | base64 -d > webhook.crt
```

5. Base64-encode the certificate:
```bash
cat webhook.crt | base64 -w0
```


#### Extract CA from the Kubernetes Cluster
If you’re using a cluster-signed certificate, you can extract the cluster’s CA certificate.

1. Access the Kubernetes CA certificate directly:
```bash
cat /etc/kubernetes/pki/ca.crt | base64 -w0
```

2. If you’re running Kubernetes in a managed environment, the CA might be available through the Kubernetes API:
```bash
kubectl get configmap -n kube-system extension-apiserver-authentication -o jsonpath='{.data.client-ca-file}' | base64 -w0
```


### Add `caBundle` to the Webhook Configuration
Take the Base64-encoded certificate and paste it in the `caBundle` field in your `MutatingWebhookConfiguration` YAML:
```yaml
caBundle: <BASE64_ENCODED_CERTIFICATE>
```

### Tips
- Ensure the DNS name in the certificate matches your webhook service name (e.g., `webhook-service.default.svc`).
- If using a self-signed certificate, distribute the `ca.crt` to Kubernetes so it trusts the webhook.
- Use tools like `kubeadm` or Helm (e.g., `cert-manager`) for managing certificates if needed.





2. **Deploy a Validating Webhook**:

- Example: Reject pods without resource limits.
- Similar to the mutating webhook, define a validating webhook configuration.

3. **Test the Webhooks**:
- Create pods that violate the webhook rules to validate enforcement.

---


## Test End-to-End

1. **Verify Pod Security**:
    - Try deploying insecure workloads and confirm enforcement.
2. **Validate Webhook Behavior**:
    - Test mutating and validating webhooks with sample pods.
3. **Access Application**:
    - Access your application through the assigned external IP from MetalLB.




---

## create a service from the nginx-secure deploy

```bash
k config set-context --current --namespace gitlab-runner

k expose deploy nginx-secure --port 80 --target-port 8080
```

### install metalLB and assign it a single IP

Here’s how to configure MetalLB with your specific public IP (`212.2.240.141`) and link it to your already-installed NGINX ingress controller in your test Kubernetes cluster.

### Step 1: Install MetalLB

1. **Create the MetalLB Namespace** and install MetalLB components:

```bash
kubectl apply -f https://raw.githubusercontent.com/metallb/metallb/v0.14.8/config/manifests/metallb-native.yaml

```

### Step 2: Configure MetalLB to Use the Single Public IP

1. **Create a MetalLB IP Address Pool** specifically for `212.2.240.141`:

```bash
kubectl create -f - <<EOF
apiVersion: metallb.io/v1beta1
kind: IPAddressPool
metadata:
  name: single-ip-pool
  namespace: metallb-system
spec:
  addresses:
  - 212.2.240.141/32
EOF

```

- This configuration specifies that only the single IP `212.2.240.141` will be available for MetalLB to assign to services.
    
- **Create an L2 Advertisement** in MetalLB to make this IP address available:

```bash
kubectl create -f - <<EOF
apiVersion: metallb.io/v1beta1
kind: L2Advertisement
metadata:
  name: advert
  namespace: metallb-system
EOF

```


### Step 3: Update the NGINX Ingress Controller to Use MetalLB’s Assigned IP

1. **Edit the NGINX Ingress Controller Service** to specify that it should use the `LoadBalancer` type and explicitly request the public IP (`212.2.240.141`). Assuming your NGINX Ingress Controller is in the `ingress-nginx` namespace and named `ingress-nginx-controller`, you can edit it like this:

```bash
kubectl -n ingress-nginx edit svc ingress-nginx-controller

```

2. Update the service type and load balancer IP to look like the following:

```yaml
spec:
  type: LoadBalancer
  loadBalancerIP: 212.2.240.141

```

3. **Save and Exit** the editor. Kubernetes will update the NGINX ingress service with the specified IP through MetalLB.

### Step 4: Verify the Configuration

1. **Check the NGINX Ingress Service** to ensure it has the correct external IP:

```bash
kubectl get svc -n ingress-nginx ingress-nginx-controller

```

You should see `212.2.247.233` listed as the `EXTERNAL-IP`.

2. **Test the Ingress**: Set up a test ingress resource or point a domain/subdomain to `212.2.247.233` to verify that the ingress controller is correctly handling traffic.

### Optional: Create a Sample Ingress Resource

Here’s a sample ingress YAML to verify that traffic reaches your services via the NGINX ingress controller:

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: test-ingress
  namespace: gitlab-runner
  annotations:
    nginx.ingress.kubernetes.io/rewrite-target: /
spec:
  ingressClassName: nginx
  rules:
  - host: k8sonfire.com 
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: nginx-secure
            port:
              number: 80

```

Apply this ingress with:
```bash
kubectl apply -f test-ingress.yaml

```

Now, accessing `http://212.2.240.141` or `http://example.com` should route traffic through the NGINX ingress controller to your service. This configuration is ideal for testing and learning about ingress in Kubernetes using MetalLB and a single IP setup. Let me know if you have any questions or encounter issues!

### (OPTIONAL) Recreate the admission secret
Recreate the necessary `ingress-nginx-admission` secret if it was accidentally deleted. This is often handled automatically when deploying the ingress controller, but you can generate it manually if needed.

```bash
# check if it's there
kubectl get secret ingress-nginx-admission -n ingress-nginx

```

```bash
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/cloud/deploy.yaml

```



---

Since the IP `212.2.240.141` is already assigned to a Civo instance in your setup, you’ll need to ensure that traffic reaching this IP on that instance is properly routed to your Kubernetes cluster (and specifically to the MetalLB-managed services).

Here’s a step-by-step approach:

### 1. Set Up Port Forwarding on the Civo Instance

If the Civo instance with the public IP (`212.2.240.141`) can route traffic internally to your Kubernetes nodes, set up port forwarding on this instance to forward incoming HTTP (port 80) and HTTPS (port 443) traffic to the node(s) in your Kubernetes cluster. Here’s how:

1. **Log into the Civo Instance** (the one with the public IP).

2. **Enable IP Forwarding** on the instance:

   ```bash
   sudo sysctl -w net.ipv4.ip_forward=1
   ```

3. **Set Up Port Forwarding Rules** with `iptables` to redirect incoming traffic to the MetalLB-assigned IP within the Kubernetes cluster. You’ll need the internal IP of the Kubernetes node where MetalLB is running (usually the control plane or worker nodes). Here’s an example assuming MetalLB IP range is internal:
```bash
sudo iptables -t nat -A PREROUTING -p tcp --dport 80 -j DNAT --to-destination 10.1.0.3:80

sudo iptables -t nat -A PREROUTING -p tcp --dport 443 -j DNAT --to-destination 10.1.0.3:443

sudo iptables -t nat -A POSTROUTING -j MASQUERADE
```

Replace `<internal_cluster_ip>` with the internal IP of the node that MetalLB uses. This setup will forward HTTP and HTTPS traffic arriving on `212.2.247.233` to the internal IP where MetalLB expects it.

### 2. Configure Firewall Rules on Civo

Ensure that any firewall rules for your Civo instance allow incoming traffic on ports 80 and 443. This setting enables traffic on these ports to reach the instance so that it can be forwarded to the cluster.

### 3. Verify Routing to MetalLB

Once port forwarding and firewall rules are configured, verify that traffic is reaching your ingress controller:

1. Check your NGINX ingress logs in Kubernetes to confirm that it is receiving traffic:

   ```bash
   kubectl logs -n ingress-nginx -l app.kubernetes.io/name=ingress-nginx
   ```

2. Access `http://212.2.247.233` in a browser or use `curl` to test. If the ingress is set up correctly, you should be routed through MetalLB to the NGINX ingress controller and finally to the services exposed in your cluster.

### 4. Optional: Add Persistency to `iptables` Rules

To ensure that the `iptables` forwarding rules persist after a reboot, you can install `iptables-persistent`:

```bash
sudo apt install iptables-persistent
```

Then, save the rules:

```bash
sudo netfilter-persistent save
```

This configuration will let traffic on `212.2.240.141` reach your Kubernetes ingress setup managed by MetalLB, provided the instance is properly routing traffic to your cluster nodes. Let me know if you encounter any issues or need further guidance on this setup!


---

## Why both MetalLB and NGINX ingress controller are needed

Having both **MetalLB** and an **NGINX ingress controller** in your cluster is actually a common and effective setup for handling external traffic in bare-metal or non-cloud Kubernetes environments. Here’s how they work together and why they are both typically needed, along with some scenarios where they could cause issues.

### Why You Need Both MetalLB and NGINX Ingress Controller

1. **MetalLB for Load Balancing and External IPs**:
   - MetalLB provides load balancer functionality by assigning external IP addresses to services in environments that lack a native cloud load balancer.
   - When you configure the NGINX ingress controller as a `LoadBalancer` service, MetalLB assigns it an external IP, making it reachable from outside the cluster.
   - Without MetalLB, there would be no straightforward way to assign a stable, routable external IP to the NGINX ingress controller in environments like bare-metal or non-cloud setups.

2. **NGINX Ingress Controller for HTTP/HTTPS Traffic Routing**:
   - The NGINX ingress controller is responsible for routing HTTP and HTTPS traffic to various services within your cluster based on rules defined in ingress resources.
   - It handles URL path-based routing, host-based routing, SSL termination, and other HTTP-specific features that MetalLB alone does not manage.
   - Without an ingress controller, you would need to expose each service individually with a separate external IP or `NodePort`, which is inefficient for managing multiple services.

### Common Issues and How to Avoid Them

While MetalLB and the NGINX ingress controller usually work well together, certain configurations can lead to issues:

1. **IP Address Conflicts**:
   - Ensure MetalLB has a unique range of IPs for load balancing that doesn’t overlap with the IPs of your nodes or other network devices.
   - Avoid using a node’s public IP as part of MetalLB’s IP pool, as this can cause networking conflicts.

2. **Configuration Conflicts**:
   - Both MetalLB and the ingress controller rely on correct configuration of services, networking, and firewall rules.
   - For instance, if the ingress controller is configured incorrectly (e.g., `NodePort` instead of `LoadBalancer` with MetalLB), it may not receive an external IP, making it inaccessible.

3. **Network Policies and Firewalls**:
   - Check that firewall rules allow traffic on the ports used by MetalLB and the ingress controller (typically ports 80 and 443 for HTTP/HTTPS).
   - Ensure any network policies applied to the ingress controller namespace allow incoming connections.

4. **Strict ARP Mode with IPVS Mode (if applicable)**:
   - If `kube-proxy` is set to IPVS mode, make sure strict ARP mode is enabled in the MetalLB configuration. Without it, you might experience connectivity issues.

### Scenarios Where You Might Not Need MetalLB or NGINX Ingress

- **Cloud Environments with Built-in Load Balancers**: In cloud environments like AWS, GCP, or Azure, native load balancers can assign external IPs to `LoadBalancer` services, so you might not need MetalLB.
- **Minimalist Setups with NodePort**: For a very basic setup, where you only need minimal external access, you could use `NodePort` services with the node’s public IP. However, this approach lacks routing flexibility and is not recommended for production.

### Summary

In most cases, using MetalLB with an NGINX ingress controller is the recommended setup for non-cloud environments. They complement each other by providing load balancing, external IPs, and HTTP routing in a way that’s flexible and scalable. 

If configured correctly, they should work seamlessly without causing conflicts. However, ensure MetalLB’s IP range does not overlap with your cluster’s node IPs, and check network policies and firewall rules to avoid connectivity issues.