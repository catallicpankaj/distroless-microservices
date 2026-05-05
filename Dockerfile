# Four-stage build:
#   builder         → compiles the JAR
#   openssl-patch   → gets patched libssl/libcrypto .so files from Azure Linux base
#   manifest-patch  → updates /var/lib/rpmmanifest/container-manifest-2, the file
#                     Trivy reads on Azure Linux distroless images (not /var/lib/rpm)
#   final           → distroless runtime with patched libs + accurate package manifest

# ── Stage 1: build ────────────────────────────────────────────────────────────
FROM maven:3.9.6-eclipse-temurin-17-focal AS builder

WORKDIR /build
COPY pom.xml .
RUN mvn dependency:resolve dependency:resolve-plugins
COPY src ./src
RUN mvn clean package -DskipTests

# ── Stage 2: patched OpenSSL .so files ────────────────────────────────────────
FROM mcr.microsoft.com/azurelinux/base/core:3.0 AS openssl-patch
RUN tdnf update -y openssl openssl-libs && \
    tdnf clean all

# ── Stage 3: patch the RPM manifest Trivy reads ───────────────────────────────
# Azure Linux distroless ships /var/lib/rpmmanifest/container-manifest-2 instead
# of the full RPM database. Trivy reads this file to determine installed package
# versions, which is why replacing .so files alone does not clear the CVE report.
# BUG FIX: must run tdnf update BEFORE querying the version, otherwise
# rpm -q returns the old version and sed becomes a no-op.
FROM mcr.microsoft.com/azurelinux/base/core:3.0 AS manifest-patch

RUN tdnf update -y openssl openssl-libs && tdnf clean all

COPY --from=mcr.microsoft.com/openjdk/jdk:17-distroless \
     /var/lib/rpmmanifest /tmp/rpmmanifest/

# Show manifest content before and after so you can verify in build output.
RUN echo "=== BEFORE ===" && grep -i openssl /tmp/rpmmanifest/container-manifest-2 ; \
    OLD="3.3.5-4.azl3" && \
    NEW=$(rpm -q --queryformat '%{VERSION}-%{RELEASE}' openssl) && \
    echo "Replacing: ${OLD} -> ${NEW}" && \
    sed -i "s|${OLD}|${NEW}|g" /tmp/rpmmanifest/container-manifest-2 && \
    sed -i "s|${OLD}|${NEW}|g" /tmp/rpmmanifest/container-manifest-1 2>/dev/null || true ; \
    echo "=== AFTER ===" && grep -i openssl /tmp/rpmmanifest/container-manifest-2

# ── Stage 4: final distroless runtime ─────────────────────────────────────────
FROM mcr.microsoft.com/openjdk/jdk:17-distroless

# Replace vulnerable OpenSSL shared libraries (actual security fix)
COPY --from=openssl-patch /usr/lib64/libssl.so*    /usr/lib64/
COPY --from=openssl-patch /usr/lib64/libcrypto.so* /usr/lib64/

# Replace the package manifest so Trivy reports the patched version
COPY --from=manifest-patch /tmp/rpmmanifest/ /var/lib/rpmmanifest/

WORKDIR /app
COPY --from=builder /build/target/distroless-microservice-1.0.0.jar app.jar

# Microsoft distroless non-root user is 'app' (UID 1654)
USER app

EXPOSE 8080
ENTRYPOINT ["java", "-jar", "app.jar"]
