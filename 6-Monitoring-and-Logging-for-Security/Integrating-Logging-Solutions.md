# Integrating Logging Solutions with Kubernetes and GitLab

- Elastic, S3 or CloudWatch
- **Fluentd** is an open-source data collection and log processing tool designed to unify and streamline the logging infrastructure across various systems, applications, and environments. It enables you to collect, filter, transform, and forward logs and data from multiple sources to multiple destinations.
- Fluentd is often deployed as a **DaemonSet**, ensuring one Fluentd pod runs on each node.
- It collects logs from:
    - Node-level system logs.
    - Application logs from container stdout/stderr.
    - Kubernetes events and metadata.
- These logs are then processed and sent to storage or analysis systems


## Install fluentd 

```bash
# create a pv and pvc
k apply -f https://gitlab.com/chadmcrowell/container-security-course/-/raw/main/5-Securing-K8s-Microservices/fluentd-vol.yaml

# create the configMap
k apply -f https://gitlab.com/chadmcrowell/container-security-course/-/raw/main/5-Securing-K8s-Microservices/fluentd-config.yaml

# create ds
k apply -f https://gitlab.com/chadmcrowell/container-security-course/-/raw/main/5-Securing-K8s-Microservices/fluentd-ds.yaml

watch kubectl get pods -A

# View Fluentd pod logs to ensure it's collecting logs
k logs <fluentd-pod-name>

# create directory for log storage
sudo mkdir -p /var/log/fluentd-storage

# chmod
chmod 777 /var/log/fluentd-storage

# verify
ls -ld /var/log/fluentd-storage


```

To ensure logs are stored on a durable file system, create a **Persistent Volume (PV)** and a **Persistent Volume Claim (PVC)**.

```yaml
workflow:
  rules:
    - if: $CI_COMMIT_BRANCH != "main"
      when: never
    - when: always

  only:
    - main

```

```yaml
# logging-ns.yaml
apiVersion: v1
kind: Namespace
metadata:
  name: logging
```

```yaml
# fluentd-vol.yaml
---
apiVersion: v1
kind: PersistentVolume
metadata:
  name: fluentd-pv
spec:
  capacity:
    storage: 10Gi
  accessModes:
    - ReadWriteOnce
  hostPath:
    path: /var/log/fluentd-storage # Directory on the host
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: fluentd-pvc
  namespace: logging
spec:
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: 10Gi
```

Customize Fluentd to write logs to the mounted file system:

```yaml
# fluentd-config.yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: fluentd-config
  namespace: logging
data:
  fluent.conf: |
    <source>
      @type tail
      path /var/log/containers/*.log
      pos_file /var/log/fluentd/pos-file.log
      tag kube.*
      format json
    </source>
    
    <filter **>
      @type stdout
    </filter>

    <match **>
      @type file
      path /mnt/log/fluentd-out
      time_slice_format %Y%m%d%H
      time_slice_wait 10m
      compress gzip
    </match>
```

Create Fluentd DaemonSet YAML:

```yaml
# fluentd-ds.yaml
apiVersion: apps/v1
kind: DaemonSet
metadata:
  name: fluentd
  namespace: logging
spec:
  selector:
    matchLabels:
      name: fluentd
  template:
    metadata:
      labels:
        name: fluentd
    spec:
      containers:
        - name: fluentd
          image: fluent/fluentd:v1.14
          env:
            - name: FLUENTD_CONF
              value: fluent.conf
          volumeMounts:
            - name: config-volume
              mountPath: /fluentd/etc
            - name: log-storage
              mountPath: /mnt/log
          securityContext:
            runAsUser: 0
            runAsGroup: 0
      initContainers:
        - name: init-permissions
          image: busybox
          command: ["sh", "-c", "chmod 777 /mnt/log"]
          volumeMounts:
            - name: log-storage
              mountPath: /mnt/log
      volumes:
        - name: config-volume
          configMap:
            name: fluentd-config
        - name: log-storage
          persistentVolumeClaim:
            claimName: fluentd-pvc

```

Verify:
```bash
# check fluentd pods
k -n logging get po -o wide

# inspect logs directory
ls /var/log/fluentd-storage

# tail logs
k -n logging logs <fluentd-pod-name>

```

- Ensure the directory specified in the `hostPath` or PVC exists and has appropriate permissions.
- Configure log rotation policies to prevent disk usage from growing uncontrollably.
- Use structured log formats (e.g., JSON) for better parsing and analysis.




