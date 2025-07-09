# Deploying Secure Container Images in Kubernetes


### pipeline file should look like this
```yaml

default:
  tags:
    - kubernetes

include:
  - template: Jobs/Container-Scanning.gitlab-ci.yml

variables:
  CI_REGISTRY: "gitlabregistry999.sytes.net"
  CI_REGISTRY_IMAGE: "$CI_REGISTRY/$CI_PROJECT_PATH"
  CUSTOM_TAG: "$CI_COMMIT_REF_NAME-$CI_PIPELINE_ID"
  CS_IMAGE: "$CI_REGISTRY_IMAGE:$CUSTOM_TAG"

build-image:
  stage: build
  image: gcr.io/kaniko-project/executor:debug
  script:
    - mkdir -p /kaniko/.docker
    - echo "{\"auths\":{\"$CI_REGISTRY\":{\"username\":\"gitlab-ci-token\",\"password\":\"$CI_JOB_TOKEN\"}}}" > /kaniko/.docker/config.json
    - /kaniko/executor --cache=true --cache-repo $CI_REGISTRY_IMAGE --context $CI_PROJECT_DIR --dockerfile $CI_PROJECT_DIR/Dockerfile --destination $CI_REGISTRY_IMAGE:$CUSTOM_TAG

deploy_job:
  stage: deploy
  image:
    name: bitnami/kubectl:latest
  before_script:
    - kubectl config get-contexts
    - kubectl config use-context root/first-k8s-pipeline:k8s-agent
  script:
    - sed -i "s|IMAGE_PLACEHOLDER|$CS_IMAGE|g" manifests/deploy.yaml
    - kubectl apply -f manifests/deploy.yaml

```


### default.conf should look like this

This configuration sets up a basic NGINX server that:
- Listens on port 8080.
- Serves static files from /usr/share/nginx/html.
- Handles the root path / by serving index.html or index.htm as the default file.
- Defines a custom error page (50x.html) for certain server errors.
- Serves /50x.html from the same directory as other files, so it can be used when errors occur.

```conf
server {
    listen 8080;
    listen [::]:8080;
    server_name localhost;
    location / {
        root /usr/share/nginx/html;
        index index.html index.htm;
    }
    error_page 500 502 503 504 /50x.html;
    location = /50x.html {
        root /usr/share/nginx/html;
    }
}
```

### Dockerfile should look like this

This Dockerfile produces an NGINX container image that:
- Runs as a non-root user: By inheriting from the `nginxinc/nginx-unprivileged` image, which is pre-configured for secure, unprivileged operation.
- Uses a custom NGINX configuration: The default.conf file replaces the default server configuration to suit specific application needs, such as serving static files or defining custom error pages.
- Exposes port 8080: This aligns with the image’s unprivileged setup, where port 8080 is typically used instead of port 80, to avoid root permissions.

```Dockerfile
FROM nginxinc/nginx-unprivileged:stable-alpine
# Copy custom configuration files
COPY default.conf /etc/nginx/conf.d/default.conf
# Expose port 8080 (default for this image)
EXPOSE 8080
```

**difference between `nginxinc/nginx-unprivileged` and `nginx:alpine`:** the `nginxinc/nginx-unprivileged` image is specifically configured to run as a non-root user, designed for environments where running applications as root is undesirable or restricted. Also, it's pre-configured to listen on port 8080, avoiding the need for root access (port 80 is a privileged port). 

### deployment should look like this
The securityContext defines the security settings for the container to enhance security by restricting permissions and privileges.

- Runs NGINX on Port 8080: Avoids the need for privileged ports by using 8080, in line with non-root configurations.
- Configured for Non-Root Operation: The securityContext forces the container to run as user 100 and group 100, rather than as root.
- Privilege Escalation Prevention: Setting allowPrivilegeEscalation: false prevents any attempt to gain higher privileges within the container, making it more resilient to privilege escalation attacks.
```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  creationTimestamp: null
  labels:
    app: nginx
  name: nginx-secure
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

### how to get the UID
```bash
# ssh to gitlab server

# copy over dockerfile

# copy over default.conf

# build the image
docker build -t temp:v1 .

# run a temp container and get the UID
docker run --rm --entrypoint "" temp:v1 id -u nginxuser


```




