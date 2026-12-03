

\# Catálogo de Inventario - Sistemas Distribuidos



\## 1. Descripción



Aplicación REST desarrollada con Spring Boot para administrar un catálogo de productos.



El proyecto fue dockerizado para ejecutar los servicios necesarios mediante una sola imagen Docker.



\## 2. Tecnologías utilizadas



\- Java 21

\- Spring Boot 3.3.2

\- Maven

\- PostgreSQL 16

\- Docker

\- Nginx

\- Supervisor



\## 3. Arquitectura



La imagen Docker contiene tres servicios:



\- Nginx: recibe las solicitudes mediante el puerto 80.

\- Spring Boot: ejecuta la API REST en el puerto 5000.

\- PostgreSQL: almacena la información de los productos.



Supervisor administra el inicio y funcionamiento de los tres servicios.



Los datos de PostgreSQL se conservan mediante un volumen Docker.



\## 4. Construir la imagen



```bash

docker build -t inventario:1.0 .

```



\## 5. Ejecutar la aplicación



```bash

docker volume create inventario\_datos



docker run -d --name inventario --restart unless-stopped -p 8080:80 -v inventario\_datos:/var/lib/postgresql/data inventario:1.0

```



Las credenciales incluidas en esta versión son únicamente para demostración académica.



\## 6. Comprobar el funcionamiento



```bash

docker ps



docker logs inventario



docker exec inventario supervisorctl status

```



Endpoint de salud:



```text

http://localhost:8080/health

```



\## 7. Endpoints de la API



| Método | Endpoint | Descripción |

|---|---|---|

| GET | /productos | Listar productos |

| GET | /productos/{id} | Consultar producto |

| POST | /productos | Crear producto |

| PUT | /productos/{id} | Actualizar producto |

| DELETE | /productos/{id} | Eliminar producto |

| GET | /health | Comprobar estado de la API |



\## 8. Ejemplo de creación



```json

{

&#x20; "nombre": "Teclado",

&#x20; "precio": 25.50,

&#x20; "stock": 10

}

```



\## 9. Persistencia



Los datos se almacenan en el volumen:



```text

inventario\_datos

```



Esto permite eliminar y recrear el contenedor sin perder los productos registrados, siempre que se conserve el volumen.



\## 10. Imagen en Docker Hub



Repositorio:



https://hub.docker.com/r/brynine/inventario



Descargar:



```bash

docker pull brynine/inventario:1.0

```



Ejecutar:



```bash

docker run -d --name inventario -p 8080:80 -v inventario\_datos:/var/lib/postgresql/data brynine/inventario:1.0

```



