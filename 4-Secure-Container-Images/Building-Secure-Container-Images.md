# Best Practices for Building Secure Container Images

```Dockerfile
# STAGE 1: Build the go binary
FROM golang:1.20-alpine AS builder
WORKDIR /app
COPY main.go .
RUN CGO_ENABLED=0 GOOS=linux go build -a -installsuffix cgo -o app .

# STAGE 2: Create the final minimal image
FROM scratch
COPY --from=builder /app/app /app
EXPOSE 8080
ENTRYPOINT ["/app"]

```

To address vulnerabilities the NSA recommends using not just CVE and NVD but also other vulnerability databases such as OSV as well as vulnerability intelligence sources such as the CISA [Known Exploited Vulnerability (KEV)](https://www.cisa.gov/known-exploited-vulnerabilities-catalog) catalog and [Exploit Prediction Scoring System (EPSS)](https://www.first.org/epss/). This provides insight into not just vulnerability base scoring and severity but known or likely exploitation as well. ([View Highlight](https://read.readwise.io/read/01hm6whpqtb2p9mtp3j9qhvpkb))

- https://kubernetes.io/docs/reference/issues-security/official-cve-feed/
- https://www.cve.org/CVERecord?id=CVE-2024-7646
- https://security.snyk.io/vuln/linux?search=debian



- [GitLab pre-defined variables - GitLab docs](https://docs.gitlab.com/ee/ci/variables/predefined_variables.html)




# Container Image Best Practices
- Use minimal base images - avoid using a full operating system, as it increases the attack surface
- Keep images small - reduce the attack surface
- Principle of least privilege - limit the damage one could do if the container is compromised
- Use Multi-stage builds - separate build envioronment from runtime environment
- Limit attack surface - Avoid installing unnecessary packages or libraries, including shell. (Use scratch)
- Digitally sign images - use Notary or Docker Content Trust (DCT) to sign your images, ensuring their integrity
- Read-only filesystems - set the container’s filesystem to read-only
- Update your base images regularly - ensure they include the latest security patches, use official images from trusted sources.
- Restrict networking capabilities - Configure network policies in Kubernetes to limit unneccesary communication between containers
- Use variables wisely - Avoid embedding API keys or secrets in the image itself, use Kubernetes secrets instead.
- Regularly run container-specific security tests like kube-bench to assess the security configuration.


---

```Dockerfile
# By default, the nginx container runs as the root user, which is not secure
FROM nginx:alpine
# Create a non-root user to improve security
RUN addgroup -S nginxgroup && adduser -S nginxuser -G nginxgroup
# Switch to the non-root user
USER nginxuser
# Expose port 8080 instead of 80 to avoid the need for root privileges (port 1024 and below are considered privileged ports - only processes running as the root user can bind to them)
EXPOSE 8080
```

Setting your base image to `scratch` in a Dockerfile is a good practice in certain scenarios, but it's not always recommended for all use cases. Here's a breakdown of when it is and isn't appropriate:

### When to Use the `scratch` Base Image
The `scratch` base image is an **empty** image that contains nothing — no shell, no package manager, no libraries. It’s great for minimizing the attack surface and footprint, but it's only suitable for specific types of applications. 

1. **Use for Minimalist Applications**:
   - **Statically compiled binaries**: If your application is a statically compiled binary (e.g., Go, Rust), using `scratch` can reduce the image size significantly and limit vulnerabilities since there are no extra libraries or utilities.
   - **Security-focused applications**: Since there are no unnecessary components, the attack surface is minimal, making `scratch` ideal for applications where security is critical.

2. **Use for Lightweight Containers**:
   - Containers built from `scratch` are incredibly lightweight, which can improve deployment speed and resource efficiency.

3. **Single-purpose, self-contained applications**:
   - If your application doesn’t need dynamic libraries or a shell (e.g., no Bash, no package manager), `scratch` is a good fit.

### When **Not** to Use the `scratch` Base Image
1. **Complex Applications**:
   - If your application depends on external libraries, shell commands, or needs to access system utilities, `scratch` may not work without significant additional work to manually include the required components.
   
2. **Debugging and Maintenance**:
   - `scratch` doesn't include any debugging tools (like `bash`, `curl`, `ping`, etc.), which can make debugging production issues much harder. For production environments where you might need to troubleshoot, you may want to include minimal tools (for example, by using **Alpine** or **Distroless**).

3. **Dynamically Linked Applications**:
   - Applications that rely on dynamic linking or shared libraries (e.g., many C or Python applications) will not work with `scratch` unless you include all dependencies manually.

### Best Approach
- **Multi-stage builds**: If you need tools during the build phase but want a minimal final image, use multi-stage builds. Start with a more feature-rich image for building (like **Alpine** or **Ubuntu**) and then copy the final binary or necessary artifacts into a `scratch` image. This gives you the best of both worlds: a small, secure runtime image without sacrificing the tools needed for building or debugging.

### Conclusion
Using `scratch` as a base image is highly recommended when you have a simple, statically compiled binary with no dependencies and you want to minimize both the image size and the attack surface. However, for more complex applications or those that need maintenance, debugging, or dynamic libraries, using `scratch` can be too limiting, and other minimal base images (like Alpine or Distroless) may be better options.



---


```yaml
include:
  - template: Jobs/Container-Scanning.gitlab-ci.yml

variables:
  CI_REGISTRY: "gitlabregistry.ddns.net"
  CI_REGISTRY_IMAGE: "$CI_REGISTRY/$CI_PROJECT_PATH"

build-image:
  stage: build
  tags:
    - kubernetes
  image: gcr.io/kaniko-project/executor:debug
  script:
    - # The Kaniko executor expects to find a Docker authentication file at /kaniko/.docker/config.json. This is where Docker registry credentials are stored.
    - mkdir -p /kaniko/.docker
    - # This command creates a Docker config.json file containing authentication information to allow Kaniko to push the built Docker image to your GitLab container registry.
    - echo "{\"auths\":{\"$CI_REGISTRY\":{\"username\":\"gitlab-ci-token\",\"password\":\"$CI_JOB_TOKEN\"}}}" > /kaniko/.docker/config.json
    - # The Kaniko executor builds a Docker image based on the specified Dockerfile and build context
    - # enable caching for the build process so when Kaniko builds the image, it caches the layers of the Docker image, so IF the same layers are used in future builds, they can be pulled from the cache instead of being rebuilt
    - # cache repo - where the cache should be stored. The value of $CI_REGISTRY_IMAGE is a predefined GitLab CI/CD variable that points to the container registry for your current project.
    - # Build context is the directory containing the files for the Docker build process. $CI_PROJECT_DIR is a predefined GitLab CI/CD variable that points to the root directory of your GitLab project.
    - # where is the dockerfile, and where should the image be pushed.
    - /kaniko/executor --cache=true --cache-repo $CI_REGISTRY_IMAGE --context $CI_PROJECT_DIR --dockerfile $CI_PROJECT_DIR/Dockerfile --destination $CI_REGISTRY_IMAGE:$CI_COMMIT_REF_NAME
  variables:
    CI_REGISTRY: "gitlabregistry.ddns.net"
    CI_REGISTRY_IMAGE: "$CI_REGISTRY/$CI_PROJECT_PATH"
```



---

Using **privileged mode** for GitLab Runners, particularly in a Kubernetes environment, introduces several security risks because it gives the container running the job elevated permissions that allow it to interact with the host system's resources in ways that could potentially be exploited.

### Key Security Risks of Using Privileged Mode for GitLab Runners:

#### 1. **Access to Host Filesystem and Kernel**
- **Full Access to the Host Kernel**: When running a container in privileged mode, it has almost the same level of access as the host system. This includes access to the host's kernel, devices, and filesystem.
- **Potential Kernel Exploits**: If there are vulnerabilities in the Linux kernel, a container running in privileged mode could potentially exploit those vulnerabilities to gain control of the entire host system.

#### 2. **Escaping the Container**
- **Container Escape**: Privileged containers can bypass some of the isolation mechanisms provided by the container runtime. This increases the risk of an attacker or a misconfigured job escaping the container and gaining access to the underlying host system.
  - This could lead to the modification of host-level settings, access to sensitive files, or control over other containers running on the same host.
  
#### 3. **Access to Sensitive Host Resources**
- **Access to Devices**: Privileged containers have access to the host’s devices, including hardware devices such as network interfaces, block devices (e.g., disks), and even GPUs.
  - This means a malicious container could potentially sniff network traffic, manipulate storage devices, or even disrupt other services on the host.
  
#### 4. **Lack of Namespace Isolation**
- **Disabling Namespace Isolation**: Privileged mode disables key features of Linux namespaces, which provide isolation for processes, network interfaces, and filesystems. Without proper isolation, processes inside the container could affect processes running on the host or other containers.
  
#### 5. **Unrestricted Access to Capabilities**
- **All Linux Capabilities**: In privileged mode, the container is granted all Linux capabilities, which gives it permission to perform almost any operation on the host (such as changing network settings, mounting filesystems, etc.).
  - Typically, containers run with a limited set of capabilities to restrict their permissions, but privileged mode removes these safeguards.

#### 6. **Increased Attack Surface**
- **Broader Attack Surface**: Privileged mode effectively breaks the security boundary between the container and the host, exposing more of the system to potential attacks. An attacker who gains access to a privileged container could:
  - Install malicious software.
  - Modify critical system settings.
  - Use the runner to launch attacks on other containers, the host, or external systems.

#### 7. **Increased Potential for Data Leakage**
- **Access to Host Filesystem and Secrets**: Privileged containers can mount the host filesystem or access sensitive information that is stored outside the container (such as `/proc` or `/sys` filesystems). This means secrets, configuration files, and other sensitive data can potentially be read or modified by the container.

### Risks Specific to Kubernetes:

#### 1. **Access to Kubernetes Node Resources**
In Kubernetes, if a runner pod is privileged, it can access not only the host system but also Kubernetes-specific resources such as:
- **Kubelet API**: The privileged container could potentially interact with the Kubelet API, which manages container lifecycles in the node. This could allow the container to create or delete other pods, read secrets, or escalate privileges within the cluster.
  
#### 2. **Cluster Compromise**
A compromised privileged GitLab Runner could potentially lead to:
- **Full Cluster Takeover**: Since Kubernetes shares resources between pods and containers, a privileged pod could access sensitive information about the cluster and other workloads.
- **Data Breaches**: Sensitive data from other applications running in the cluster could be exposed.
  
#### 3. **Breaking Pod Security Policies**
If you're using Kubernetes **Pod Security Policies** (PSP), running containers in privileged mode might violate security policies that restrict privileged containers. This could lead to non-compliance with organizational security requirements.

### Best Practices to Avoid Risks:

1. **Avoid Privileged Mode Whenever Possible**:
   - Use non-privileged tools like **Kaniko** or **BuildKit** for building container images. These tools are specifically designed to avoid the need for privileged access.
  
2. **Limit the Scope of Privileged Containers**:
   - If privileged mode is absolutely necessary (e.g., for building Docker images with Docker-in-Docker), limit the usage of these privileged containers to only the jobs that require it.
   - Use **separate runners** for privileged and non-privileged jobs to minimize the impact of a compromise.

3. **Implement Pod Security Policies (PSP)** or **Pod Security Admission (PSA)** in Kubernetes:
   - Enforce policies that restrict the use of privileged containers, prevent access to the host’s network, and block mounting of sensitive filesystems.
   
4. **Use Network Policies**:
   - Apply Kubernetes **NetworkPolicies** to restrict the network access of privileged containers. This can prevent a compromised container from communicating with sensitive internal services.
  
5. **Use Role-Based Access Control (RBAC)**:
   - Implement **RBAC** to restrict what the runner can access. For example, limit the runner’s access to sensitive Kubernetes APIs or secrets.
   
6. **Monitor and Audit Runners**:
   - Use monitoring and logging tools to keep track of what privileged containers are doing. Tools like **Falco** can help detect suspicious activity inside containers.
   - Regularly audit runner configurations and permissions to ensure they are aligned with security best practices.

### Summary of Risks:
- **Host Control**: Privileged mode gives containers almost full control over the host system, which can lead to host compromise or container escapes.
- **Increased Attack Surface**: Containers running in privileged mode have unrestricted access to the host’s kernel, filesystem, and devices, increasing the attack surface.
- **Kubernetes Cluster Risk**: In Kubernetes, privileged containers can access node resources, potentially compromising the entire cluster.
- **Lack of Isolation**: Privileged containers bypass key Linux security mechanisms like namespaces and capabilities, weakening container isolation.

### Conclusion:
Using **privileged mode** for GitLab Runners introduces significant security risks, and it should only be used if absolutely necessary. If you must use privileged mode, take steps to isolate those runners, minimize their permissions, and regularly audit their activity.