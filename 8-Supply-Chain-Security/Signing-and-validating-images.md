# Signing and Validating Images



Signing and validating container images can significantly enhance the security and integrity of your software delivery pipeline. Here's a step-by-step guide on how to sign and validate container images in your GitLab registry to ensure they are secure and bug-free:


https://blog.sigstore.dev/cosign-signed-container-images-c1016862618/


---
```bash
# login with docker login gitlabregistry999.sytes.net
glpat-aoaMzVbDzWZ_DLwPZUvv


```
### **1. Set Up Container Image Signing**

#### **Use cosign for Signing Images**

[cosign](https://github.com/sigstore/cosign) is a tool by Sigstore for signing and verifying container images.

1. **Install cosign**:
```bash
curl -LO https://github.com/sigstore/cosign/releases/latest/download/cosign-linux-amd64
chmod +x cosign-linux-amd64
sudo mv cosign-linux-amd64 /usr/local/bin/cosign
```
2. **Generate an unencrypted Key Pair**:
```bash

COSIGN_PASSWORD="" cosign generate-key-pair

cat cosign.key


# base64 cosign.key > cosign.key.b64

# cat cosign.key.b64 "<key>" | tr -d "\n"



```

This generates `cosign.key` and `cosign.pub`. Keep the private key (`cosign.key`) secure.

3. Add the `$COSIGN_PRIVATE_KEY` and `$COSIGN_PASSPHRASE` to your CI/CD variables
- In the left sidebar, click on **"Settings"**.
- From the dropdown menu, select **"CI/CD"**.
- Scroll down to the **"Variables"** section and click **"Expand"**.
- Click the **"Add Variable"** button.
- Fill in the following fields:
    - **Key**: Enter `COSIGN_PRIVATE_KEY`.
    - **Value**: Paste the contents of your `cosign.key` file.
    - **Type**: Leave it as **Variable**.
    - **Environment Scope**: Leave it as `*` (default) unless you want to limit the variable to a specific environment.
    - **Protect**: Check this box if the variable should only be available to protected branches or tags.
    - **Masked**: Check this box to prevent the variable's value from being exposed in logs.
- Click **"Add Variable"** to save.

5. Add the signing to the gitlab pipeline
```yaml
sign-image:
  stage: build
  image: bitnami/cosign:latest
  script:
    - echo "$COSIGN_PRIVATE_KEY" > cosign.key
    - export COSIGN_PASSWORD="$COSIGN_PASSPHRASE"
    - echo "{\"auths\":{\"$CI_REGISTRY\":{\"username\":\"gitlab-ci-token\",\"password\":\"$CI_JOB_TOKEN\"}}}" > ~/.docker/config.json
    - cosign sign --key cosign.key --yes $CS_IMAGE
  needs:
    - build-image

sign-image:
  stage: build
  image: bitnami/cosign:latest
  script:
    - echo "$COSIGN_PRIVATE_KEY" > cosign.key
    - echo "{\"auths\":{\"$CI_REGISTRY\":{\"username\":\"gitlab-ci-token\",\"password\":\"$CI_JOB_TOKEN\"}}}" > ~/.docker/config.json
    - cosign sign --key cosign.key --yes $CS_IMAGE
  needs:
    - build-image
```



---

### **5. Enforce Policies with Admission Controllers**

1. **Use OPA Gatekeeper or Kyverno**: Implement Kubernetes admission controllers to enforce image validation policies:
    
    - Only allow signed images.
    - Block images with critical vulnerabilities.
2. **Example Policy (OPA Gatekeeper)**:
    
    ```yaml
    apiVersion: constraints.gatekeeper.sh/v1beta1
    kind: K8sRequiredLabels
    metadata:
      name: require-signed-images
    spec:
      match:
        kinds:
          - apiGroups: ["apps"]
            kinds: ["Deployments"]
      parameters:
        labels: ["cosign.sigstore.dev"]
    ```
    

---

### Summary

1. **Sign Images**: Use `cosign` to sign images after building them.
2. **Verify Signatures**: Validate signatures in CI/CD pipelines and before deployment.
3. **Scan for Vulnerabilities**: Integrate Trivy or similar tools into CI/CD pipelines.
4. **Enforce Policies**: Use admission controllers to ensure only secure, validated images are deployed.

These steps help protect your Kubernetes clusters by ensuring container images are free of known vulnerabilities and have been signed for integrity verification.