# Analyze syscall Process and File Activities on Host and Containers

To analyze syscall, process, and file activities in containers and the host in Kubernetes, you can use:

[Falco](https://falco.org/) is an open-source runtime security tool for Kubernetes. It detects unusual behaviors like syscalls or file activities.

Falco is maintained by the Cloud Native Computing Foundation (CNCF). It is specifically designed to monitor and detect abnormal activity in your Kubernetes environment, containers, and host system by analyzing system calls (syscalls).

### **Key Features of Falco**

- **Runtime Threat Detection**: Monitors for abnormal behavior in containers and Kubernetes clusters.
- **Customizable Rules**: Comes with a set of predefined rules for common threats and allows you to define custom rules.
- **Real-Time Alerts**: Sends alerts when a rule is triggered.
- **eBPF Integration**: Uses eBPF or a kernel module to monitor syscalls with minimal overhead.

#### Installation:

- Deploy Falco in your Kubernetes cluster using Helm: https://falco.org/docs/getting-started/falco-kubernetes-quickstart/

```yaml
# falco-role.yaml
apiVersion: v1
kind: Namespace
metadata:
  name: falco
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: falco-install-binding
  namespace: falco
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: admin
subjects:
- kind: ServiceAccount
  name: default
  namespace: gitlab-runner

```

```yaml
# .gitlab-ci.yaml
install_falco:
  stage: deploy
  image:
    name: alpine/helm:3.12.0
    entrypoint: [""]
  script:
    - helm repo add falcosecurity https://falcosecurity.github.io/charts
    - helm repo update
    - helm upgrade --install falco --namespace falco --set tty=true falcosecurity/falco
  needs:
    - deploy_job
```

#### Configuration:

default rules are here:
```bash
k -n falco get po

k -n falco exec -it pod/falco-cqj7l -c falco -- ls /etc/falco

k -n falco exec -it pod/falco-cqj7l -- cat /etc/falco/falco_rules.yaml
```


To modify or extend Falco's behavior with custom rules, you should **create a values.yaml file to pass to helm** for your custom rules rather than modifying the existing ConfigMaps like `falco` or `falco-falcoctl`. This approach avoids conflicts with future upgrades or default configurations provided by the Falco installation.

create a custom rule that detects when a write operation has initated in `/etc/`:
```yaml
# values.yaml
customRules:
  custom-rules.yaml: |-
    - rule: Write below etc
      desc: An attempt to write to /etc directory
      condition: >
        (evt.type in (open,openat,openat2) and evt.is_open_write=true and fd.typechar='f' and fd.num>=0)
        and fd.name startswith /etc
      output: "File below /etc opened for writing (file=%fd.name pcmdline=%proc.pcmdline gparent=%proc.aname[2] ggparent=%proc.aname[3] gggparent=%proc.aname[4] evt_type=%evt.type user=%user.name user_uid=%user.uid user_loginuid=%user.loginuid process=%proc.name proc_exepath=%proc.exepath parent=%proc.pname command=%proc.cmdline terminal=%proc.tty %container.info)"
      priority: WARNING
      tags: [filesystem, mitre_persistence]
```

update the gitlab-ci.yaml file:
```yaml
install_falco:
  stage: deploy
  image:
    name: alpine/helm:3.12.0
    entrypoint: [""]
  script:
    - helm repo add falcosecurity https://falcosecurity.github.io/charts
    - helm repo update
    - helm upgrade --install falco --namespace falco --set tty=true falcosecurity/falco -f values.yaml
  needs:
    - deploy_job
```

### test the new rule

```bash
helm get values falco -n falco

kubectl wait pods --for=condition=Ready --all -n falco

kubectl create deployment nginx --image=nginx

kubectl exec -it $(kubectl get pods --selector=app=nginx -o name) -- touch /etc/test_file_for_falco_rule

kubectl logs -l app.kubernetes.io/name=falco -n falco -c falco | grep Warning

```


---

## alternate option - creating a configmap with custom rule

- Create a new configMap to customize rules to monitor specific syscalls or processes:

This custom rule is designed to detect and alert when a process attempts to access sensitive files, such as `/etc/shadow` or `/etc/passwd`, on the system.

- `evt.type=open`: Matches system calls that attempt to open a file.
- `fd.name in ("/etc/shadow", "/etc/passwd")`: Restricts the rule to specific sensitive files (`/etc/shadow` and `/etc/passwd`).
- `"Sensitive file access detected (user=%user.name file=%fd.name)"`
- The output message that will be generated if the rule is triggered:
    - `%user.name`: The username associated with the process attempting the access.
    - `%fd.name`: The name of the file being accessed.

```yaml
# falco-cm.yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: falco-custom-rules
  namespace: falco
data:
  falco_rules.local.yaml: |
    # Custom rule: Detect sensitive file access
    - rule: Detect sensitive file access
      desc: Alert on access to sensitive files
      condition: evt.type=open and fd.name in ("/etc/shadow", "/etc/passwd")
      output: "Sensitive file access detected (user=%user.name file=%fd.name command=%proc.cmdline)"
      priority: WARNING
```

```yaml
- rule: Detect sensitive file access
  desc: Alert on access to sensitive files
  condition: open.read and fd.name in ("/etc/passwd", "/etc/shadow")
  output: Sensitive file read by %user.name in container %container.name
  priority: WARNING
```

Allow the falco daemonset to mount the new configmap:
```bash
kubectl edit daemonset falco -n falco

kubectl rollout restart daemonset falco -n falco

```

```bash
spec:
  template:
    spec:
      containers:
      - name: falco
        volumeMounts:
        - name: falco-custom-rules
          mountPath: /etc/falco/falco_rules.local.yaml
          subPath: falco_rules.local.yaml
      volumes:
      - name: falco-custom-rules
        configMap:
          name: falco-custom-rules
```

```yaml
apiVersion: v1
items:
- apiVersion: apps/v1
  kind: DaemonSet
  metadata:
    annotations:
      deprecated.daemonset.template.generation: "1"
      meta.helm.sh/release-name: falco
      meta.helm.sh/release-namespace: falco
    creationTimestamp: "2024-12-18T23:09:55Z"
    generation: 1
    labels:
      app.kubernetes.io/instance: falco
      app.kubernetes.io/managed-by: Helm
      app.kubernetes.io/name: falco
      app.kubernetes.io/version: 0.39.2
      helm.sh/chart: falco-4.17.0
    name: falco
    namespace: falco
    resourceVersion: "19508762"
    uid: addb9ea7-09b3-4026-af60-6b73f7df17b9
  spec:
    revisionHistoryLimit: 10
    selector:
      matchLabels:
        app.kubernetes.io/instance: falco
        app.kubernetes.io/name: falco
    template:
      metadata:
        annotations:
          checksum/certs: e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855
          checksum/config: 286e92b30071008d30877b36370d73c00436bc1b98a29666315abfb8bab3f726
          checksum/rules: e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855
        creationTimestamp: null
        labels:
          app.kubernetes.io/instance: falco
          app.kubernetes.io/name: falco
        name: falco
      spec:
        containers:
        - args:
          - /usr/bin/falco
          - --cri
          - /var/run/docker.sock
          - --cri
          - /run/containerd/containerd.sock
          - --cri
          - /run/crio/crio.sock
          - -pk
          env:
          - name: HOST_ROOT
            value: /host
          - name: FALCO_HOSTNAME
            valueFrom:
              fieldRef:
                apiVersion: v1
                fieldPath: spec.nodeName
          - name: FALCO_K8S_NODE_NAME
            valueFrom:
              fieldRef:
                apiVersion: v1
                fieldPath: spec.nodeName
          image: docker.io/falcosecurity/falco-no-driver:0.39.2
          imagePullPolicy: IfNotPresent
          livenessProbe:
            failureThreshold: 3
            httpGet:
              path: /healthz
              port: 8765
              scheme: HTTP
            initialDelaySeconds: 60
            periodSeconds: 15
            successThreshold: 1
            timeoutSeconds: 5
          name: falco
          readinessProbe:
            failureThreshold: 3
            httpGet:
              path: /healthz
              port: 8765
              scheme: HTTP
            initialDelaySeconds: 30
            periodSeconds: 15
            successThreshold: 1
            timeoutSeconds: 5
          resources:
            limits:
              cpu: "1"
              memory: 1Gi
            requests:
              cpu: 100m
              memory: 512Mi
          securityContext:
            privileged: true
          terminationMessagePath: /dev/termination-log
          terminationMessagePolicy: File
          tty: true
          volumeMounts:
          - mountPath: /etc/falco
            name: rulesfiles-install-dir
          - mountPath: /usr/share/falco/plugins
            name: plugins-install-dir
          - mountPath: /etc/falco/config.d
            name: specialized-falco-configs
          - mountPath: /root/.falco
            name: root-falco-fs
          - mountPath: /host/proc
            name: proc-fs
          - mountPath: /host/etc
            name: etc-fs
            readOnly: true
          - mountPath: /host/dev
            name: dev-fs
            readOnly: true
          - mountPath: /sys/module
            name: sys-fs
          - mountPath: /host/var/run/
            name: docker-socket
          - mountPath: /host/run/containerd/
            name: containerd-socket
          - mountPath: /host/run/crio/
            name: crio-socket
          - mountPath: /etc/falco/falco.yaml
            name: falco-yaml
            subPath: falco.yaml
        - args:
          - artifact
          - follow
          - --log-format=json
          image: docker.io/falcosecurity/falcoctl:0.10.1
          imagePullPolicy: IfNotPresent
          name: falcoctl-artifact-follow
          resources: {}
          terminationMessagePath: /dev/termination-log
          terminationMessagePolicy: File
          volumeMounts:
          - mountPath: /plugins
            name: plugins-install-dir
          - mountPath: /rulesfiles
            name: rulesfiles-install-dir
          - mountPath: /etc/falcoctl
            name: falcoctl-config-volume
        dnsPolicy: ClusterFirst
        initContainers:
        - args:
          - auto
          env:
          - name: HOST_ROOT
            value: /host
          - name: FALCOCTL_DRIVER_CONFIG_NAMESPACE
            valueFrom:
              fieldRef:
                apiVersion: v1
                fieldPath: metadata.namespace
          - name: FALCOCTL_DRIVER_CONFIG_CONFIGMAP
            value: falco
          image: docker.io/falcosecurity/falco-driver-loader:0.39.2
          imagePullPolicy: IfNotPresent
          name: falco-driver-loader
          resources: {}
          securityContext:
            privileged: true
          terminationMessagePath: /dev/termination-log
          terminationMessagePolicy: File
          volumeMounts:
          - mountPath: /root/.falco
            name: root-falco-fs
          - mountPath: /host/proc
            name: proc-fs
            readOnly: true
          - mountPath: /host/boot
            name: boot-fs
            readOnly: true
          - mountPath: /host/lib/modules
            name: lib-modules
          - mountPath: /host/usr
            name: usr-fs
            readOnly: true
          - mountPath: /host/etc
            name: etc-fs
            readOnly: true
          - mountPath: /etc/falco/config.d
            name: specialized-falco-configs
        - args:
          - artifact
          - install
          - --log-format=json
          image: docker.io/falcosecurity/falcoctl:0.10.1
          imagePullPolicy: IfNotPresent
          name: falcoctl-artifact-install
          resources: {}
          terminationMessagePath: /dev/termination-log
          terminationMessagePolicy: File
          volumeMounts:
          - mountPath: /plugins
            name: plugins-install-dir
          - mountPath: /rulesfiles
            name: rulesfiles-install-dir
          - mountPath: /etc/falcoctl
            name: falcoctl-config-volume
        restartPolicy: Always
        schedulerName: default-scheduler
        securityContext: {}
        serviceAccount: falco
        serviceAccountName: falco
        terminationGracePeriodSeconds: 30
        tolerations:
        - effect: NoSchedule
          key: node-role.kubernetes.io/master
        - effect: NoSchedule
          key: node-role.kubernetes.io/control-plane
        volumes:
        - emptyDir: {}
          name: specialized-falco-configs
        - emptyDir: {}
          name: plugins-install-dir
        - emptyDir: {}
          name: rulesfiles-install-dir
        - emptyDir: {}
          name: root-falco-fs
        - hostPath:
            path: /boot
            type: ""
          name: boot-fs
        - hostPath:
            path: /lib/modules
            type: ""
          name: lib-modules
        - hostPath:
            path: /usr
            type: ""
          name: usr-fs
        - hostPath:
            path: /etc
            type: ""
          name: etc-fs
        - hostPath:
            path: /dev
            type: ""
          name: dev-fs
        - hostPath:
            path: /sys/module
            type: ""
          name: sys-fs
        - hostPath:
            path: /var/run
            type: ""
          name: docker-socket
        - hostPath:
            path: /run/containerd
            type: ""
          name: containerd-socket
        - hostPath:
            path: /run/crio
            type: ""
          name: crio-socket
        - hostPath:
            path: /proc
            type: ""
          name: proc-fs
        - configMap:
            defaultMode: 420
            items:
            - key: falcoctl.yaml
              path: falcoctl.yaml
            name: falco-falcoctl
          name: falcoctl-config-volume
        - configMap:
            defaultMode: 420
            items:
            - key: falco.yaml
              path: falco.yaml
            name: falco
          name: falco-yaml
    updateStrategy:
      rollingUpdate:
        maxSurge: 0
        maxUnavailable: 1
      type: RollingUpdate
```

### **Scenario to Test Falco**

#### **Objective**: Test Falco by detecting a container trying to modify a sensitive system file (`/etc/passwd`).

1. **Prepare the Setup**
    
    - Ensure Falco is installed and running on your cluster.
2. **Trigger a Suspicious Activity**

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: test-pod
spec:
  containers:
  - name: test-container
    image: busybox
    command: [ "sh", "-c", "echo 'malicious entry' >> /etc/passwd" ]
    securityContext:
      privileged: true
```

View Falco logs to check if the activity is detected:
```bash
k -n falco get po

k -n falco logs falco-rk2cc
```

