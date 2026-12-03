# Guía completa de la práctica: Dockerizar un catálogo de inventario

> Guía basada en la práctica realizada en Windows PowerShell con una API Spring Boot, PostgreSQL, Nginx y Supervisor dentro de **una sola imagen y un solo contenedor**, tal como solicita el enunciado.
>
> **Importante:** esta configuración reproduce el requisito académico de ejecutar varios servicios en un único contenedor. En un despliegue real normalmente se recomienda separar la API, la base de datos y el servidor web en contenedores independientes. Las contraseñas incluidas en esta guía son exclusivamente de demostración y no deben reutilizarse en sistemas reales.

---

## 1. Objetivo de la práctica

Construir una imagen Docker que permita ejecutar una aplicación REST de inventario desarrollada con Spring Boot. La imagen integra:

- **Nginx:** recibe las peticiones por el puerto 80 y las reenvía a Spring Boot.
- **Spring Boot:** ejecuta la API REST en el puerto 5000.
- **PostgreSQL:** almacena los productos en el puerto interno 5432.
- **Supervisor:** inicia y vigila los tres procesos anteriores.
- **Volumen Docker:** conserva los datos de PostgreSQL aunque el contenedor se detenga o se elimine.

La imagen se publica en Docker Hub y se comprueba que puede descargarse y ejecutarse sin acceder al código fuente.

## 2. Datos reales del proyecto

| Elemento                              | Valor                            |
| ------------------------------------- | -------------------------------- |
| Proyecto Maven                        | `inventario`                     |
| Versión del proyecto                  | `1.0.0`                          |
| Spring Boot                           | `3.3.2`                          |
| Java                                  | `21`                             |
| Puerto de Spring Boot                 | `5000`                           |
| Puerto de Nginx dentro del contenedor | `80`                             |
| Puerto publicado en Windows           | `8080`                           |
| PostgreSQL                            | `16`                             |
| Base de datos                         | `inventario`                     |
| Usuario de base de datos              | `inventario`                     |
| Volumen                               | `inventario_datos`               |
| Imagen local                          | `inventario:1.0`                 |
| Imagen publicada                      | `brynine/inventario:1.0`         |
| Etiqueta adicional                    | `brynine/inventario:latest`      |
| Endpoint de salud                     | `/health`                        |
| CRUD                                  | `/productos` y `/productos/{id}` |

### 2.1. Arquitectura y flujo de las solicitudes

```text
Navegador / cliente HTTP
        |
        | http://localhost:8080
        v
Puerto 8080 de Windows
        |
        | mapeo Docker 8080:80
        v
Nginx (puerto 80 dentro del contenedor)
        |
        | proxy_pass a 127.0.0.1:5000
        v
Spring Boot / Tomcat (puerto 5000)
        |
        | JDBC
        v
PostgreSQL (127.0.0.1:5432)
        |
        v
Volumen inventario_datos
```

El puerto 5432 no se publica en Windows. Nginx es la entrada HTTP expuesta al equipo anfitrión.

## 3. Requisitos previos

- Windows con PowerShell.
- Docker Desktop instalado y en ejecución usando contenedores Linux.
- Git instalado, si se desea publicar el código en GitHub.
- Cuenta de Docker Hub.
- Archivo `app.zip` proporcionado por el docente.
- Conexión a Internet para descargar imágenes y dependencias Maven.

Comprobar Docker:

```powershell
docker version
docker info
```

Comprobar Git:

```powershell
git --version
```

Si Docker no responde, abrir Docker Desktop y esperar a que el motor esté iniciado.

## 4. Preparar y extraer el proyecto

### 4.1. Crear la carpeta de trabajo

```powershell
mkdir C:\examen-docker
cd C:\examen-docker
```

### 4.2. Comprobar dónde está el ZIP

```powershell
Get-ChildItem "$HOME\Downloads" -Filter *.zip
```

Si `app.zip` está en Descargas:

```powershell
Expand-Archive -LiteralPath "$HOME\Downloads\app.zip" -DestinationPath "C:\examen-docker" -Force
```

Si está en otra carpeta, reemplazar la ruta por la ubicación real del archivo.

### 4.3. Revisar la extracción

```powershell
Get-ChildItem -Recurse
```

La estructura principal debe ser similar a:

```text
C:\examen-docker\
└── app\
    ├── pom.xml
    └── src\
        └── main\
            ├── java\
            │   └── com\distribuidos\inventario\
            │       ├── InventarioApplication.java
            │       ├── controller\
            │       │   ├── HealthController.java
            │       │   └── ProductoController.java
            │       ├── model\
            │       │   └── Producto.java
            │       └── repository\
            │           └── ProductoRepository.java
            └── resources\
                └── application.properties
```

La carpeta `__MACOSX` y los archivos `.DS_Store` que a veces vienen en ZIP creados en macOS no son necesarios para compilar.

### 4.4. Entrar a la carpeta de la aplicación

```powershell
cd C:\examen-docker\app
```

### 4.5. Revisar la versión de Java y el proyecto

```powershell
Get-Content .\pom.xml
```

Buscar la versión de Java:

```powershell
Select-String -Path .\pom.xml -Pattern 'java.version|maven.compiler'
```

En este proyecto se encontró:

```xml
<java.version>21</java.version>
```

Por eso se usa Java 21 tanto para compilar como para ejecutar la aplicación.

Revisar la configuración original:

```powershell
Get-Content .\src\main\resources\application.properties
```

Revisar las rutas del CRUD:

```powershell
Get-Content .\src\main\java\com\distribuidos\inventario\controller\ProductoController.java
Get-Content .\src\main\java\com\distribuidos\inventario\controller\HealthController.java
Get-Content .\src\main\java\com\distribuidos\inventario\model\Producto.java
```

En el código entregado, el modelo `Producto` contiene `id`, `nombre`, `precio`, `stock` y `creado`. El controlador utiliza `/productos` para el CRUD y `/health` para comprobar el estado.

## 5. Modificar Maven para utilizar PostgreSQL

El proyecto original tenía H2 como base de datos. Para cumplir el enunciado, se reemplaza la dependencia H2 por el controlador PostgreSQL.

Abrir:

```powershell
notepad .\pom.xml
```

En el archivo, quitar esta dependencia original:

```xml
<dependency>
    <groupId>com.h2database</groupId>
    <artifactId>h2</artifactId>
    <scope>runtime</scope>
</dependency>
```

Y agregar:

```xml
<!-- Controlador JDBC para PostgreSQL -->
<dependency>
    <groupId>org.postgresql</groupId>
    <artifactId>postgresql</artifactId>
    <scope>runtime</scope>
</dependency>
```

Mantener Java 21 y las demás dependencias del proyecto.

### 5.1. `pom.xml` completo de referencia para este proyecto

Si se necesita reconstruir el archivo completo, su contenido es:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<project xmlns="http://maven.apache.org/POM/4.0.0"
         xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
         xsi:schemaLocation="http://maven.apache.org/POM/4.0.0
                             https://maven.apache.org/xsd/maven-4.0.0.xsd">
    <modelVersion>4.0.0</modelVersion>

    <parent>
        <groupId>org.springframework.boot</groupId>
        <artifactId>spring-boot-starter-parent</artifactId>
        <version>3.3.2</version>
    </parent>

    <groupId>com.distribuidos</groupId>
    <artifactId>inventario</artifactId>
    <version>1.0.0</version>
    <packaging>jar</packaging>

    <properties>
        <java.version>21</java.version>
    </properties>

    <dependencies>
        <!-- API REST -->
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-web</artifactId>
        </dependency>

        <!-- JPA e Hibernate -->
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-data-jpa</artifactId>
        </dependency>

        <!-- Controlador PostgreSQL -->
        <dependency>
            <groupId>org.postgresql</groupId>
            <artifactId>postgresql</artifactId>
            <scope>runtime</scope>
        </dependency>

        <!-- Validaciones -->
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-validation</artifactId>
        </dependency>
    </dependencies>

    <build>
        <plugins>
            <plugin>
                <groupId>org.springframework.boot</groupId>
                <artifactId>spring-boot-maven-plugin</artifactId>
            </plugin>
        </plugins>
    </build>
</project>
```

Guardar y cerrar el Bloc de notas.

Comprobar la dependencia:

```powershell
Select-String -Path .\pom.xml -Pattern 'postgresql|h2|java.version'
```

Debe aparecer PostgreSQL y Java 21. No debe aparecer H2.

## 6. Configurar Spring Boot

Abrir:

```powershell
notepad .\src\main\resources\application.properties
```

Reemplazar su contenido por:

```properties
# Puerto de Spring Boot
server.port=5000

# Conexion con PostgreSQL
spring.datasource.url=${SPRING_DATASOURCE_URL:jdbc:postgresql://127.0.0.1:5432/inventario}
spring.datasource.username=${SPRING_DATASOURCE_USERNAME:inventario}
spring.datasource.password=${SPRING_DATASOURCE_PASSWORD:inventario123}
spring.datasource.driver-class-name=org.postgresql.Driver

# Configuracion JPA
spring.jpa.hibernate.ddl-auto=update
spring.jpa.show-sql=false

# Formato de fechas
spring.jackson.serialization.write-dates-as-timestamps=false
```

Guardar y cerrar.

Explicación:

- `server.port=5000`: Spring Boot escucha dentro del contenedor en el puerto 5000.
- `spring.datasource.url`: dirección de PostgreSQL. Los dos procesos están en el mismo contenedor, por eso se utiliza `127.0.0.1`.
- `spring.datasource.username` y `spring.datasource.password`: credenciales de conexión.
- `spring.jpa.hibernate.ddl-auto=update`: Hibernate actualiza la estructura de tablas según las entidades.
- Las expresiones `${VARIABLE:valor}` permiten tomar una variable de entorno y utilizar el valor indicado como predeterminado si no está definida.

## 7. Crear los archivos Docker

Todos los archivos siguientes se crean en `C:\examen-docker\app`, al mismo nivel que `pom.xml`.

### 7.1. Crear `Dockerfile`

Abrir el Bloc de notas:

```powershell
notepad Dockerfile
```

**Contenido final utilizado para publicar la imagen de demostración:**

```dockerfile
# ETAPA 1: COMPILAR SPRING BOOT
FROM maven:3.9.16-eclipse-temurin-21 AS build

WORKDIR /app

# Copiar primero las dependencias para aprovechar la cache
COPY pom.xml .
RUN mvn -B dependency:go-offline

# Copiar el codigo fuente
COPY src ./src

# Compilar la aplicacion
RUN mvn -B clean package -DskipTests


# ETAPA 2: IMAGEN FINAL
FROM postgres:16.16-trixie

# Configuracion de PostgreSQL y Spring Boot
# ATENCION: credenciales exclusivamente de demostracion academica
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

# Copiar configuracion de Supervisor
COPY supervisord.conf /etc/supervisor/supervisord.conf

# Publicar solamente la entrada HTTP de Nginx
EXPOSE 80

# Supervisor inicia y vigila los tres procesos
ENTRYPOINT ["/usr/bin/supervisord", "-n", "-c", "/etc/supervisor/supervisord.conf"]
```

Guardar y cerrar.

Explicación de las instrucciones principales:

- `FROM ... AS build`: primera etapa con Maven y Java 21 para compilar.
- `WORKDIR`: establece el directorio de trabajo.
- `COPY pom.xml .` y `RUN mvn dependency:go-offline`: descarga primero las dependencias. Si el código cambia pero el POM no, Docker puede aprovechar la caché.
- `COPY src ./src`: copia el código fuente.
- `RUN mvn -B clean package -DskipTests`: genera el JAR sin ejecutar las pruebas automatizadas.
- `FROM postgres:16.16-trixie`: comienza la imagen final utilizando PostgreSQL.
- `apt-get install`: instala Java 21, Nginx, Supervisor y Curl.
- `COPY --from=build`: copia el JAR desde la etapa de compilación sin copiar Maven ni el código fuente completo.
- `EXPOSE 80`: documenta el puerto HTTP de Nginx.
- `ENTRYPOINT`: inicia Supervisor como proceso principal del contenedor.

### 7.2. Crear `nginx.conf`

```powershell
notepad nginx.conf
```

Contenido:

```nginx
server {
    listen 80;
    server_name _;

    location / {
        proxy_pass http://127.0.0.1:5000;

        proxy_http_version 1.1;

        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
```

Guardar y cerrar.

Nginx escucha en el puerto 80 y reenvía las solicitudes a Spring Boot en `127.0.0.1:5000`. Por eso el navegador utiliza el puerto publicado 8080, no el 5000.

### 7.3. Crear `supervisord.conf`

```powershell
notepad supervisord.conf
```

Contenido final utilizado:

```ini
[unix_http_server]
file=/tmp/supervisor.sock
chmod=0700

[supervisord]
nodaemon=true
logfile=/dev/null
pidfile=/tmp/supervisord.pid
childlogdir=/tmp

[rpcinterface:supervisor]
supervisor.rpcinterface_factory=supervisor.rpcinterface:make_main_rpcinterface

[supervisorctl]
serverurl=unix:///tmp/supervisor.sock


[program:postgres]
command=/usr/local/bin/docker-entrypoint.sh postgres -c listen_addresses=127.0.0.1
priority=10
autostart=true
autorestart=true
startsecs=5
stopwaitsecs=60
stdout_logfile=/dev/fd/1
stdout_logfile_maxbytes=0
stderr_logfile=/dev/fd/2
stderr_logfile_maxbytes=0


[program:api]
command=/bin/bash -c "until pg_isready -h 127.0.0.1 -p 5432 -U inventario -d inventario; do sleep 1; done; exec java -jar /opt/inventario/app.jar"
priority=20
autostart=true
autorestart=true
startsecs=10
startretries=30
stdout_logfile=/dev/fd/1
stdout_logfile_maxbytes=0
stderr_logfile=/dev/fd/2
stderr_logfile_maxbytes=0


[program:nginx]
command=/bin/bash -c "until curl -fsS http://127.0.0.1:5000/health > /dev/null; do sleep 1; done; exec nginx -g 'daemon off;'"
priority=30
autostart=true
autorestart=true
startsecs=3
startretries=30
stdout_logfile=/dev/fd/1
stdout_logfile_maxbytes=0
stderr_logfile=/dev/fd/2
stderr_logfile_maxbytes=0
```

Guardar y cerrar.

Explicación:

- `program:postgres`: inicia PostgreSQL utilizando el script oficial de la imagen.
- `program:api`: espera a que `pg_isready` confirme que PostgreSQL acepta conexiones. Después ejecuta el JAR.
- `program:nginx`: espera hasta que `http://127.0.0.1:5000/health` responda correctamente. Después inicia Nginx en primer plano.
- `autorestart=true`: Supervisor intenta reiniciar un proceso que termina inesperadamente.
- Los registros se envían a la salida estándar y de error del contenedor, por lo que se pueden consultar con `docker logs`.

Los primeros intentos de `curl` o `pg_isready` pueden mostrar que la conexión todavía no está disponible. Es normal durante el arranque: los bucles de espera permiten que cada servicio espere a que su dependencia esté lista.

### 7.4. Crear `.dockerignore`

```powershell
notepad .dockerignore
```

Contenido:

```text
.git
.gitignore
.vscode
.idea
target
data/
__MACOSX/
.DS_Store
.env
*.log
```

Guardar y cerrar.

Este archivo evita enviar al contexto de construcción archivos innecesarios, datos locales, registros y configuración local.

## 8. Revisar los archivos antes de construir

Ejecutar:

```powershell
Get-ChildItem -Force
```

La estructura debe incluir:

```text
app/
├── .dockerignore
├── Dockerfile
├── nginx.conf
├── supervisord.conf
├── pom.xml
└── src/
    └── main/
        ├── java/
        └── resources/
            └── application.properties
```

Revisar el Dockerfile:

```powershell
Get-Content .\Dockerfile
```

Revisar Nginx:

```powershell
Get-Content .\nginx.conf
```

Revisar Supervisor:

```powershell
Get-Content .\supervisord.conf
```

Revisar `.dockerignore`:

```powershell
Get-Content .\.dockerignore
```

**Comprobar que el archivo se llame exactamente `Dockerfile`, sin extensión `.txt`.**

## 9. Construir la imagen

Desde `C:\examen-docker\app`:

```powershell
docker build -t inventario:1.0 .
```

El punto final `.` indica que el contexto de construcción es la carpeta actual.

La construcción realiza estas tareas:

1. Descarga la imagen de Maven con Java 21, si no está disponible.
2. Copia `pom.xml` y descarga las dependencias.
3. Copia el código fuente.
4. Compila el JAR.
5. Descarga la imagen PostgreSQL.
6. Instala Java 21, Nginx, Supervisor y Curl.
7. Copia el JAR y las configuraciones.
8. Genera `inventario:1.0`.

Comprobar la imagen:

```powershell
docker images
```

Inspeccionar la imagen:

```powershell
docker image inspect inventario:1.0
```

Consultar las variables de entorno que contiene:

```powershell
docker image inspect inventario:1.0 --format '{{range .Config.Env}}{{println .}}{{end}}'
```

Consultar el historial de instrucciones:

```powershell
docker history inventario:1.0
```

## 10. Crear el volumen de PostgreSQL

```powershell
docker volume create inventario_datos
```

Listar los volúmenes:

```powershell
docker volume ls
```

Inspeccionar el volumen:

```powershell
docker volume inspect inventario_datos
```

El volumen se monta en `/var/lib/postgresql/data`, que es la ubicación de datos de PostgreSQL utilizada por esta imagen de PostgreSQL 16.

**No borrar este volumen durante las pruebas de persistencia.** Si se elimina, también se elimina la información guardada en él.

## 11. Ejecutar la imagen

Antes de crear el contenedor, comprobar si ya existe uno con el nombre `inventario`:

```powershell
docker ps -a --filter "name=inventario"
```

Si existe el contenedor de una ejecución anterior y se necesita reemplazarlo:

```powershell
docker stop inventario
docker rm inventario
```

Si no existe, no ejecutar esos dos comandos; continuar directamente.

Ejecutar la aplicación:

```powershell
docker run -d --name inventario --restart unless-stopped -p 8080:80 -v inventario_datos:/var/lib/postgresql/data inventario:1.0
```

Significado:

| Parámetro                                      | Significado                                                                     |
| ---------------------------------------------- | ------------------------------------------------------------------------------- |
| `-d`                                           | Ejecuta el contenedor en segundo plano.                                         |
| `--name inventario`                            | Asigna el nombre `inventario`.                                                  |
| `--restart unless-stopped`                     | Reinicia el contenedor automáticamente, salvo que se haya detenido manualmente. |
| `-p 8080:80`                                   | Publica el puerto 80 del contenedor en el puerto 8080 de Windows.               |
| `-v inventario_datos:/var/lib/postgresql/data` | Monta el volumen para conservar PostgreSQL.                                     |
| `inventario:1.0`                               | Imagen que se ejecuta.                                                          |

Como las credenciales de demostración están configuradas en la versión publicada de la imagen, este comando no necesita opciones `-e` adicionales.

Esperar al arranque:

```powershell
Start-Sleep -Seconds 15
```

El tiempo de espera es orientativo. La comprobación real se hace con el estado de los servicios y el endpoint de salud.

## 12. Comprobar el funcionamiento

### 12.1. Ver contenedores activos

```powershell
docker ps
```

Ver todos, incluidos los detenidos:

```powershell
docker ps -a
```

### 12.2. Consultar los registros

```powershell
docker logs inventario
```

Seguir los registros en tiempo real:

```powershell
docker logs -f inventario
```

Para salir de la visualización sin detener el contenedor, presionar `Ctrl + C`.

### 12.3. Revisar Supervisor

```powershell
docker exec inventario supervisorctl status
```

El resultado esperado es similar a:

```text
api       RUNNING
nginx     RUNNING
postgres  RUNNING
```

### 12.4. Revisar PostgreSQL

```powershell
docker exec inventario pg_isready -U inventario -d inventario
```

Respuesta esperada:

```text
/var/run/postgresql:5432 - accepting connections
```

### 12.5. Comprobar Nginx

```powershell
docker exec inventario nginx -t
```

### 12.6. Probar Spring Boot directamente desde el contenedor

```powershell
docker exec inventario curl -i http://127.0.0.1:5000/health
```

### 12.7. Probar el endpoint a través de Nginx

```powershell
curl.exe -i http://localhost:8080/health
```

La respuesta real obtenida en la práctica fue HTTP 200 y un JSON similar a:

```json
{
  "servicio": "inventario-api",
  "status": "ok"
}
```

También se puede abrir en el navegador:

```text
http://localhost:8080/health
```

## 13. Probar el CRUD de productos

El controlador real define:

| Método | Ruta              | Operación               |
| ------ | ----------------- | ----------------------- |
| GET    | `/productos`      | Listar productos.       |
| GET    | `/productos/{id}` | Consultar un producto.  |
| POST   | `/productos`      | Crear un producto.      |
| PUT    | `/productos/{id}` | Actualizar un producto. |
| DELETE | `/productos/{id}` | Eliminar un producto.   |

El modelo utiliza los campos `nombre`, `precio` y `stock`. El identificador `id` se genera automáticamente y `creado` se asigna al crear el registro.

### 13.1. Crear el archivo JSON de prueba

```powershell
Set-Content -Path .\producto.json -Value '{"nombre":"Teclado","precio":25.50,"stock":10}' -Encoding ASCII
```

Verificar el contenido:

```powershell
Get-Content .\producto.json
```

### 13.2. Crear un producto (POST)

```powershell
curl.exe -i -X POST "http://localhost:8080/productos" -H "Content-Type: application/json" --data-binary "@producto.json"
```

Resultado esperado: `HTTP/1.1 201` y el producto creado con un `id`.

### 13.3. Listar productos (GET)

```powershell
curl.exe -i http://localhost:8080/productos
```

### 13.4. Consultar por identificador

```powershell
curl.exe -i http://localhost:8080/productos/1
```

Reemplazar `1` por el identificador que devolvió el POST.

### 13.5. Actualizar (PUT)

Cambiar los datos del JSON:

```powershell
Set-Content -Path .\producto.json -Value '{"nombre":"Teclado Mecanico","precio":35.50,"stock":8}' -Encoding ASCII
```

Enviar la actualización:

```powershell
curl.exe -i -X PUT "http://localhost:8080/productos/1" -H "Content-Type: application/json" --data-binary "@producto.json"
```

Reemplazar `1` por el ID real.

Comprobar:

```powershell
curl.exe -i http://localhost:8080/productos
```

### 13.6. Eliminar (DELETE)

```powershell
curl.exe -i -X DELETE http://localhost:8080/productos/1
```

Comprobar que ya no aparezca:

```powershell
curl.exe -i http://localhost:8080/productos
```

La respuesta de listado debe ser `[]` si no quedan otros productos.

## 14. Comprobar la persistencia

### 14.1. Crear un registro que debe conservarse

```powershell
Set-Content -Path .\producto.json -Value '{"nombre":"Producto Persistente","precio":50,"stock":20}' -Encoding ASCII
```

```powershell
curl.exe -i -X POST "http://localhost:8080/productos" -H "Content-Type: application/json" --data-binary "@producto.json"
```

Listar:

```powershell
curl.exe http://localhost:8080/productos
```

En la prueba realizada, se creó `Producto Persistente` con ID 2.

### 14.2. Detener e iniciar el mismo contenedor

```powershell
docker stop inventario
docker start inventario
```

Esperar y comprobar:

```powershell
Start-Sleep -Seconds 15
docker exec inventario supervisorctl status
curl.exe http://localhost:8080/productos
```

El registro debe seguir apareciendo.

### 14.3. Eliminar el contenedor y crearlo de nuevo usando el mismo volumen

Detener y eliminar únicamente el contenedor:

```powershell
docker stop inventario
docker rm inventario
```

Comprobar que el contenedor ya no existe:

```powershell
docker ps -a --filter "name=inventario"
```

**No ejecutar `docker volume rm inventario_datos`.**

Crear un contenedor nuevo con la misma imagen y el mismo volumen:

```powershell
docker run -d --name inventario --restart unless-stopped -p 8080:80 -v inventario_datos:/var/lib/postgresql/data inventario:1.0
```

Esperar y comprobar:

```powershell
Start-Sleep -Seconds 15
docker ps
docker exec inventario supervisorctl status
curl.exe -i http://localhost:8080/health
curl.exe -i http://localhost:8080/productos
```

En la práctica, `Producto Persistente` siguió apareciendo después de eliminar el contenedor y crear otro. Esa es la evidencia de que los datos pertenecen al volumen y no al ciclo de vida del contenedor.

## 15. Publicar la imagen en Docker Hub

La cuenta utilizada en esta práctica es `brynine`.

### 15.1. Iniciar sesión

```powershell
docker login
```

La práctica devolvió `Login Succeeded`.

Si se necesita cambiar de cuenta:

```powershell
docker logout
docker login
```

### 15.2. Etiquetar la imagen

```powershell
docker tag inventario:1.0 brynine/inventario:1.0
docker tag inventario:1.0 brynine/inventario:latest
```

Comprobar:

```powershell
docker images
```

Las etiquetas `brynine/inventario:1.0` y `brynine/inventario:latest` apuntan a la misma imagen y comparten el mismo IMAGE ID. `docker tag` no construye una segunda imagen.

### 15.3. Publicar

```powershell
docker push brynine/inventario:1.0
docker push brynine/inventario:latest
```

En la práctica, ambos `push` finalizaron correctamente y compartieron el mismo digest.

### 15.4. Revisar el repositorio

Abrir:

```text
https://hub.docker.com/r/brynine/inventario
```

Comprobar que el repositorio tenga visibilidad **Public** si el docente debe descargarlo sin iniciar sesión.

Añadir una descripción que explique:

- Para qué sirve la aplicación.
- Qué servicios contiene.
- Qué puerto se utiliza.
- Cómo ejecutar la imagen.
- Qué rutas tiene la API.
- Cómo montar el volumen para conservar datos.
- Que las credenciales incluidas son únicamente para demostración.

## 16. Simular la descarga desde Docker Hub

Para demostrar que la imagen no depende de la imagen local original, primero se elimina el contenedor y las etiquetas locales. El volumen se conserva.

```powershell
docker stop inventario
docker rm inventario
```

Eliminar las etiquetas locales de esta imagen:

```powershell
docker rmi inventario:1.0 brynine/inventario:1.0 brynine/inventario:latest
```

Si Docker dice que una imagen está siendo utilizada, comprobar si queda algún contenedor creado a partir de ella y eliminar ese contenedor antes de volver a ejecutar `docker rmi`.

Descargar desde Docker Hub:

```powershell
docker pull brynine/inventario:1.0
```

Ejecutar la imagen descargada:

```powershell
docker run -d --name inventario --restart unless-stopped -p 8080:80 -v inventario_datos:/var/lib/postgresql/data brynine/inventario:1.0
```

Comprobar:

```powershell
Start-Sleep -Seconds 15
docker ps
docker logs inventario
docker exec inventario supervisorctl status
curl.exe -i http://localhost:8080/health
curl.exe -i http://localhost:8080/productos
```

Si el repositorio es público, Docker puede descargarlo sin que otra persona tenga el código fuente del proyecto.

## 17. Comandos Docker de consulta y administración

| Comando                                       | Función                                                                                |
| --------------------------------------------- | -------------------------------------------------------------------------------------- |
| `docker version`                              | Muestra las versiones de cliente y servidor.                                           |
| `docker info`                                 | Muestra información del motor Docker.                                                  |
| `docker images`                               | Lista las imágenes locales.                                                            |
| `docker image inspect inventario:1.0`         | Muestra los detalles de una imagen.                                                    |
| `docker history inventario:1.0`               | Muestra las capas e instrucciones de la imagen.                                        |
| `docker build -t inventario:1.0 .`            | Construye la imagen.                                                                   |
| `docker run ...`                              | Crea y ejecuta un contenedor.                                                          |
| `docker ps`                                   | Muestra contenedores en ejecución.                                                     |
| `docker ps -a`                                | Muestra todos los contenedores.                                                        |
| `docker logs inventario`                      | Muestra los registros del contenedor.                                                  |
| `docker logs -f inventario`                   | Sigue los registros.                                                                   |
| `docker exec -it inventario bash`             | Abre una terminal dentro del contenedor.                                               |
| `docker exec inventario supervisorctl status` | Muestra el estado de los procesos.                                                     |
| `docker stop inventario`                      | Detiene el contenedor.                                                                 |
| `docker start inventario`                     | Inicia un contenedor ya creado.                                                        |
| `docker restart inventario`                   | Reinicia el contenedor.                                                                |
| `docker rm inventario`                        | Elimina el contenedor.                                                                 |
| `docker rmi inventario:1.0`                   | Elimina una etiqueta/imagen local si no está en uso.                                   |
| `docker volume create inventario_datos`       | Crea el volumen.                                                                       |
| `docker volume ls`                            | Lista volúmenes.                                                                       |
| `docker volume inspect inventario_datos`      | Inspecciona un volumen.                                                                |
| `docker volume rm inventario_datos`           | Elimina el volumen y sus datos; utilizar solo cuando se quiera borrar esa información. |
| `docker stats`                                | Muestra consumo de recursos.                                                           |
| `docker system df`                            | Muestra uso de espacio de Docker.                                                      |

### 17.1. Comandos dentro del contenedor

Entrar:

```powershell
docker exec -it inventario bash
```

Dentro del contenedor:

```bash
ps aux
supervisorctl status
pg_isready -U inventario -d inventario
nginx -t
curl -i http://127.0.0.1:5000/health
psql -U inventario -d inventario
```

Dentro de `psql`:

```sql
\dt
SELECT * FROM productos;
\q
```

Salir del contenedor:

```bash
exit
```

## 18. Errores que aparecieron y cómo solucionarlos

Esta sección registra los problemas que aparecieron durante la práctica y otros errores comunes directamente relacionados con estos pasos.

### Error 1. `Expand-Archive`: el archivo ZIP no existe

Mensaje observado:

```text
La ruta de acceso "C:\Users\...\Downloads\app.zip" no existe o no es una ruta válida.
```

Causa: el archivo no está en la ruta que se escribió.

Solución: localizar el archivo:

```powershell
Get-ChildItem "$HOME\Downloads" -Filter *.zip
```

Después utilizar la ruta real en `Expand-Archive`:

```powershell
Expand-Archive -LiteralPath "RUTA_REAL\app.zip" -DestinationPath "C:\examen-docker" -Force
```

### Error 2. Docker no encuentra el Dockerfile

Mensaje observado:

```text
failed to read dockerfile: open Dockerfile: no such file or directory
```

Causa: el Bloc de notas había creado `Dockerfile.txt` en lugar de `Dockerfile`.

Solución:

```powershell
Get-ChildItem -Force
Rename-Item .\Dockerfile.txt Dockerfile
```

Comprobar:

```powershell
Get-ChildItem -Force
```

El archivo debe llamarse exactamente `Dockerfile`, sin `.txt`.

### Error 3. Error de análisis del Dockerfile: `unknown instruction`

Mensaje observado:

```text
Dockerfile:27
unknown instruction: SPRING_DATASOURCE_URL=jdbc:postgresql://127.0.0.1:5432/inventario
```

Causa: se editó incorrectamente el bloque `ENV` y quedaron líneas de variables fuera de la instrucción.

Solución: reemplazar el bloque `ENV` completo. Cada línea debe continuar la instrucción anterior con `\`, salvo la última:

```dockerfile
ENV POSTGRES_DB=inventario \
    POSTGRES_USER=inventario \
    POSTGRES_PASSWORD=inventario123 \
    SPRING_DATASOURCE_URL=jdbc:postgresql://127.0.0.1:5432/inventario \
    SPRING_DATASOURCE_USERNAME=inventario \
    SPRING_DATASOURCE_PASSWORD=inventario123
```

No dejar variables sueltas debajo de `ENV`.

### Error 4. `docker image inspect`: no existe la imagen

Mensaje observado:

```text
Error response from daemon: No such image: inventario:1.0
```

Causa: la construcción anterior había fallado. Docker no había creado una nueva imagen.

Solución: corregir el Dockerfile y conseguir primero una construcción exitosa:

```powershell
docker build -t inventario:1.0 .
docker images
docker image inspect inventario:1.0
```

### Error 5. El Bloc de notas crea `.txt`

Cuando se usa `notepad Dockerfile`, Windows puede terminar guardando `Dockerfile.txt`, dependiendo de cómo se guarde el archivo.

Solución: al guardar, seleccionar **Todos los archivos** y escribir `Dockerfile` entre comillas, o renombrar:

```powershell
Rename-Item .\Dockerfile.txt Dockerfile
```

Para archivos que empiezan con punto, como `.dockerignore`, comprobar con:

```powershell
Get-ChildItem -Force
```

### Error 6. Advertencia `SecretsUsedInArgOrEnv`

Docker mostró advertencias para `POSTGRES_PASSWORD` y `SPRING_DATASOURCE_PASSWORD` al incluirlas en `ENV`.

Causa: Docker advierte que las contraseñas incluidas en la configuración de una imagen se pueden inspeccionar y no deben considerarse secretas.

En esta práctica se incluyeron credenciales públicas de demostración para cumplir el requisito de ejecutar la imagen sin configuración adicional. No utilizar credenciales reales.

En un entorno real, pasar credenciales mediante un mecanismo seguro, variables de entorno configuradas en el despliegue o Docker secrets, y evitar incluirlas en una imagen pública.

### Error 7. `curl` falla al inicio, pero después responde

Ejemplos de mensajes durante el arranque:

```text
curl: (7) Failed to connect to 127.0.0.1 port 5000
127.0.0.1:5432 - no response
```

Causa: PostgreSQL y Spring Boot todavía están iniciando.

Solución: los comandos de Supervisor esperan a que PostgreSQL y `/health` estén disponibles. Revisar:

```powershell
Start-Sleep -Seconds 15
docker logs inventario
docker exec inventario supervisorctl status
curl.exe -i http://localhost:8080/health
```

No evaluar el sistema únicamente por los primeros mensajes del log; comprobar el estado final.

### Error 8. Supervisor informa que se está ejecutando como root

Mensaje observado:

```text
CRIT Supervisor is running as root. Privileges were not dropped because no user is specified in the config file.
```

Causa: Supervisor se ejecuta como proceso principal con permisos de administrador y no se especificó un usuario global en su configuración.

En la práctica, los servicios llegaron a estado `RUNNING` y funcionaron. Es una advertencia de configuración, no fue el motivo de un fallo de arranque. Para un despliegue real se debe diseñar la ejecución con usuarios y permisos mínimos. Esta solución de varios procesos dentro de un contenedor es una adaptación al requisito académico.

### Error 9. `docker run` dice que el nombre ya está en uso

Causa: existe un contenedor llamado `inventario`, incluso si está detenido.

Comprobar:

```powershell
docker ps -a --filter "name=inventario"
```

Si se desea reemplazarlo:

```powershell
docker stop inventario
docker rm inventario
```

Después volver a ejecutar `docker run`.

### Error 10. El puerto 8080 ya está ocupado

Causa: otro proceso o contenedor está utilizando el puerto 8080 de Windows.

Comprobar los contenedores:

```powershell
docker ps
```

Se puede detener el contenedor que ocupa el puerto o publicar otro puerto del equipo anfitrión, por ejemplo:

```powershell
docker run -d --name inventario -p 8081:80 -v inventario_datos:/var/lib/postgresql/data inventario:1.0
```

En ese caso se accede mediante `http://localhost:8081`.

### Error 11. PostgreSQL no acepta las credenciales después de reutilizar un volumen

Causa: las variables `POSTGRES_USER` y `POSTGRES_PASSWORD` se utilizan para inicializar una base de datos vacía. Si el volumen ya contiene un clúster inicializado, cambiar esas variables en un nuevo `docker run` no cambia automáticamente el usuario ni su contraseña dentro de PostgreSQL.

Solución: mantener las credenciales que se utilizaron la primera vez o cambiar la contraseña dentro de PostgreSQL de forma controlada. No eliminar el volumen como primera solución, porque se perderían los datos.

### Error 12. Se reconstruyó la imagen, pero el contenedor sigue usando la anterior

Causa: un contenedor existente no se actualiza automáticamente cuando se ejecuta `docker build` con la misma etiqueta.

Solución: reconstruir y recrear el contenedor, conservando el volumen:

```powershell
docker build -t inventario:1.0 .
docker stop inventario
docker rm inventario
docker run -d --name inventario -p 8080:80 -v inventario_datos:/var/lib/postgresql/data inventario:1.0
```

### Error 13. Nginx devuelve `502 Bad Gateway`

Causa probable: Nginx está activo, pero Spring Boot no está listo o terminó con error.

Revisar:

```powershell
docker exec inventario supervisorctl status
docker logs inventario
docker exec inventario curl -i http://127.0.0.1:5000/health
```

Corregir cualquier error de arranque de Java o conexión a PostgreSQL antes de volver a probar Nginx.

### Error 14. Error de controlador JDBC o conexión a PostgreSQL

Causa probable: quedó la dependencia H2, falta el controlador PostgreSQL o las propiedades de conexión son incorrectas.

Comprobar:

```powershell
Select-String -Path .\pom.xml -Pattern 'postgresql|h2|java.version'
Get-Content .\src\main\resources\application.properties
```

Debe existir la dependencia `org.postgresql:postgresql`, no la dependencia H2, y la URL debe usar `jdbc:postgresql://127.0.0.1:5432/inventario`.

### Error 15. `docker push` es rechazado

Comprobar sesión:

```powershell
docker login
```

Comprobar que la etiqueta contiene el usuario correcto:

```powershell
docker images
```

Etiquetar y publicar:

```powershell
docker tag inventario:1.0 brynine/inventario:1.0
docker push brynine/inventario:1.0
```

Asegurarse de que el repositorio exista en la cuenta correcta y que el usuario tenga permiso para publicar.

### Error 16. Docker no permite eliminar una imagen

Causa: todavía existe un contenedor creado con esa imagen. Un contenedor detenido también puede mantener una referencia a ella.

Solución:

```powershell
docker ps -a
docker stop inventario
docker rm inventario
docker rmi inventario:1.0
```

No eliminar el volumen si se quieren conservar los datos.

## 19. Evidencias solicitadas

El enunciado pide capturas en orden lógico y con la fecha y hora del sistema.

Antes de cada captura, ejecutar:

```powershell
Get-Date -Format "yyyy-MM-dd HH:mm:ss"
```

Capturas recomendadas:

1. Estructura de archivos y `Dockerfile`.
2. Construcción exitosa de la imagen.
3. Imagen visible en `docker images`.
4. Contenedor ejecutándose con `docker ps`.
5. Supervisor mostrando `postgres`, `api` y `nginx` en `RUNNING`.
6. Endpoint `/health` respondiendo HTTP 200.
7. Creación de un producto.
8. Listado de productos.
9. Actualización de un producto.
10. Eliminación de un producto.
11. Producto existente después de detener e iniciar el contenedor.
12. Producto existente después de eliminar y recrear el contenedor con el mismo volumen.
13. Imagen y etiquetas visibles en Docker Hub.
14. `docker pull` de la imagen publicada.
15. Contenedor ejecutándose a partir de la imagen descargada.
16. Endpoint `/health` y CRUD funcionando con la imagen descargada.

También se puede guardar una transcripción de PowerShell:

```powershell
Start-Transcript -Path .\evidencia-terminal.txt
```

Al terminar las pruebas:

```powershell
Stop-Transcript
```

El archivo de transcripción puede contener información de comandos y resultados; revisarlo antes de publicarlo.

## 20. Justificaciones técnicas para el examen

### Imagen base

Se utilizó la imagen oficial de PostgreSQL como base final porque ya contiene el motor de base de datos y su proceso de inicialización. Sobre ella se instalaron Java 21, Nginx y Supervisor para cumplir el requisito de una única imagen con los servicios solicitados.

### Construcción por etapas

Se utilizaron dos etapas. En la primera, Maven y Java 21 compilan el proyecto y producen el JAR. En la segunda, se copia únicamente el JAR a la imagen final junto con los programas necesarios para ejecutarlo. Así no se incluyen Maven ni el código fuente completo en la etapa final.

### Orden de `COPY`

Se copia primero `pom.xml` y se descargan las dependencias antes de copiar `src`. Si solo cambia el código fuente y no cambian las dependencias, Docker puede reutilizar la capa de descarga de dependencias. Si se copiara todo el proyecto antes, los cambios de código podrían invalidar esa capa y provocar una descarga repetida.

### Supervisor

Se eligió Supervisor porque el enunciado solicita que PostgreSQL, Spring Boot y Nginx se ejecuten en el mismo contenedor. Supervisor inicia y vigila los procesos.

### Nginx

Nginx es la entrada HTTP del contenedor. Escucha en el puerto 80 y envía las solicitudes a Spring Boot en el puerto 5000. En el equipo anfitrión se publica `8080:80`.

### PostgreSQL

Se utiliza PostgreSQL como base de datos relacional para almacenar los productos.

### Volumen

Se utiliza `inventario_datos` para guardar el directorio de datos de PostgreSQL fuera del ciclo de vida del contenedor. Al detener, eliminar y recrear el contenedor con el mismo volumen, los productos continúan existiendo.

### Variables de entorno

Permiten configurar base de datos y credenciales sin cambiar el código de Spring Boot. En esta imagen académica se dejaron valores de demostración para permitir su ejecución con un solo `docker run`.

### Tiempo de inicio de los servicios

PostgreSQL puede tardar en inicializarse y Spring Boot también necesita tiempo para cargar. La configuración de Supervisor hace que Spring Boot espere a `pg_isready` y que Nginx espere a una respuesta satisfactoria de `/health`. Así se evita que Nginx comience a reenviar solicitudes antes de que la API esté lista.

### Información para publicar en Docker Hub

La descripción de la imagen debe indicar su propósito, versión, puerto, variables o credenciales de demostración, comando para ejecutar, volumen requerido, endpoints y requisitos. El usuario que descarga la imagen no necesita el código fuente para ejecutar la imagen publicada.

## 21. Preguntas del examen y respuestas modelo

### Pregunta 1. ¿Qué ventaja concreta aporta el orden en que se copian los archivos dentro del Dockerfile? ¿Qué consecuencia tendría invertirlo?

Primero se copia el `pom.xml` porque ahí están las dependencias del proyecto. Después se descargan esas dependencias y finalmente se copia el código fuente. Esto permite que Docker aproveche lo que ya descargó cuando solamente cambia el código. Si copiamos todo primero, cualquier cambio en el código puede hacer que se tenga que repetir la descarga de dependencias, haciendo más lento el proceso.

### Pregunta 2. ¿Qué información debería publicarse junto a la imagen en Docker Hub para que un tercero pueda usarla sin acceder al código fuente?

Publicaría una descripción de la aplicación, la versión de la imagen, los puertos que utiliza, los comandos para descargarla y ejecutarla, las variables de configuración necesarias y las rutas disponibles de la API. También explicaría cómo utilizar el volumen para conservar los datos de PostgreSQL.

### Pregunta 3. La aplicación Spring Boot tarda 15 segundos en iniciar; el servidor web, 1 segundo. ¿Qué problema concreto genera esa diferencia y cómo se resuelve?

El problema es que Nginx puede empezar a recibir solicitudes cuando Spring Boot todavía no está funcionando. En ese momento las peticiones pueden fallar y mostrar un error 502. Para solucionarlo, haría que Nginx espere hasta comprobar que Spring Boot está respondiendo correctamente mediante el endpoint `/health`. Así se evita enviar solicitudes a una aplicación que todavía no está lista.

## 22. Publicar este README actualizado en GitHub

Si el proyecto ya tiene un repositorio Git conectado, guardar este archivo como `README-PRACTICA-DOCKER.md` dentro de `C:\examen-docker\app` y ejecutar:

```powershell
git status
git add README-PRACTICA-DOCKER.md
git diff --cached --check
git commit -m "docs: agregar guia completa de la practica Docker"
git push
```

Si se decide que esta guía sea el README principal, se puede renombrar a `README.md`. Si ya existe un `README.md`, conservar ambos archivos evita sobrescribir la documentación anterior.

## 23. Comandos rápidos: resumen para el día del examen

Construcción:

```powershell
docker build -t inventario:1.0 .
```

Crear volumen:

```powershell
docker volume create inventario_datos
```

Ejecutar:

```powershell
docker run -d --name inventario --restart unless-stopped -p 8080:80 -v inventario_datos:/var/lib/postgresql/data inventario:1.0
```

Comprobar servicios y API:

```powershell
docker ps
docker logs inventario
docker exec inventario supervisorctl status
curl.exe -i http://localhost:8080/health
curl.exe -i http://localhost:8080/productos
```

Crear un producto:

```powershell
Set-Content -Path .\producto.json -Value '{"nombre":"Teclado","precio":25.50,"stock":10}' -Encoding ASCII
curl.exe -i -X POST "http://localhost:8080/productos" -H "Content-Type: application/json" --data-binary "@producto.json"
```

Actualizar un producto (reemplazar el ID):

```powershell
Set-Content -Path .\producto.json -Value '{"nombre":"Teclado Mecanico","precio":35.50,"stock":8}' -Encoding ASCII
curl.exe -i -X PUT "http://localhost:8080/productos/1" -H "Content-Type: application/json" --data-binary "@producto.json"
```

Eliminar un producto (reemplazar el ID):

```powershell
curl.exe -i -X DELETE http://localhost:8080/productos/1
```

Publicar:

```powershell
docker login
docker tag inventario:1.0 brynine/inventario:1.0
docker tag inventario:1.0 brynine/inventario:latest
docker push brynine/inventario:1.0
docker push brynine/inventario:latest
```

Descargar y ejecutar:

```powershell
docker pull brynine/inventario:1.0
docker run -d --name inventario --restart unless-stopped -p 8080:80 -v inventario_datos:/var/lib/postgresql/data brynine/inventario:1.0
```

---

**Fin de la guía.** Antes de entregar, verificar que el repositorio Docker Hub sea público, que el contenedor descargado desde Docker Hub responda en `/health` y que los productos se conserven con el volumen `inventario_datos`.
