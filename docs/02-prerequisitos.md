# 02 — Prerequisitos

Antes de comenzar el laboratorio, verifica que tienes todo lo siguiente.

---

## Herramientas locales

### gcloud CLI

La herramienta de línea de comandos de Google Cloud.

```bash
# Verificar instalación
gcloud version

# Si no está instalado: https://cloud.google.com/sdk/docs/install
```

Autentícate con tu cuenta de Google:
```bash
gcloud auth login
gcloud auth application-default login
```

### Docker

Necesario para construir y subir las imágenes de los servicios.

```bash
# Verificar instalación
docker --version

# Si no está instalado: https://docs.docker.com/get-docker/
```

> **Nota:** En Linux, asegúrate de que tu usuario esté en el grupo `docker` para ejecutar sin `sudo`:
> ```bash
> sudo usermod -aG docker $USER
> newgrp docker
> ```

### Python 3.10+

Solo necesario si quieres ejecutar los servicios localmente para desarrollo.

```bash
python3 --version
```

---

## Cuentas y accesos

### Cuenta de Google Cloud Platform (GCP)

Necesitas un proyecto GCP con:
- **Facturación habilitada** (requerido para Cloud Run, Artifact Registry y GCS)
- Permisos de **Owner** o **Editor** en el proyecto

Anota tu **Project ID**. Lo necesitarás para editar los scripts de configuración.

> El Project ID tiene el formato `nombre-proyecto-id`, por ejemplo: `mi-proyecto-abc123`.
> Se encuentra en: [console.cloud.google.com](https://console.cloud.google.com) → selector de proyecto.

### API Key de Gemini (AI Studio)

Necesitas una API Key de Google AI Studio para usar la Gemini API.

1. Ve a [https://aistudio.google.com/apikey](https://aistudio.google.com/apikey)
2. Haz clic en **Create API key**
3. Selecciona un proyecto GCP existente o crea uno nuevo
4. Copia la key generada — la usarás en el `.env`

> **Importante:** Esta key da acceso a la Gemini API con créditos prepagados o facturación. Guárdala de forma segura y no la incluyas en el código fuente.

---

## Conocimientos previos recomendados

- **Docker básico**: saber construir una imagen (`docker build`) y entender qué es un contenedor
- **Python básico**: poder leer y entender código Python
- **Google Cloud básico**: saber qué es un bucket GCS, qué es Cloud Run
- **REST APIs**: entender qué es un webhook y cómo funciona HTTP POST

---

## Verificación rápida

Ejecuta estos comandos para confirmar que todo está listo:

```bash
# 1. gcloud autenticado
gcloud auth list

# 2. Proyecto activo configurado
gcloud config get-value project

# 3. Docker funcionando
docker info | grep "Server Version"

# 4. Acceso a Artifact Registry (después de ejecutar configure.sh)
gcloud artifacts repositories list --location=us-central1
```
