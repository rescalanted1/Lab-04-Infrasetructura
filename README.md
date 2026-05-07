# Lab 04: AWS + Lambda Integration

Este repositorio contiene la infraestructura como código (IaC) para desplegar una pipeline de procesamiento de imágenes serverless en AWS. El proyecto utiliza Terraform para provisionar y gestionar todos los recursos necesarios de forma automatizada y reproducible.

El objetivo es crear un sistema donde un cliente puede subir una imagen a través de un API Gateway. Esta acción dispara una función Lambda que almacena la imagen original en un bucket S3. La creación de este objeto en S3 notifica a una cola SQS, la cual a su vez invoca a una segunda función Lambda. Esta última se encarga de procesar la imagen (recortándola en forma circular) y guardarla en otro prefijo dentro del mismo bucket S3.

## Estructura del Proyecto

```
Lab-04-Infrasetructura/
│
├── src/
│   └── lambda/
│       ├── upload/                 # Función Lambda para cargar imágenes
│       │   ├── index.mjs            # Código de la función upload
│       │   └── package.json         # Dependencias: busboy, uuid
│       │
│       └── crop/                    # Función Lambda para procesar imágenes
│           ├── index.mjs            # Código de la función crop
│           └── package.json         # Dependencias: sharp
│
├── iac/                             # Infraestructura como Código (Terraform)
│   ├── providers.tf                 # Configuración del proveedor AWS
│   ├── variables.tf                 # Definición de variables
│   ├── terraform.tfvars             # Valores de variables
│   │
│   ├── vpc.tf                       # VPC y configuración de red
│   ├── subnets.tf                   # Subredes públicas y privadas
│   ├── nat.tf                       # Internet Gateway y NAT Gateways
│   ├── route_tables.tf              # Tablas de enrutamiento
│   ├── security_groups.tf           # Security Groups
│   │
│   ├── s3.tf                        # Bucket S3 y configuración
│   ├── sqs.tf                       # Colas SQS (principal y DLQ)
│   ├── endpoints.tf                 # VPC Endpoints (S3 y SQS)
│   │
│   ├── upload_lambda.tf             # Función Lambda de carga
│   ├── crop_lambda.tf               # Función Lambda de procesamiento
│   ├── api_gateway.tf               # API Gateway HTTP
│   │
│   ├── iam.tf                       # Roles y políticas IAM
│   ├── cloudwatch.tf                # CloudWatch Logs y Alarms
│   │
│   ├── terraform.tfstate            # Estado de Terraform
│   └── terraform.tfstate.backup     # Respaldo del estado
│
└── README.md                        # Este archivo
```
### Descripción de Directorios

- **`src/lambda/`**: Contiene el código fuente de las dos funciones Lambda:
  - `upload/`: Recibe imágenes del cliente, valida formato y las almacena en S3.
  - `crop/`: Descarga imágenes de S3, las redimensiona a **40x40 píxeles** con forma circular y las guarda procesadas.

- **`iac/`**: Infraestructura completa definida en Terraform:
  - Redes: VPC, subredes, gateways, rutas y seguridad.
  - Almacenamiento: S3 y SQS.
  - Compute: Funciones Lambda y API Gateway.
  - IAM: Roles con permisos de mínimo privilegio.
  - Observabilidad: CloudWatch Logs y Alarms.

---

## Componentes Principales

### Red y Seguridad
*   **VPC**: Una red virtual aislada con CIDR `10.0.0.0/16`.
*   **Subnets**:
    *   **Públicas**: Dos subredes en diferentes zonas de disponibilidad para alta disponibilidad de los NAT Gateways.
    *   **Privadas**: Dos subredes donde residen las funciones Lambda, sin acceso directo desde internet.
*   **Internet Gateway**: Permite la comunicación entre la VPC y el internet.
*   **NAT Gateways**: Permiten a los recursos en subredes privadas (Lambdas) iniciar conexiones salientes a internet (ej. para descargar dependencias), pero impiden conexiones entrantes.
*   **Security Groups**:
    *   `sg-upload-lambda` y `sg-crop-lambda`: Permiten solo tráfico de salida HTTPS (puerto 443) hacia los VPC Endpoints.
    *   `sg-vpce-sqs`: Permite tráfico de entrada HTTPS desde los Security Groups de las Lambdas.
*   **VPC Endpoints**:
    *   **S3 (Gateway)**: Permite a las Lambdas acceder a S3 sin salir a la red pública de internet.
    *   **SQS (Interface)**: Permite a las Lambdas comunicarse con SQS de forma privada y segura.

### Lógica de Aplicación
*   **API Gateway (HTTP API)**: Expone un endpoint `POST /upload` para recibir las imágenes. Es el punto de entrada para los clientes.
*   **Lambda `upload-lambda`**:
    *   **Trigger**: Invocada por API Gateway.
    *   **Lógica**: Procesa la petición `multipart/form-data`, valida el tipo de archivo y lo sube al prefijo `uploads/` en S3.
    *   **Runtime**: Node.js 20.x.
*   **Lambda `crop-lambda`**:
    *   **Trigger**: Invocada por SQS cuando hay un nuevo mensaje.
    *   **Lógica**: Descarga la imagen desde S3, la recorta en un círculo de 40x40 px usando la librería `sharp`, y sube el resultado al prefijo `processed/`.
    *   **Runtime**: Node.js 20.x.

### Almacenamiento y Notificaciones
*   **S3 Bucket**:
    *   **`uploads/`**: Almacena las imágenes originales con una política de retención de 30 días.
    *   **`processed/`**: Almacena las imágenes procesadas con una política de retención de 90 días.
    *   **Configuración**: Totalmente privado, con encriptación AES-256 y versionado habilitado.
*   **SQS (Standard Queue)**:
    *   **Cola Principal**: Desacopla el proceso de subida del de procesamiento. Recibe notificaciones de S3 cuando se crea un objeto en `uploads/`.
    *   **Dead-Letter Queue (DLQ)**: Almacena mensajes que fallaron en procesarse después de 3 intentos, para su posterior análisis.

### Observabilidad e IAM
*   **CloudWatch Logs**: Almacena los logs de API Gateway y ambas funciones Lambda con una retención de 14 días.
*   **CloudWatch Alarm**: Monitorea la DLQ y envía una notificación a un tópico SNS si se detecta algún mensaje, alertando sobre fallos en el procesamiento.
*   **IAM Roles**: Se definen roles con permisos de mínimo privilegio para cada función Lambda, asegurando que solo puedan acceder a los recursos que necesitan.

---

## Despliegue

La infraestructura está diseñada para desplegarse en múltiples entornos (`dev`, `qa`, `prod`) utilizando workspaces de Terraform.

### Prerrequisitos
1.  Tener instalado [Terraform](https://learn.hashicorp.com/tutorials/terraform/install-cli) (v1.14+).
2.  Tener instalado [AWS CLI](https://aws.amazon.com/cli/) (v2+).
3.  Tener Node.js y npm instalados para empaquetar las Lambdas.

### Pasos para el Despliegue
### 1. Autenticación y Preparación

**Inicia sesión en AWS (si usas SSO):**
```bash
aws sso login --profile <nombre-de-tu-perfil>
```

**Prepara los paquetes de las Lambdas:**
Las funciones deben ser empaquetadas en archivos `.zip`.

```bash
# Empaquetar Lambda de Upload
cd src/lambda/upload
npm install
zip -r ../../../iac/upload.zip .

# Empaquetar Lambda de Crop (para entorno Linux)
cd ../crop
npm install --platform=linux --arch=x64 --libc=glibc sharp --ignore-scripts
zip -r ../../../iac/crop.zip .

# Regresar al directorio de infraestructura
cd ../../../iac
```

### 2. Gestión de Entornos (Workspaces)

Desde el directorio `iac/`, gestiona los entornos.

**Crear workspaces (solo la primera vez):**
```bash
terraform workspace new dev
terraform workspace new qa
terraform workspace new prod
```

**Seleccionar el entorno a desplegar:**
```bash
terraform workspace select dev
```
Puedes listar los workspaces existentes con `terraform workspace list`.

### 3. Inicializar y Aplicar Terraform

**Inicializar Terraform (solo la primera vez o al cambiar proveedores):**
```bash
terraform init
```

**Planificar y Aplicar los cambios:**
Asegúrate de estar en el workspace correcto antes de ejecutar `apply`.
```bash
terraform apply
```
Terraform te pedirá las variables necesarias, como el perfil de AWS y el entorno. Revisa el plan y confirma con `yes`.

```text
var.aws_profile
  Enter a value: <nombre-de-tu-perfil>

var.environment
  Enter a value: dev
```

### 4. Destrucción de la Infraestructura

Para eliminar todos los recursos de un entorno, selecciónalo y ejecuta `destroy`.

```bash
# Asegúrate de estar en el workspace correcto
terraform workspace select dev

# Destruir los recursos
terraform destroy
```
Confirma la acción con `yes`. El bucket S3 se vaciará y eliminará automáticamente.