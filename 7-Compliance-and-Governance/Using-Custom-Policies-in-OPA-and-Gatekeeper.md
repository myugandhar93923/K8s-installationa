# Using Custom Policies in OPA and Gatekeeper


### Install OPA-Gatekeeper

```yaml
# opa-role.yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: gitlab-runner-cluster-admin-binding
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: cluster-admin
subjects:
  - kind: ServiceAccount
    name: default
    namespace: gitlab-runner

```


```yaml
# .gitlab-ci.yaml
install_opa_gatekeeper:
  stage: deploy
  image:
    name: alpine/helm:3.12.0
    entrypoint: [""]
  script:
    - helm repo add gatekeeper https://open-policy-agent.github.io/gatekeeper/charts
    - helm repo update
    - helm upgrade --install gatekeeper gatekeeper/gatekeeper --namespace gatekeeper-system --create-namespace

```


#### Verify the Installation:

- Check if the Gatekeeper pods are running:

```bash

k -n gatekeeper-system get po

```

4. **Ensure Gatekeeper CRDs Are Installed:**

- Check for key Custom Resource Definitions (CRDs):

```bash
k get crds | grep gatekeeper

```


---

### Step 3: Create a Policy (Constraint Template and Constraint)

To enforce policies, you’ll need to create **Constraint Templates** and **Constraints**.

#### 1. Create a Constraint Template

A **Constraint Template** defines reusable policy logic.

- Example: Require all namespaces to have a specific label
```yaml
# opa-contraint-template-ns.yaml
apiVersion: templates.gatekeeper.sh/v1
kind: ConstraintTemplate
metadata:
  name: k8srequiredlabels
spec:
  crd:
    spec:
      names:
        kind: K8sRequiredLabels
      validation:
        # Schema for the `parameters` field
        openAPIV3Schema:
          type: object
          properties:
            labels:
              type: array
              items:
                type: string
  targets:
    - target: admission.k8s.gatekeeper.sh
      rego: |
        package k8srequiredlabels

        violation[{"msg": msg, "details": {"missing_labels": missing}}] {
          provided := {label | input.review.object.metadata.labels[label]}
          required := {label | label := input.parameters.labels[_]}
          missing := required - provided
          count(missing) > 0
          msg := sprintf("you must provide labels: %v", [missing])
        }
```
- Apply the template:

```bash
k get constrainttemplate

k apply -f constraint-template.yaml
```


#### 2. Create a Constraint

A **Constraint** applies the logic defined in the template to specific resources.

- Example: Apply the `K8sRequiredLabels` rule to namespaces.

```yaml
# opa-ns-contraint.yaml
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sRequiredLabels
metadata:
  name: ns-must-have-gk
spec:
  match:
    kinds:
      - apiGroups: [""]
        kinds: ["Namespace"]
  parameters:
    labels: ["gatekeeper"]
```
    
- Apply the constraint:
    
```bash
k get constraint 

k apply -f constraint.yaml
```

#### 3. Test the Policy
- Attempt to create a namespace without the required label:

```bash
kubectl create namespace test-ns
```


- Create a namespace with the required label:

```bash
kubectl create namespace test-ns --dry-run=client -o yaml | kubectl label -f - env=prod

k create ns test-ns --dry-run=client -o yaml > test-ns.yaml


```

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: test-ns
  labels:
    gatekeeper: enabled
```

```bash
k apply -f test-ns.yaml

k get ns test-ns --show-labels
```



---

### Step 4: Enable Audit Mode

OPA-Gatekeeper supports **audit mode** to detect existing resources violating policies.

1. **Enable Audit Mode (Optional):**
    
    - Audit mode is enabled by default, but ensure the `audit` flag is set in the Gatekeeper configuration.
2. **View Audit Results:**
    
    - List violations:
        
        ```bash
        kubectl get k8srequiredlabels.status.violations
        ```
        

---

### Step 5: Monitor and Update Policies

- **Check Gatekeeper Logs:**
    
    - Use `kubectl logs` to debug or monitor Gatekeeper.
    
    ```bash
    kubectl logs -n gatekeeper-system gatekeeper-controller-manager-xxxxx
    ```
    
- **Update or Add New Policies:**
    
    - Modify Rego logic in Constraint Templates.
    - Apply new templates and constraints as needed.

---

### Troubleshooting

1. **Pods Not Running:**
    
    - Ensure all required Gatekeeper CRDs are installed:
        
        ```bash
        kubectl get crds | grep gatekeeper
        ```
        
2. **Policy Not Enforced:**
    
    - Verify the constraint matches the desired resource type.
    - Ensure the policy logic is correct in Rego.
3. **Debugging Rego Policies:**
    
    - Test Rego logic locally using the `opa` CLI:
        
        ```bash
        opa eval -i input.json -d policy.rego "data.package_name.violation"
        ```
        
