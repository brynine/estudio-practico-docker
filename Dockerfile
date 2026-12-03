
# ETAPA 1: COMPILAR SPRING BOOT
FROM maven:3.9.16-eclipse-temurin-21 AS build

WORKDIR /app

# Copiar primero las dependencias
COPY pom.xml .

RUN mvn -B dependency:go-offline

# Copiar el codigo fuente
COPY src ./src

# Compilar la aplicacion
RUN mvn -B clean package -DskipTests


# ETAPA 2: IMAGEN FINAL
FROM postgres:16.16-trixie


ENV POSTGRES_DB=inventario \
    POSTGRES_USER=inventario \
    POSTGRES_PASSWORD=inventario123 \
    SPRING_DATASOURCE_URL=jdbc:postgresql://127.0.0.1:5432/inventario \
    SPRING_DATASOURCE_USERNAME=inventario \
    SPRING_DATASOURCE_PASSWORD=inventario123


# Instalar Java 21, Nginx, Supervisor y Curl
RUN apt-get update && apt-get install -y --no-install-recommends \
    openjdk-21-jre-headless \
    nginx \
    supervisor \
    curl \
    && rm -rf /var/lib/apt/lists/* \
    && rm -f /etc/nginx/sites-enabled/default

# Directorio de la aplicacion
WORKDIR /opt/inventario

# Copiar el JAR generado por Maven
COPY --from=build /app/target/inventario-1.0.0.jar ./app.jar

# Copiar configuracion de Nginx
COPY nginx.conf /etc/nginx/conf.d/default.conf

# Reemplazar configuracion de Supervisor
COPY supervisord.conf /etc/supervisor/supervisord.conf

# Puerto de entrada
EXPOSE 80

# Iniciar los servicios
ENTRYPOINT ["/usr/bin/supervisord", "-n", "-c", "/etc/supervisor/supervisord.conf"]