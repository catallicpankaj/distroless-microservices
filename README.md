# Distroless Spring Boot Microservice

A minimal Spring Boot 3.5.14 microservice built with JDK 17, optimized for distroless Docker deployment and governed by the **enterprise centralized dependency management architecture**.

## Project Structure

```
distroless-microservices/
├── src/
│   ├── main/
│   │   ├── java/com/example/microservice/
│   │   │   ├── MicroserviceApplication.java
│   │   │   └── controller/
│   │   │       └── HealthController.java
│   │   └── resources/
│   │       └── application.properties
│   └── test/
├── pom.xml                  ← Inherits from enterprise-parent-pom
├── sample-parent-pom.xml    ← Enterprise Parent POM reference
├── Dockerfile
└── .dockerignore
```

## Prerequisites

- Java 17+
- Maven 3.8.0+
- Docker 20.10+
- Access to `artifactory.enterprise.internal` (internal registry and Maven repository)

---

## Centralized Dependency Management

This microservice does **not** manage its own dependency versions. All library versions, compiler settings, and build enforcement rules are inherited from the **enterprise Parent POM**, maintained centrally by the platform architecture team.

### Why centralized governance matters

In a large microservices ecosystem — such as 103 independent services across four Kubernetes clusters — a single critical CVE in a library like Spring Boot or Log4j can open 800+ simultaneous vulnerability alerts when scanners like Black Duck or Prisma Cloud register the flaw per running container instance.

Centralized dependency management resolves this at the root:

- **Single-point remediation** — the platform team bumps the vulnerable version once in the Parent POM.
- **Automatic inheritance** — all downstream services pick up the fix on their next CI/CD build cycle without touching their own source code.
- **Zero manual triage** — feature teams are never responsible for researching, updating, or validating library versions locally.

### How this service inherits from the Parent POM

The `pom.xml` in this repository declares the enterprise Parent POM as its parent instead of `spring-boot-starter-parent`:

```xml
<parent>
    <groupId>com.enterprise.architecture</groupId>
    <artifactId>enterprise-parent-pom</artifactId>
    <version>1.4.2</version>
    <!-- No <relativePath> — resolved from Artifactory, not local filesystem -->
</parent>
```

No `<version>` tags appear on any dependency in this service's `pom.xml`. Every version is resolved upstream through the Parent POM's `<dependencyManagement>` block, which imports the full Spring Boot BOM and pins security-critical libraries such as Log4j2.

### What the Parent POM governs

| Concern | Governed by |
|---|---|
| Spring Boot version (`3.5.14`) | Parent POM BOM import |
| Log4j2 version (`2.23.1`) | Explicit parent `<dependencyManagement>` override |
| Java compiler source/target (`17`) | Parent `<properties>` |
| Maven Enforcer rules (Java version) | Parent `<build><plugins>` |
| All transitive Spring Boot dependency versions | Spring Boot BOM via parent |

### Parent POM reference implementation

See `sample-parent-pom.xml` in this repository for the full enterprise Parent POM structure. Key sections:

```xml
<properties>
    <spring.boot.version>3.5.14</spring.boot.version>
    <log4j2.version>2.23.1</log4j2.version>
</properties>

<dependencyManagement>
    <dependencies>
        <!-- Full Spring Boot BOM imported centrally -->
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-dependencies</artifactId>
            <version>${spring.boot.version}</version>
            <type>pom</type>
            <scope>import</scope>
        </dependency>

        <!-- Log4j2 pinned explicitly above Spring Boot BOM default -->
        <dependency>
            <groupId>org.apache.logging.log4j</groupId>
            <artifactId>log4j-core</artifactId>
            <version>${log4j2.version}</version>
        </dependency>
    </dependencies>
</dependencyManagement>
```

The `maven-enforcer-plugin` in the parent ensures every child service builds against the mandated Java version, failing fast if any service violates the baseline.

### Updating a vulnerable dependency

When a CVE is identified in a managed library, the remediation workflow is:

1. The platform team updates the version property in `enterprise-parent-pom` and publishes a new version to Artifactory.
2. Each service's CI/CD pipeline picks up the new parent version on its next scheduled or triggered build.
3. No changes are required in this repository or any other child service.

To adopt a new parent version in this service, update the single `<version>` tag in the `<parent>` block:

```xml
<parent>
    <groupId>com.enterprise.architecture</groupId>
    <artifactId>enterprise-parent-pom</artifactId>
    <version>1.4.3</version> <!-- ← only change needed -->
</parent>
```

---

## Quick Start

### 1. Build the Application Locally

```bash
mvn clean install
```

Maven resolves all dependency versions from the enterprise Parent POM via Artifactory. Ensure you have access to `artifactory.enterprise.internal` or have the parent POM installed in your local `.m2` cache.

### 2. Run Locally

```bash
mvn spring-boot:run
```

The application will start on `http://localhost:8080`.

### 3. Available Endpoints

- **Health Check**: `GET http://localhost:8080/api/health`
- **Greeting**: `GET http://localhost:8080/api/greet`
- **System Info**: `GET http://localhost:8080/api/info`
- **Actuator Health**: `GET http://localhost:8080/actuator/health`

---

## Docker Deployment

### Option 1: Build with Jib (recommended — no Docker daemon required)

This project uses the [Jib Maven Plugin](https://github.com/GoogleContainerTools/jib) to build directly from Maven against the enterprise-internal distroless base image, without requiring a local Docker daemon or Dockerfile.

```bash
# Build and push directly to the internal registry
mvn compile jib:build \
  -Ddocker.image.name=artifactory.enterprise.internal/docker-local/distroless-microservice \
  -Ddocker.image.tag=1.0.0
```

The Jib plugin is configured in `pom.xml` to pull the base image from the enterprise Artifactory mirror of `mcr.microsoft.com/openjdk/jdk:17-distroless` — not from any public registry. This ensures supply chain integrity and consistency with the patched distroless base used across all 103 microservices.

### Option 2: Build with Dockerfile

```bash
# Build the Docker image
docker build -t distroless-microservice:latest .

# Run the container
docker run -d \
  --name distroless-microservice \
  -p 8080:8080 \
  distroless-microservice:latest

# Test the container
curl http://localhost:8080/api/health
```

### Option 3: Push to Enterprise Artifactory Registry

```bash
# Build and tag against the internal registry
docker build -t artifactory.enterprise.internal/docker-local/distroless-microservice:1.0.0 .

# Login to Artifactory
docker login artifactory.enterprise.internal

# Push the image
docker push artifactory.enterprise.internal/docker-local/distroless-microservice:1.0.0
```

---

## Vulnerability Scan Report

![Vulnerability Scan Report](VulnerabilityScanImage.jpeg)

---

## Distroless Image Benefits

- **Security** — minimal attack surface, no shell, no package manager
- **Size** — ~150MB vs 400–500MB with standard JDK images
- **Performance** — faster startup and lower memory footprint
- **Compliance** — centrally patched and versioned by the platform team in Artifactory

## Image Size Comparison

```
mcr.microsoft.com/openjdk/jdk:17-distroless    ~150MB  ← enterprise standard
eclipse-temurin:17-jdk-alpine                  ~350MB
eclipse-temurin:17-jdk-debian                  ~450MB
openjdk:17-jdk-slim                            ~400MB
```

---

## Alternative Deployment Options

### Native Compilation with GraalVM

```bash
mvn clean package -Pnative
# Results in ~50–100MB images with near-instant startup
```

### Kubernetes Deployment

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: distroless-microservice
  namespace: production
spec:
  replicas: 2  # Minimum per enterprise HA baseline
  selector:
    matchLabels:
      app: distroless-microservice
  template:
    metadata:
      labels:
        app: distroless-microservice
    spec:
      containers:
      - name: distroless-microservice
        # Always pull from the enterprise Artifactory registry — never public registries
        image: artifactory.enterprise.internal/docker-local/distroless-microservice:1.0.0
        imagePullPolicy: Always  # Required for automated off-hours redeployment pipelines
        ports:
        - containerPort: 8080
        livenessProbe:
          httpGet:
            path: /actuator/health
            port: 8080
          initialDelaySeconds: 30
          periodSeconds: 10
        readinessProbe:
          httpGet:
            path: /actuator/health/readiness
            port: 8080
          initialDelaySeconds: 15
          periodSeconds: 5
```

> **Note on `imagePullPolicy: Always`** — this is required for the automated off-hours scheduled rebuild pipeline. The pipeline rebuilds idle services nightly against the latest Parent POM and distroless base image and uses `kubectl set image` to deploy the exact versioned tag. Without `imagePullPolicy: Always`, Kubernetes may serve a locally cached image and defeat the refresh cycle.

### Multi-Architecture Build

```bash
docker buildx build \
  --platform linux/amd64,linux/arm64 \
  -t artifactory.enterprise.internal/docker-local/distroless-microservice:latest \
  --push .
```

---

## Performance Tuning

### JVM Options for Containers

```bash
-XX:+UseContainerSupport          # Read cgroup memory limits (enabled by default in JDK 11+)
-XX:MaxRAMPercentage=75.0         # Heap cap at 75% of container memory allocation
-XX:+UseG1GC                      # G1 garbage collector (default in JDK 9+, explicit for clarity)
-XX:G1HeapRegionSize=16M          # Optimized for small heap regions in containerized workloads
-XX:+ParallelRefProcEnabled       # Parallel reference processing during GC
-XX:InitialCodeCacheSize=32M      # Reduces startup time for JIT compilation
```

These are configured via `JAVA_OPTS` in the Jib plugin's `<container><environment>` block in `pom.xml`.

---

## Monitoring & Logging

```bash
# View container logs
docker logs -f <container-id>

# Spring Boot Actuator health
curl -s http://localhost:8080/actuator/health | jq .

# Actuator metrics
curl http://localhost:8080/actuator/metrics
```

---

## Troubleshooting

### Maven cannot resolve the Parent POM

```
Could not find artifact com.enterprise.architecture:enterprise-parent-pom:pom:1.4.2
```

Ensure your `~/.m2/settings.xml` is configured to point to `artifactory.enterprise.internal` as a Maven mirror, or install the parent POM locally:

```bash
mvn install -f sample-parent-pom.xml
```

### Image Build Fails

```bash
mvn clean  # Clear stale build artefacts
java -version  # Confirm JDK 17 is active
```

### Container Won't Start

```bash
docker logs <container-id>       # Check application startup errors
lsof -i :8080                    # Verify port availability
```

### Performance Issues

```bash
docker stats                     # Monitor live container resource usage
# Adjust heap if needed: -XX:MaxRAMPercentage=80.0
```

---

## Next Steps

1. Customize the REST controllers for your business domain logic
2. Add database connectivity (PostgreSQL, MongoDB, etc.)
3. Implement authentication and authorization (Spring Security, OAuth2)
4. Add a caching layer (Redis, Caffeine)
5. Onboard to the automated off-hours scheduled rebuild pipeline managed by the platform team
6. Register the service in the centralized Parent POM consumer registry so security patches propagate automatically

---

## References

- [Spring Boot Documentation](https://spring.io/projects/spring-boot)
- [Microsoft Distroless JDK 17 Image](https://github.com/microsoft/openjdk-distroless)
- [Google Jib — Containerize Maven Apps](https://github.com/GoogleContainerTools/jib)
- [Cloud Native Buildpacks](https://buildpacks.io)
- [Docker Best Practices](https://docs.docker.com/develop/dev-best-practices/)
- [Java 17 Features](https://openjdk.org/projects/jdk/17/)
