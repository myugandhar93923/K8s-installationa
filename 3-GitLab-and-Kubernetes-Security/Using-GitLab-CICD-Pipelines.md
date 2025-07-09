# Using-GitLab-CI/CD-Pipelines-for-Kubernetes

- use nginx image and import it into pipeline
- implement scans
- deploy it to Kubernetes ([k8s agent](https://docs.gitlab.com/ee/user/clusters/agent/index.html))


### SETUP KUBERNETES AGENT

[Register an Agent](https://archives.docs.gitlab.com/16.11/ee/user/clusters/agent/install/index.html)

```
# add this file to the repo register the agent
.gitlab/agents/k8s-agent/config.yaml

# example of what that config.yaml file will look like: https://gitlab.com/gitlab-examples/ops/gitops-demo/k8s-agents/-/blob/main/.gitlab/agents/demo-agent/config.yaml?ref_type=heads

```

1.	Create a New Agent in GitLab:
	- Log in to your GitLab instance.
	- Go to the project where you want to set up the agent.
	- Navigate to **Operate  > Kubernetes clusters.**
	- Click **Connect a Cluster**
	- Enter a name for your agent (e.g., my-cluster-agent) and click Register.
	- GitLab will provide you with a command to run in your Kubernetes cluster to install the agent.


- Configure the agent: https://archives.docs.gitlab.com/16.11/ee/user/clusters/agent/install/index.html#configure-your-agent

```yaml
# config.yaml
ci_access:
  projects:
    - id: "root/first-k8s-pipeline"
# Specify the project ID or path (in the format namespace/project) that will have access to this agent (e.g. root/k8s-test)

```

- Example projects: https://archives.docs.gitlab.com/16.11/ee/user/clusters/agent/install/index.html#example-projects

- Authorize the agent to access multiple projects: https://archives.docs.gitlab.com/16.11/ee/user/clusters/agent/ci_cd_workflow.html#authorize-the-agent-to-access-your-projects

All CI/CD jobs now include a `kubeconfig` file with contexts for every shared agent connection. The `kubeconfig` path is available in the environment variable `$KUBECONFIG`. Choose the context to run `kubectl` commands from your CI/CD scripts. [source](https://archives.docs.gitlab.com/16.11/ee/user/clusters/agent/ci_cd_workflow.html#authorize-the-agent-to-access-your-projects)

add this to the `.gitlab-ci.yaml`:
```yaml
# .gitlab-ci.yml
deploy_job:
  image:
    name: bitnami/kubectl:latest
    entrypoint: ['']
  tags:
    - kubernetes
  script:
    - kubectl config get-contexts
    - kubectl config use-context root/first-k8s-pipeline:k8s-agent
    - kubectl apply -f manifests/

```
[source](https://archives.docs.gitlab.com/16.11/ee/user/clusters/agent/ci_cd_workflow.html#update-your-gitlab-ciyml-file-to-run-kubectl-commands)


```yaml
# new file in manifests/deploy.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: nginx
  labels:
    run: nginx
spec:
  replicas: 1
  selector:
    matchLabels:
      run: nginx
  template:
    metadata:
      labels:
        run: nginx
    spec:
      containers:
      - image: nginx
        name: nginx
        ports:
        - containerPort: 80
```






If you are not sure what your agent’s context is, open a terminal and connect to your cluster. Run `kubectl config get-contexts`.

> NOTE: If you are on a self-managed GitLab instance, ensure your instance is configured with Transport Layer Security (TLS).

If you attempt to use `kubectl` without TLS, you might get an error like:

```
$ kubectl get pods
error: You must be logged in to the server (the server has asked for the client to provide credentials
```





## update agent

```bash
helm upgrade -n gitlab-agent-k8s-agent k8s-agent gitlab/gitlab-agent --set image.tag=v16.11.1
```

## uninstall the agent
```bash
helm uninstall -n gitlab-agent-k8s-agent k8s-agent
```


---




Here's an example of how to integrate Kubescape into your GitLab CI/CD pipeline to scan Kubernetes manifests for security vulnerabilities.

### GitLab CI/CD Pipeline Configuration (`.gitlab-ci.yml`)

```yaml
stages:
  - test
  - deploy

variables:
  # Define the image to use for Kubescape
  KUBESCAPE_IMAGE: "kubescape/kubescape:v2.0.152"

kubescape_scan:
  stage: test
  image:
    name: $KUBESCAPE_IMAGE
    entrypoint: [""]
  script:
    - echo "Running Kubescape scan..."
    # Run the scan on your Kubernetes manifests directory
    - kubescape scan --format junit --output kubescape-report.xml /path/to/your/manifests
  artifacts:
    paths:
      - kubescape-report.xml
    reports:
      junit: kubescape-report.xml
    expire_in: 1 week

deploy:
  stage: deploy
  script:
    - echo "Deploying application..."
    # Add your deployment script or commands here
  only:
    - main
```

### Explanation:

1. **Stages**: Defines the stages of the pipeline—`test` for scanning and `deploy` for deploying your application.

2. **Variables**: The `KUBESCAPE_IMAGE` variable specifies the version of the Kubescape container to use.

3. **`kubescape_scan` Job**:
   - **Stage**: Runs during the `test` stage.
   - **Image**: Pulls the specified Kubescape image.
   - **Script**: Executes the Kubescape scan against your Kubernetes manifests.
     - The `--format junit` option generates a JUnit report.
     - The `--output kubescape-report.xml` option saves the report.
   - **Artifacts**: The scan results are stored as artifacts and kept for 1 week. The `junit` report is used for test reporting in GitLab.

4. **`deploy` Job**:
   - Runs during the `deploy` stage.
   - This job will only run when changes are pushed to the `main` branch.
   - You should replace the placeholder deployment script with actual deployment commands.

### Notes:

- Ensure that the `kubescape` binary is compatible with your Kubernetes manifests.
- Modify the `/path/to/your/manifests` to the actual path where your Kubernetes manifests are stored.

This setup will help you catch any security issues in your Kubernetes manifests before deploying them, improving your CI/CD pipeline's security posture.



---


## optional ways of updating the gitlab runner chart

- I later learned that you can just pass the `rbac.create=true` with the helm install command to create this role and rolebinding 😬
```yaml
# role.yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  namespace: gitlab-runner
  name: gitlab-runner-role
rules:
- apiGroups: [""]
  resources: ["secrets", "pods", "pods/log"]
  verbs: ["get", "list", "watch", "create", "delete", "patch", "update", "exec"]
```

```yaml
# rolebinding.yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: gitlab-runner-rolebinding
  namespace: gitlab-runner
subjects:
- kind: ServiceAccount
  name: default
  namespace: gitlab-runner
roleRef:
  kind: Role
  name: gitlab-runner-role
  apiGroup: rbac.authorization.k8s.io
```

--or--

```yaml
# values.yaml

gitlabUrl: "http://212.2.240.37/"

runnerToken: "glrt-jszCukmNemkZs-AaGLhy"

rbac:
  create: true
  clusterWideAccess: false
  serviceAccountName: "gitlab-runner"



helm upgrade --namespace gitlab-runner -f values.yaml gitlab-runner gitlab/gitlab-runner
```

--or--

```bash
# update the existing chart with helm upgrade
helm upgrade -n gitlab-runner gitlab-runner gitlab/gitlab-runner --set gitlabUrl=https://gitlab.course.com/
```