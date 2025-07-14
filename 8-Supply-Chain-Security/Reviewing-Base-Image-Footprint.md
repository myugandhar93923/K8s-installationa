# Reviewing Base Image Footprint

Reviewing the **base image footprint** refers to analyzing and evaluating the foundational image used to build containerized applications. The "footprint" refers to the size, content, and components of the base image, as these directly affect the image's security, performance, and overall suitability for your application.

Reviewing the base image footprint is a crucial step in securing your Kubernetes cluster's supply chain. Here are best practices to ensure a secure and minimal base image footprint:



---

### 1. **Use Minimal Base Images**

- **Choose Lightweight Images**: Use minimal images like `distroless`, `alpine`, or `Wolfi` for your containers to reduce attack surface.
- **Evaluate Image Sources**: Avoid large, generic images like `ubuntu` or `debian` unless necessary.
- **Understand Variants**: If using images like `Wolfi`, know the difference between `latest` (optimized for production) and `latest-dev` (includes debugging tools).

### 2. **Scan Base Images**

- Use tools such as:
    - **Trivy**: Scans container images for vulnerabilities.
    - **Grype**: Detects vulnerabilities in container images and repositories.
    - **Clair**: Monitors vulnerabilities in container images.
- Automate scanning in your CI/CD pipeline to catch issues early.

### 3. **Inspect Layers**

- Use `docker history <image>` to view and analyze each layer of an image to identify unnecessary packages or misconfigurations.
- Optimize Dockerfiles to remove unnecessary dependencies.

### 4. **Adopt Policy Enforcement**

- Use tools like:
    - **OPA Gatekeeper**: Enforce policies for image usage, such as only allowing images from trusted registries.
    - **Kyverno**: Automate policies like restricting unapproved base images.

### 5. **Pin Image Tags**

- Avoid using `latest` tags; always pin specific versions of images to ensure reproducibility.
- Check for updated, secure versions regularly.

### 6. **Build Custom Base Images**

- Create custom base images tailored to your needs. This ensures you include only the libraries and tools necessary for your application.
- Use tools like **Dockerfile Linter** to ensure your Dockerfile follows best practices.

### 7. **Use Image Signing and Verification**

- Use tools like **Cosign** to sign your images.
- Integrate signature verification in your Kubernetes admission controllers using tools like **Conftest** or **Kyverno**.

### 8. **Run Images as Non-Root**

- Modify the security context in Kubernetes to ensure containers run as non-root:
    
    ```yaml
    securityContext:
      runAsNonRoot: true
      runAsUser: 1000
    ```
    

### 9. **Leverage SBOMs (Software Bill of Materials)**

- Generate SBOMs for your base images using tools like:
    - **Syft**: Creates an SBOM for container images.
    - **tern**: Analyzes the contents and builds an SBOM.
- Use SBOMs to track software dependencies and identify vulnerabilities.

### 10. **Monitor and Rotate Images**

- Regularly update and rotate container images to address vulnerabilities and ensure you’re running the latest secure versions.

---

### Tools for Automation:

- **Kaniko or BuildKit**: Securely build container images without exposing Docker Daemon.
- **Image Policy Webhook**: Enforce image policies dynamically at the Kubernetes API level.

### Summary:

By proactively reviewing and optimizing base images, scanning for vulnerabilities, and enforcing strict policies, you can significantly enhance supply chain security for your Kubernetes cluster. Consider integrating these practices into your CI/CD pipeline for continuous monitoring and enforcement.


## Install Dive

```bash
# dive needs the docker client
sudo snap install docker

sudo snap install dive

sudo snap connect dive:docker-executables docker:docker-executables

sudo snap connect dive:docker-daemon docker:docker-daemon

sudo docker pull nginx

sudo dive nginx:latest

sudo crictl images

sudo dive gitlabregistry999.sytes.net/root/first-k8s-pipeline:v3



```


---



To inspect the layers of a container image and analyze its contents, you can use the following tools:

---

### **1. Dive**

- **Description**: A popular tool to analyze and explore container image layers interactively.
- **Key Features**:
    - Shows file changes across layers.
    - Helps identify unnecessary files and inefficiencies.
    - Provides layer-wise size breakdown.
- **Installation**: Available via package managers like Homebrew or direct downloads.
- **Usage**:
    
    ```bash
    dive <image>
    ```
    

---

### **2. Skopeo**

- **Description**: A tool for working with container images and registries.
- **Key Features**:
    - Inspects image manifests without pulling the image locally.
    - Provides information about image layers, size, and digest.
- **Installation**: Available via system package managers or binaries.
- **Usage**:
    
    ```bash
    skopeo inspect docker://<image>
    ```
    

---

### **3. Podman**

- **Description**: A container engine that can also inspect image layers.
- **Key Features**:
    - Works without requiring a Docker daemon.
    - Provides layer metadata and file listings.
- **Usage**:
    
    ```bash
    podman image inspect <image>
    ```
    

---

### **4. Crane (by Google’s Distroless)**

- **Description**: A CLI tool for interacting with remote container registries.
- **Key Features**:
    - Lists layers of an image.
    - Outputs raw metadata for each layer.
- **Installation**: Install via Go or binaries.
- **Usage**:
    
    ```bash
    crane manifest <image>
    ```
    

---

### **5. Container-diff**

- **Description**: A Google-developed tool for comparing container images.
- **Key Features**:
    - Compares image layers.
    - Highlights changes in file system or package contents between layers.
- **Installation**: Available via GitHub releases.
- **Usage**:
    
    ```bash
    container-diff analyze --type=layer <image>
    ```
    

---

### **6. Trivy**

- **Description**: A vulnerability scanner that also provides insights into image layers.
- **Key Features**:
    - Lists dependencies and vulnerabilities layer by layer.
    - Integrates with CI/CD pipelines.
- **Usage**:
    
    ```bash
    trivy image --list-all-pkgs <image>
    ```
    

---

### **7. OCI Image Tools**

- **Description**: Tools for working with OCI-compliant images, maintained by the Open Container Initiative.
- **Key Features**:
    - Provides low-level inspection of OCI image layers.
    - Useful for analyzing image manifests and configuration.
- **Usage**:
    
    ```bash
    oci-image-tool validate <image.tar>
    ```
    

---

### **8. Buildah**

- **Description**: A tool for building and managing container images.
- **Key Features**:
    - Inspects images and outputs layer metadata.
    - Provides fine-grained control over image construction and layers.
- **Usage**:
    
    ```bash
    buildah inspect <image>
    ```
    

---

### **9. RegClient**

- **Description**: A lightweight CLI for interacting with container registries.
- **Key Features**:
    - Fetches and displays manifest and layer details.
    - Works without pulling the image locally.
- **Usage**:
    
    ```bash
    regctl manifest get <image>
    ```
    

---

### **10. Docker CLI**

- **Description**: Docker's built-in tooling for image management.
- **Key Features**:
    - Displays image history, showing each layer.
    - Allows manual inspection of layers.
- **Usage**:
    
    ```bash
    docker history <image>
    docker inspect <image>
    ```
    

---

### **Comparative Table**

|**Tool**|**Interactive Analysis**|**Registry Support**|**Vulnerability Scanning**|**Layer Details**|
|---|---|---|---|---|
|Dive|✅|❌|❌|✅|
|Skopeo|❌|✅|❌|✅|
|Podman|❌|✅|❌|✅|
|Crane|❌|✅|❌|✅|
|Container-diff|❌|❌|❌|✅|
|Trivy|❌|✅|✅|✅|
|OCI Image Tools|❌|❌|❌|✅|
|Buildah|❌|❌|❌|✅|
|RegClient|❌|✅|❌|✅|
|Docker CLI|❌|❌|❌|✅|

---

These tools collectively provide comprehensive methods to inspect, analyze, and secure the layers of your container images. Depending on your needs (e.g., interactive analysis, registry integration, vulnerability scanning), you can choose the right combination.