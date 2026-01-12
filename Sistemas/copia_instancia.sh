#!/usr/bin/env bash
set -euo pipefail

# clone_instance_across_regions.sh
# - Uso: ./clone_instance_across_regions.sh <REGION_ORIGEN> <INSTANCE_ID_ORIGEN> <REGION_DESTINO>
# - Requisitos: AWS CLI configurado con credenciales y permisos EC2/AMI/snapshot/keypair.
# - Función añadida: copia el InstanceType del origen al destino.
# - Notas: [No verificado] No puedo ejecutar comandos por ti ni comprobar permisos/compatibilidad de tipos entre regiones.

if [ "$#" -ne 3 ]; then
  echo "Uso: $0 <REGION_ORIGEN> <INSTANCE_ID_ORIGEN> <REGION_DESTINO>"
  exit 2
fi

SRC_REGION="$1"
SRC_INSTANCE="$2"
DST_REGION="$3"

timestamp() { date +%s; }
TS=$(timestamp)
SRC_AMI_NAME="ami-from-${SRC_INSTANCE}-${TS}"
DST_AMI_NAME="copy-${SRC_INSTANCE}-to-${DST_REGION}-${TS}"
KEY_NAME="kp-${DST_REGION}-${TS}"
KEY_FILE="${KEY_NAME}.pem"

echo "Region origen: $SRC_REGION"
echo "Instancia origen: $SRC_INSTANCE"
echo "Region destino: $DST_REGION"

echo "=== Paso 1: comprobar existencia de la instancia origen ==="
set +e
DESCRIBE_OUT=$(aws ec2 describe-instances --region "$SRC_REGION" --instance-ids "$SRC_INSTANCE" --query 'Reservations' --output json 2>&1)
RC=$?
set -e
if [ $RC -ne 0 ]; then
  echo "Error: aws ec2 describe-instances falló o la instancia no existe en $SRC_REGION."
  echo "$DESCRIBE_OUT"
  exit 3
fi
RESCOUNT=$(aws ec2 describe-instances --region "$SRC_REGION" --instance-ids "$SRC_INSTANCE" --query 'length(Reservations)' --output text)
if [ "$RESCOUNT" = "0" ]; then
  echo "La instancia $SRC_INSTANCE no existe en la región $SRC_REGION."
  exit 4
fi

# Obtener el tipo de instancia del origen y usarlo en destino
echo "Obteniendo InstanceType de la instancia origen..."
INSTANCE_TYPE=$(aws ec2 describe-instances --region "$SRC_REGION" --instance-ids "$SRC_INSTANCE" --query 'Reservations[0].Instances[0].InstanceType' --output text)
if [ -z "$INSTANCE_TYPE" ] || [ "$INSTANCE_TYPE" = "None" ]; then
  echo "[No verificado] No se pudo obtener el InstanceType del origen. Se aborta para evitar lanzar con un tipo incorrecto."
  exit 5
fi

echo "InstanceType detectado: $INSTANCE_TYPE"

# 2) Crear AMI desde la instancia (sin reiniciar)
echo "Creando AMI en $SRC_REGION..."
SRC_AMI_ID=$(aws ec2 create-image --region "$SRC_REGION" --instance-id "$SRC_INSTANCE" --name "$SRC_AMI_NAME" --description "AMI creada desde $SRC_INSTANCE ($TS)" --no-reboot --query 'ImageId' --output text)
echo "AMI origen: $SRC_AMI_ID"

# 3) Esperar a que AMI origen esté disponible
echo "Esperando a que AMI origen esté available..."
aws ec2 wait image-available --region "$SRC_REGION" --image-ids "$SRC_AMI_ID"

echo "Copiando AMI a $DST_REGION..."
DST_AMI_ID=$(aws ec2 copy-image --region "$DST_REGION" --source-region "$SRC_REGION" --source-image-id "$SRC_AMI_ID" --name "$DST_AMI_NAME" --description "Copia de $SRC_AMI_ID" --query 'ImageId' --output text)
echo "AMI destino: $DST_AMI_ID"

# 4) Esperar a que AMI destino esté disponible
echo "Esperando a que AMI copiada esté available en $DST_REGION..."
aws ec2 wait image-available --region "$DST_REGION" --image-ids "$DST_AMI_ID"

echo "Creando key pair en $DST_REGION..."
aws ec2 create-key-pair --region "$DST_REGION" --key-name "$KEY_NAME" --query 'KeyMaterial' --output text > "$KEY_FILE"
chmod 400 "$KEY_FILE"

echo "Obteniendo VPC, subnet y SG por defecto en $DST_REGION..."
DEFAULT_VPC_ID=$(aws ec2 describe-vpcs --region "$DST_REGION" --filters Name=isDefault,Values=true --query 'Vpcs[0].VpcId' --output text)
if [ -z "$DEFAULT_VPC_ID" ] || [ "$DEFAULT_VPC_ID" = "None" ]; then
  echo "Error: no hay VPC por defecto en $DST_REGION"
  exit 6
fi
DEFAULT_SUBNET_ID=$(aws ec2 describe-subnets --region "$DST_REGION" --filters Name=vpc-id,Values="$DEFAULT_VPC_ID" --query 'Subnets[0].SubnetId' --output text)
DEFAULT_SG_ID=$(aws ec2 describe-security-groups --region "$DST_REGION" --filters Name=vpc-id,Values="$DEFAULT_VPC_ID" Name=group-name,Values=default --query 'SecurityGroups[0].GroupId' --output text)

# 5) Lanzar instancia en destino usando el mismo InstanceType que el origen
echo "Lanzando instancia en $DST_REGION con tipo $INSTANCE_TYPE..."
NEW_INSTANCE_ID=$(aws ec2 run-instances --region "$DST_REGION" --image-id "$DST_AMI_ID" --count 1 --instance-type "$INSTANCE_TYPE" --key-name "$KEY_NAME" --subnet-id "$DEFAULT_SUBNET_ID" --security-group-ids "$DEFAULT_SG_ID" --query 'Instances[0].InstanceId' --output text)

echo "Instancia nueva: $NEW_INSTANCE_ID"
aws ec2 wait instance-running --region "$DST_REGION" --instance-ids "$NEW_INSTANCE_ID"

PUBLIC_IP=$(aws ec2 describe-instances --region "$DST_REGION" --instance-ids "$NEW_INSTANCE_ID" --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)

echo "IP pública (si asignada): $PUBLIC_IP"

# 6) Eliminar AMIs y snapshots asociados (origen y destino)

delete_ami_and_snapshots() {
  local region="$1"
  local image_id="$2"
  echo "Deregistering AMI $image_id in $region"
  aws ec2 deregister-image --region "$region" --image-id "$image_id" || echo "Aviso: no se pudo deregistrar $image_id en $region"
  SNAP_IDS=$(aws ec2 describe-images --region "$region" --image-ids "$image_id" --query 'Images[0].BlockDeviceMappings[].Ebs.SnapshotId' --output text 2>/dev/null || true)
  if [ -n "$SNAP_IDS" ] && [ "$SNAP_IDS" != "None" ]; then
    for s in $SNAP_IDS; do
      if [ -n "$s" ] && [ "$s" != "None" ]; then
        echo "Eliminando snapshot $s in $region"
        aws ec2 delete-snapshot --region "$region" --snapshot-id "$s" || echo "Aviso: fallo al borrar snapshot $s"
      fi
    done
  else
    echo "No snapshots encontrados para $image_id en $region"
  fi
}

# Ejecutar eliminación (comentario: destructivo)
delete_ami_and_snapshots "$SRC_REGION" "$SRC_AMI_ID"
delete_ami_and_snapshots "$DST_REGION" "$DST_AMI_ID"

echo "Proceso completado. Instancia nueva: $NEW_INSTANCE_ID"
echo "Clave privada: $KEY_FILE"
echo "[No verificado] Comprueba en la consola o con describe-instances para detalles adicionales."
