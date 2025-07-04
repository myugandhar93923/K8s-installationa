# Orchestrating Containers on Kubernetes

## Kubernetes API

### API Groups
- [Open-API spec](https://github.com/kubernetes/kubernetes/tree/master/api/openapi-spec)
- [Kubernetes API Documentation](https://kubernetes.io/docs/reference/kubernetes-api)

Organize and manage different sets of APIs, as a way to extend the API. Each API group has its own path and versioning allowing for more modular development.

### HTTP Methods

![HTTP methods slide](img/http-methods.png)

### Kubernetes API versions

![API versions diagram slide](img/api-versions.png)

## 😩 What do the versions even mean? 😩

API Versions in Kubernetes
1.	Alpha (alpha)
	•	Purpose: Early testing and feedback.
	•	Stability: Highly unstable and likely to change. Features may be incomplete or experimental.
	•	Use Cases: Suitable for testing in development environments but not recommended for production.
•	Example: v1alpha1
2.	Beta (beta)
	•	Purpose: Feature complete but may still have bugs.
	•	Stability: More stable than alpha, but not guaranteed to be backward-compatible.
	•	Use Cases: Can be used in production environments with caution. Expect possible changes and improvements.
•	Example: v1beta1, v1beta2
3.	Stable (v1)
	•	Purpose: Fully stable and supported version.
	•	Stability: Highly stable and backward-compatible. Guaranteed support for several releases.
	•	Use Cases: Recommended for production use.
	•	Example: v1

In Kubernetes, resources can have multiple versions to indicate their stability and maturity. These versions are part of different API groups. Besides `v1` and `v1beta1`, there are several other versions that resources can have. Here are some common ones:
### Alpha Versions
- **`v1alpha1`**: This version indicates that the resource or API is in the alpha stage. Features in this stage are experimental and may change in incompatible ways. They are not recommended for production use.
### Beta Versions
- **`v1beta2`**, **`v1beta3`**, etc.: These versions indicate that the resource is in the beta stage. The resource is considered stable and feature-complete but may still change. Beta versions are more stable than alpha versions but are not guaranteed to be backward-compatible.
### Stable Versions
- **`v2`**, **`v2alpha1`**, **`v2beta1`**, etc.: These versions indicate the next major stable or beta/alpha versions. These can be used when a resource has significant changes or improvements over the initial stable version (`v1`).
### Examples of Resources and Their Versions
#### `apps` Group
- **Deployment**:
  - `apps/v1`
  - `apps/v1beta2`
  - `apps/v1beta1`
- **StatefulSet**:
  - `apps/v1`
  - `apps/v1beta2`
  - `apps/v1beta1`
- **DaemonSet**:
  - `apps/v1`
  - `apps/v1beta2`
  - `apps/v1beta1`
- **ReplicaSet**:
  - `apps/v1`
  - `apps/v1beta2`
  - `apps/v1beta1`
#### `batch` Group
- **Job**:
  - `batch/v1`
  - `batch/v1beta1`
  - `batch/v2alpha1`
- **CronJob**:
  - `batch/v1`
  - `batch/v1beta1`
  - `batch/v2alpha1`
#### `autoscaling` Group
- **HorizontalPodAutoscaler**:
  - `autoscaling/v1`
  - `autoscaling/v2`
  - `autoscaling/v2beta1`
  - `autoscaling/v2beta2`
#### `networking.k8s.io` Group
- **Ingress**:
  - `networking.k8s.io/v1`
  - `networking.k8s.io/v1beta1`
- **NetworkPolicy**:
  - `networking.k8s.io/v1`
#### `policy` Group
- **PodSecurityPolicy**:
  - `policy/v1beta1`
#### `rbac.authorization.k8s.io` Group
- **Role**:
  - `rbac.authorization.k8s.io/v1`
- **ClusterRole**:
  - `rbac.authorization.k8s.io/v1`
- **RoleBinding**:
  - `rbac.authorization.k8s.io/v1`
- **ClusterRoleBinding**:
  - `rbac.authorization.k8s.io/v1`
#### `storage.k8s.io` Group
- **StorageClass**:
  - `storage.k8s.io/v1`
- **VolumeAttachment**:
  - `storage.k8s.io/v1`
- **CSIDriver**:
  - `storage.k8s.io/v1`
- **CSINode**:
  - `storage.k8s.io/v1`
- **CSIStorageCapacity**:
  - `storage.k8s.io/v1beta1`
#### `apiextensions.k8s.io` Group
- **CustomResourceDefinition (CRD)**:
  - `apiextensions.k8s.io/v1`
  - `apiextensions.k8s.io/v1beta1`
#### `admissionregistration.k8s.io` Group
- **MutatingWebhookConfiguration**:
  - `admissionregistration.k8s.io/v1`
  - `admissionregistration.k8s.io/v1beta1`
- **ValidatingWebhookConfiguration**:
  - `admissionregistration.k8s.io/v1`
  - `admissionregistration.k8s.io/v1beta1`
#### `certificates.k8s.io` Group
- **CertificateSigningRequest**:
  - `certificates.k8s.io/v1`
  - `certificates.k8s.io/v1beta1`
#### `coordination.k8s.io` Group
- **Lease**:
  - `coordination.k8s.io/v1`
  - `coordination.k8s.io/v1beta1`
#### `discovery.k8s.io` Group
- **EndpointSlice**:
  - `discovery.k8s.io/v1`
  - `discovery.k8s.io/v1beta1`
#### `events.k8s.io` Group
- **Event**:
  - `events.k8s.io/v1`
  - `events.k8s.io/v1beta1`
#### `node.k8s.io` Group

- **RuntimeClass**:
  - `node.k8s.io/v1`
  - `node.k8s.io/v1beta1`

#### `scheduling.k8s.io` Group

- **PriorityClass**:
  - `scheduling.k8s.io/v1`
  - `scheduling.k8s.io/v1beta1`
  
  
## Authenticating to the API
- [Everything you should know about certificates and PKI but are too afraid to ask](https://smallstep.com/blog/everything-pki)
- [Authentication in Kubernetes](https://kubernetes.io/docs/reference/access-authn-authz/authentication)
  
### How Client Certificate Authentication Works

Client certificate authentication is a secure method to authenticate users or applications to the Kubernetes API server. This method involves using a client certificate signed by a trusted Certificate Authority (CA) to establish trust between the client and the server. Here's a detailed explanation of how it works and how to set it up:

1. **Certificate Authority (CA)**:
   - A CA is responsible for issuing and signing certificates. In a Kubernetes cluster, a CA is used to sign client certificates to ensure they are trusted by the API server.

2. **Client Certificate**:
   - A client certificate contains the public key of the client and is signed by the CA. It is used along with a private key to authenticate to the API server.

3. **Mutual TLS (mTLS)**:
   - The Kubernetes API server uses mutual TLS to authenticate the client. When a client presents a certificate, the server verifies it against the CA certificate to ensure it is valid and trusted.

### Benefits of Client Certificate Authentication

- **Security**: Certificates provide strong, cryptographic authentication that is difficult to forge.
- **No Passwords**: There are no passwords to manage, reducing the risk of credential theft.
- **Trust**: Certificates signed by a trusted CA establish a chain of trust, ensuring that only authorized clients can connect.

### **Bearer Token Authentication**
Bearer tokens are a simple and widely used method for authenticating API requests. They are typically issued by an authentication service and included in the HTTP headers of API requests.

### **OpenID Connect (OIDC) Authentication**
OIDC is an identity layer on top of the OAuth 2.0 protocol. Kubernetes can integrate with an OIDC-compatible identity provider (such as Google, Okta, or Keycloak) to manage authentication.