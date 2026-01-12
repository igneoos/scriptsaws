#!/bin/bash
# Script para comprobar si una instancia EC2 existe
# Uso: ./cambia_tipo_ec2.sh i-xxxxxxxxxxxxxxxxx

# Comprobar que se pasa el argumento de la manera correcta
if [ "$#" -ne 2 ]; then
    echo "Uso: $0 <INSTANCE_ID> <NEW_INSTANCE_TYPE>"
    exit 1
fi

INSTANCE_ID="$1"
NEW_TYPE="$2"

echo "Comprobando si la instancia $INSTANCE_ID existe..."

# Verificar que existe la Instancia requerida
INSTANCE_STATE=$(aws ec2 describe-instances \
    --instance-ids "$INSTANCE_ID" \
    --query "Reservations[*].Instances[*].State.Name" \
    --output text 2>/dev/null)

# Evalua que existe la instancia y en que estado se encuentra
if [ -z "$INSTANCE_STATE" ]; then
    echo "La instancia $INSTANCE_ID no existe o no tienes permisos para verla."
    exit 1
else
    echo "La instancia $INSTANCE_ID existe. Estado actual: $INSTANCE_STATE"
fi

# Si la instancia está en ejecución, la detiene
if [ "$INSTANCE_STATE" == "running" ]; then
    echo "La instancia está en ejecución. Deteniéndola..."
    aws ec2 stop-instances --instance-ids "$INSTANCE_ID" > /dev/null
    echo "Esperando a que la instancia se detenga..."
    aws ec2 wait instance-stopped --instance-ids "$INSTANCE_ID"
    echo "La instancia se ha detenido correctamente."
else
    echo "ℹLa instancia no está en ejecución (estado actual: $INSTANCE_STATE). No es necesario detenerla."
fi

# Cambiar tipo de instancia 
echo "Cambiando el tipo de la instancia a $NEW_TYPE..."
aws ec2 modify-instance-attribute \
    --instance-id "$INSTANCE_ID" \
    --instance-type "{\"Value\": \"$NEW_TYPE\"}"

if [ $? -eq 0 ]; then
    echo "Tipo de instancia cambiado correctamente a $NEW_TYPE."
else
    echo "Error al cambiar el tipo de instancia."
    exit 1
fi

#Iniciando la instancia nuevamente 
echo "Iniciando la instancia $INSTANCE_ID..."
aws ec2 start-instances --instance-ids "$INSTANCE_ID" > /dev/null

#Esperando que la instancia arranque
echo "Esperando a que la instancia arranque..."
aws ec2 wait instance-running --instance-ids "$INSTANCE_ID"
echo "Instancia arrancada, esperando que este operativa."
aws ec2 wait instance-status-ok --instance-ids "$INSTANCE_ID"
echo "La instancia $INSTANCE_ID está completamente operativa y lista para usarse."
