# Image Scanning and Vulnerability Assessment Tools in GitLab

pipeline file:
```yaml
include:
  - template: Jobs/Container-Scanning.gitlab-ci.yml

variables:
  CI_REGISTRY: "gitlabregistry.ddns.net"
  CI_REGISTRY_IMAGE: "$CI_REGISTRY/$CI_PROJECT_PATH"
  CS_IMAGE: "$CI_REGISTRY_IMAGE:$CI_COMMIT_REF_NAME"

build-image:
  stage: build
  tags:
    - kubernetes
  image: gcr.io/kaniko-project/executor:debug
  script:
    - mkdir -p /kaniko/.docker
    - echo "{\"auths\":{\"$CI_REGISTRY\":{\"username\":\"gitlab-ci-token\",\"password\":\"$CI_JOB_TOKEN\"}}}" > /kaniko/.docker/config.json
    - /kaniko/executor --cache=true --cache-repo $CI_REGISTRY_IMAGE --context $CI_PROJECT_DIR --dockerfile $CI_PROJECT_DIR/Dockerfile --destination $CI_REGISTRY_IMAGE:$CI_COMMIT_REF_NAME

container_scanning:
  tags:
    - kubernetes
```
To set the runner globally for all jobs in your GitLab pipeline, you can define the `tags` keyword in the `default` section of your `.gitlab-ci.yml` file. This way, you don’t need to specify the tags individually for each job; the runner tags will be applied globally to all jobs in the pipeline.

```yaml
default:
  tags:
    - kubernetes

include:
  - template: Jobs/Container-Scanning.gitlab-ci.yml

variables:
  CI_REGISTRY: "gitlabregistry999.sytes.net"
  CI_REGISTRY_IMAGE: "$CI_REGISTRY/$CI_PROJECT_PATH"
  CS_IMAGE: "$CI_REGISTRY_IMAGE:$CI_COMMIT_REF_NAME"

build-image:
  stage: build
  image: gcr.io/kaniko-project/executor:debug
  script:
    - mkdir -p /kaniko/.docker
    - echo "{\"auths\":{\"$CI_REGISTRY\":{\"username\":\"gitlab-ci-token\",\"password\":\"$CI_JOB_TOKEN\"}}}" > /kaniko/.docker/config.json
    - /kaniko/executor --cache=true --cache-repo $CI_REGISTRY_IMAGE --context $CI_PROJECT_DIR --dockerfile $CI_PROJECT_DIR/Dockerfile --destination $CI_REGISTRY_IMAGE:$CI_COMMIT_REF_NAME

```

produces three files: 
- gl-sbom-report.cdx.json
- gl-dependency-scanning-report.json
- gl-container-scanning-report.json

#### gl-sbom-report.cdx.json
- CycloneDX is the schema 
- CycloneDX is a widely-used standard for communicating software component information, particularly in relation to security.

#### gl-dependency-scanning-report.json
- trivy is the scanner that's used
- analyzer just points to the feature in GitLab is use
- NO VULNERABILITIES
- lists all the dependencies included in the scanned container image

#### gl-container-scanning-report.json
- no vuln
- no remediations


---

## on deciding between using templates or components

#### OPTION 1
Add this to the pipeline file, as it is DEPRECATED:
```yaml
include:
  - template: Jobs/Container-Scanning.gitlab-ci.yml
```


#### OPTION 2
```yaml
include:
  - component: $CI_SERVER_FQDN/components/container-scanning/container-scanning@4.1.0


```
