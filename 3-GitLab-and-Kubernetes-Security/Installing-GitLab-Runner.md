# Installing GitLab Runner
- Docker Runner docs: https://docs.gitlab.com/runner/install/docker.html
- Kubernetes Runner Docs: https://docs.gitlab.com/runner/install/kubernetes.html


## Diff btwn Runner and Executor

- Runner is a Machine used for CI/CD pipeline jobs in GitLab (e.g. Linux, Windows, MacOS, etc.)
- Runners can be shared across pipelines
- Executors exist on the Runners to execute the commands
- Shell, Docker, Kubernetes, SSH, etc.
- RUNNERS SHOULD BE EPHEMERAL
- **DOCKER**: Runs jobs inside Docker containers. This allows for isolated environments where each job can run in a clean state, using different Docker images.
- **KUBERNETES**: Runs jobs inside a Kubernetes pod. We can run many jobs in parallel, and it simulates testing in our Kubernetes cluster.

## Get Token from GitLab UI

In the lower left ADMIN 

**CI/CD > Runners > New Instance Runner**

TAG: `kubernetes`

 
## Install Helm:
```bash
# Install helm pre-requisite on Linux

wget https://get.helm.sh/helm-v3.15.3-linux-amd64.tar.gz

tar -xvf helm-v3.15.3-linux-amd64.tar.gz

sudo mv linux-amd64/helm /usr/local/bin/helm

```


## add the gitlab helm chart

```bash
# add helm repo
helm repo add gitlab https://charts.gitlab.io

# update repos
helm repo update
```


## create `gitlab-runner` namesapce

```bash
# create ns
k create ns gitlab-runner

```



## Install runner via helm

```bash



################### EXAMPLE RUNNER REGISTER ######################
gitlab-runner register  
  --url http://212.2.240.37  
  --token glrt-jszCukmNemkZs-AaGLhy

gitlab-runner register  
  --url https://mygitlabserver999.sytes.net  
  --token glrt-S-7bBSQdj3Pn6JBDFkgh
################### EXAMPLE RUNNER REGISTER ######################

# install helm chart
helm install -n gitlab-runner gitlab-runner gitlab/gitlab-runner \
--set gitlabUrl=https://mygitlabserver999.sytes.net \
--set runnerRegistrationToken=glrt-S-7bBSQdj3Pn6JBDFkgh \
--set runners.privileged=true \
--set rbac.create=true \
--set serviceAccount.create=true

# Sets the runners.privileged value to true, which is necessary if the Runner needs to run Docker-in-Docker (DinD) jobs or other jobs that require privileged access.

# OPTIONAL: add additional values to the helm chart after helm install
helm upgrade -n gitlab-runner gitlab-runner gitlab/gitlab-runner \
--set serviceAccount.create=true \
--set gitlabUrl=https://mygitlabserver999.sytes.net \
--set runnerRegistrationToken=glrt-S-7bBSQdj3Pn6JBDFkgh \
--set runners.privileged=true \
--set rbac.create=true \
-f values.yaml

# verify install
k -n gitlab-runner get po -o wide

# check runner pod logs
k -n gitlab-runner logs <pod-name>



###################################

# OPTIONAL - if using the above values.yaml 
helm install --namespace gitlab-runner gitlab-runner -f values.yaml gitlab/gitlab-runner

```



## uninstall the runner

```bash
helm uninstall -n gitlab-runner gitlab-runner

k delete ns gitlab-runner
```



---


## Installing Docker Runner
### Requirements:
Before you register a runner:
- Install [GitLab Runner](https://docs.gitlab.com/runner/install/index.html) on a server separate to where GitLab is installed.
- For runner registration with Docker, install [GitLab Runner in a Docker container](https://docs.gitlab.com/runner/install/docker.html).



```bash

docker run -d --name gitlab-runner --restart always \
  -v /srv/gitlab-runner/config:/etc/gitlab-runner \
  -v /var/run/docker.sock:/var/run/docker.sock \
  gitlab/gitlab-runner:latest

```

## Install register
- [Installing the docker container to register a new runner](https://docs.gitlab.com/runner/register/index.html)

```bash



# OPTION 1: non interactive - set token
export RUNNER_TOKEN="glrt-xDX3EyMswGHT8JkeUVn5"
export GITLAB_URL="http://212.2.240.37/"

# OPTION 1: non interactive way of starting the register container
docker run --rm -v /srv/gitlab-runner/config:/etc/gitlab-runner gitlab/gitlab-runner register \
--non-interactive \
--url $GITLAB_URL \
--token $RUNNER_TOKEN \
--executor "docker" \
--docker-image alpine:latest \
--description "docker-register"

# OPTION 2: INTERACTIVE WAY OF STARTING REGISTER CONTAINER
# run the register container
docker run --rm -it -v /srv/gitlab-runner/config:/etc/gitlab-runner gitlab/gitlab-runner register

# OPTION 2: Actually register the runner with the register command
docker exec -it gitlab-runner gitlab-runner register

```

---

## **[OPTIONAL]** create `values.yaml` file to use with `helm install`



- [helm values file for gitlab helm chart](https://gitlab.com/gitlab-org/charts/gitlab-runner/blob/main/values.yaml)


create `values.yaml` file for helm:
```yaml
# values.yaml

gitlabUrl: "http://212.2.240.37/"

runnerToken: "your-registration-token-here"

rbac:
  create: true
  clusterWideAccess: false
  serviceAccountName: "gitlab-runner"


runners:
  resources:
    requests:
      memory: "512Mi"
      cpu: "0.5"
    limits:
      memory: "1Gi"
      cpu: "1"


helm upgrade --namespace gitlab-runner -f values.yaml gitlab-runner gitlab/gitlab-runner



```