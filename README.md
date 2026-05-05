# Distroless Spring Boot Microservice

A minimal Spring Boot 3.5.14 microservice built with JDK 17 optimized for distroless Docker deployment.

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
├── pom.xml
├── Dockerfile
└── .dockerignore
```

## Prerequisites

- Java 17+
- Maven 3.8.0+
- Docker 20.10+

## Quick Start

### 1. Build the Application Locally

```bash
mvn clean install
```

### 2. Run Locally

```bash
mvn spring-boot:run
```

The application will start on `http://localhost:8080`

### 3. Available Endpoints

- **Health Check**: `GET http://localhost:8080/api/health`
- **Greeting**: `GET http://localhost:8080/api/greet`
- **System Info**: `GET http://localhost:8080/api/info`
- **Actuator Health**: `GET http://localhost:8080/actuator/health`

## Docker Deployment

### Option 1: Using Basic Dockerfile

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


### Option 2: Push to Container Registry

```bash
# Build and tag
docker build -t myregistry.azurecr.io/distroless-microservice:1.0.0 .

# Login to registry (example: Azure Container Registry)
az acr login --name myregistry

# Push the image
docker push myregistry.azurecr.io/distroless-microservice:1.0.0
```

## Vulnerability Scan Report

![Vulnerability Scan Report](VulnerabilityScanImage.jpeg)

## Distroless Image Benefits

✅ **Security**: Minimal attack surface, no shell, no package manager  
✅ **Size**: ~150MB (vs 400-500MB with standard JDK images)  
✅ **Performance**: Faster startup and lower memory footprint  
✅ **Production-Ready**: Google-maintained, regularly updated  

## Image Size Comparison

```
distroless/java17                    ~150MB
eclipse-temurin:17-jdk-alpine        ~350MB
eclipse-temurin:17-jdk-debian        ~450MB
openjdk:17-jdk-slim                  ~400MB
```

## Alternative Deployment Options

### 1. **Alpine-Based Image** (Lightweight Alternative)
```dockerfile
FROM eclipse-temurin:17-jdk-alpine
# Smaller than distroless but still has shell/package manager
# Size: ~200MB
```

### 2. **Native Compilation with GraalVM**
```bash
# Compile to native executable (requires GraalVM setup)
# Results in ~50-100MB images with instant startup
mvn clean package -Pnative
```

### 3. **JVM on Kubernetes**
```yaml
# Deploy directly to Kubernetes with distroless image
apiVersion: apps/v1
kind: Deployment
metadata:
  name: microservice
spec:
  replicas: 3
  containers:
  - name: microservice
    image: myregistry.azurecr.io/distroless-microservice:latest
    ports:
    - containerPort: 8080
    livenessProbe:
      httpGet:
        path: /actuator/health
        port: 8080
      initialDelaySeconds: 30
      periodSeconds: 10
```

### 4. **Multi-Architecture Build**
```bash
# Build for multiple platforms
docker buildx build \
  --platform linux/amd64,linux/arm64 \
  -t myregistry.azurecr.io/distroless-microservice:latest \
  --push .
```

## Build Options in pom.xml

### Spring Boot Plugin (Default)
Generates an executable JAR with embedded Tomcat.

### Maven Shade Plugin
Creates a fat JAR with all dependencies bundled.

### Layered JAR
```xml
<configuration>
  <layers>
    <enabled>true</enabled>
  </layers>
</configuration>
```
Use with Docker `COPY --chown` for better caching.

## Performance Tuning

### JVM Options for Containers

```bash
-XX:+UseContainerSupport          # Enable container detection
-XX:MaxRAMPercentage=75.0         # Use 75% of container memory
-XX:+UseG1GC                      # Use G1 garbage collector
-XX:G1HeapRegionSize=16M          # Optimize for small heap
-XX:+ParallelRefProcEnabled       # Parallel GC
-XX:InitialCodeCacheSize=32M      # Reduce startup time
```

## Monitoring & Logging

### View Logs
```bash
docker logs -f <container-id>
```

### Health Endpoint
```bash
curl -s http://localhost:8080/actuator/health | jq .
```

### Metrics (if enabled)
```bash
curl http://localhost:8080/actuator/metrics
```

## Troubleshooting

### Image Build Fails
- Ensure Maven cache is clean: `mvn clean`
- Check Java version: `java -version`
- Verify pom.xml syntax

### Container Won't Start
- Check logs: `docker logs <container-id>`
- Verify port availability: `lsof -i :8080`
- Ensure JAR exists: `docker run -it --rm <image> ls -la /app/`

### Performance Issues
- Monitor container resources: `docker stats`
- Adjust JVM memory: `-XX:MaxRAMPercentage=80.0`
- Enable GC logging for analysis

## Next Steps

1. Customize the REST controller for your business logic
2. Add database connectivity (PostgreSQL, MongoDB, etc.)
3. Implement authentication/authorization
4. Add caching layer (Redis, etc.)
5. Deploy to Kubernetes or Azure Container Instances
6. Set up CI/CD pipeline (GitHub Actions, Azure Pipelines)

## References

- [Spring Boot Documentation](https://spring.io/projects/spring-boot)
- [Distroless Images](https://github.com/GoogleContainerTools/distroless)
- [Docker Best Practices](https://docs.docker.com/develop/dev-best-practices/)
- [Java 17 Features](https://openjdk.org/projects/jdk/17/)
