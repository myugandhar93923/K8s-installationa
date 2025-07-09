# Container Registry in GitLab


- [Packages and Registries - GitLab Docs](https://archives.docs.gitlab.com/16.11/ee/user/packages/index.html)
- [GitLab Container Registry - GitLab Docs](https://archives.docs.gitlab.com/16.11/ee/user/packages/container_registry/index.html)


## add SSL cert for registry.mygitlabserver.ddns.net

If you're hosting a Docker container registry on your GitLab server and you're using a separate subdomain like `registry.mygitlabserver.ddns.net` for the registry, then yes, you will need an SSL certificate specifically for that subdomain.

Here’s a step-by-step guide on how to handle SSL certificates for `registry.mygitlabserver.ddns.net`:

### 1. **Generate SSL Certificates for the Registry Subdomain**

You can use Certbot to generate SSL certificates for `registry.mygitlabserver.ddns.net`. The process is similar to generating certificates for your main GitLab domain.

#### Steps to Generate SSL Certificates:

1. Stop the GitLab container
```bash
docker compose stop
```
2. **Run Certbot**:
   - Since you're already using Certbot for your main GitLab domain, you can add the registry subdomain:
```bash
# The resulting certificate will cover both domains. This means that you can use the same certificate file to secure both your main GitLab server and the container registry subdomain.
sudo certbot certonly --standalone -d mygitlabserver.ddns.net -d gitlabregistry.ddns.net

# verify
openssl x509 -in /etc/letsencrypt/live/mygitlabserver.ddns.net-0001/fullchain.pem -text -noout

# /etc/letsencrypt/live/mygitlabserver.ddns.net-0001/fullchain.pem
# /etc/letsencrypt/live/mygitlabserver.ddns.net-0001/privkey.pem


```

Certbot will generate a new certificate that includes both subdomains.

2. **Verify the Generated Certificates**:
   - The certificates will typically be located in `/etc/letsencrypt/live/registry.mygitlabserver.ddns.net/`.
3. Copy the certs from the archive folder

```bash
# the following is for the domain gitlabregistry.ddns.net
sudo ls -al /etc/letsencrypt/live/mygitlabserver.ddns.net-0001/

sudo rm /etc/letsencrypt/live/mygitlabserver.ddns.net-0001/fullchain.pem
sudo rm /etc/letsencrypt/live/mygitlabserver.ddns.net-0001/privkey.pem

sudo cp /etc/letsencrypt/archive/mygitlabserver.ddns.net-0001/fullchain1.pem /etc/letsencrypt/live/mygitlabserver.ddns.net-0001/fullchain.pem
sudo cp /etc/letsencrypt/archive/mygitlabserver.ddns.net-0001/privkey1.pem /etc/letsencrypt/live/mygitlabserver.ddns.net-0001/privkey.pem

sudo chmod 644 /etc/letsencrypt/live/mygitlabserver.ddns.net-0001/privkey.pem

sudo ls -al /etc/letsencrypt/live/mygitlabserver.ddns.net-0001

# shouldn't have to do this again
# sudo chmod 755 /etc/letsencrypt/live/
```


### **Configure GitLab to Use the SSL Certificates for the Registry**

After obtaining the SSL certificates for the registry subdomain, you need to configure GitLab to use them for the Docker registry.

1. Reconfigure GitLab:

```yaml
# To prevent GitLab from overriding your manually created certificates, you can disable GitLab’s automatic certificate management feature

# docker-compose.yaml
services:
  gitlab:
    image: 'gitlab/gitlab-ce:16.11.2-ce.0'
    restart: always
    hostname: 'mygitlabserver.ddns.net'
    environment:
      GITLAB_OMNIBUS_CONFIG: |
        external_url 'https://mygitlabserver.ddns.net'
        nginx['ssl_certificate'] = "/etc/letsencrypt/live/mygitlabserver.ddns.net-0001/fullchain.pem"
        nginx['ssl_certificate_key'] = "/etc/letsencrypt/live/mygitlabserver.ddns.net-0001/privkey.pem"
        letsencrypt['enable'] = false
        registry_nginx['enable'] = true
        registry_external_url 'https://gitlabregistry.ddns.net'
        registry_nginx['ssl_certificate'] = "/etc/letsencrypt/live/mygitlabserver.ddns.net-0001/fullchain.pem"
        registry_nginx['ssl_certificate_key'] = "/etc/letsencrypt/live/mygitlabserver.ddns.net-0001/privkey.pem"
        gitlab_rails['store_initial_root_password'] = true
    ports:
      - '443:443'
      - '80:80'
    volumes:
      - '/srv/gitlab/config:/etc/gitlab'
      - '/srv/gitlab/logs:/var/log/gitlab'
      - '/srv/gitlab/data:/var/opt/gitlab'
      - '/srv/gitlab/registry:/var/opt/gitlab/gitlab-rails/shared/registry'
      - '/etc/letsencrypt/live/mygitlabserver.ddns.net-001:/etc/letsencrypt/live/mygitlabserver.ddns.net-001'
```

2. **Restart GitLab**:

```bash
docker compose down

docker compose up -d
```

### 3. **Verify the Setup**

   - Grab a PAT from GitLab
	   - Click on your avatar (top left) > **Preferences**
	   - Go to **Access Tokens**
	   - Click **"Add New Token"** (top right)
	   - Select the scopes "api", "read_api", "read_respository", and "write_repository"
	   - Click "Create personal access token"
   - Test logging into the Docker registry using the following command:


```bash
# will be prompted for PAT
docker login gitlabregistry.ddns.net

```
   - Pull an image
```bash
docker pull nginx
```
   - Tag the image
```bash
docker tag nginx:latest registry.mygitlabserver.ddns.net/root/first-k8s-pipeline/nginx:latest
```

- push the image
```bash
docker push registry.mygitlabserver.ddns.net/root/first-k8s-pipeline/nginx:latest
```

**Check the GitLab UI**:

• After pushing the image, verify that it appears in the **Deploy > Package Registry > Container Registry** section of your GitLab project.

- **Edit Your Deployment Manifest**:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: my-app-deployment
  namespace: <your-namespace>
spec:
  replicas: 1
  selector:
    matchLabels:
      app: my-app
  template:
    metadata:
      labels:
        app: my-app
    spec:
      containers:
      - name: my-app-container
        image: registry.mygitlabserver.ddns.net/root/first-k8s-pipeline/nginx:latest
        ports:
        - containerPort: 80
      imagePullSecrets:
      - name: gitlab-registry-secret
```