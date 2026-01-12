#VARIABLES
VPC_ID="vpc-09f49f1351ed92eda"
SUBNET="subnet-0603424d965d13985"
INS_G="i-018a373e6bb8d4ac3"
INS_B="i-0e210fabd53475bbd"

# creacion de grupo de seguridad
SG_ID=$(aws ec2 create-security-group \
  --group-name "sebasgb2" \
  --description "grupo de seguridad con http y https" \
  --query 'GroupId' --output text)

# editar las reglas de entrada
aws ec2 authorize-security-group-ingress \
    --group-id $SG_ID \
    --protocol tcp \
    --port 22 \
    --cidr 0.0.0.0/0

aws ec2 authorize-security-group-ingress \
    --group-id $SG_ID \
    --protocol tcp \
    --port 80 \
    --cidr 0.0.0.0/0

aws ec2 authorize-security-group-ingress \
    --group-id $SG_ID \
    --protocol tcp \
    --port 443 \
    --cidr 0.0.0.0/0

# Creacion de target Group
TG_ARN=$(aws elbv2 create-target-group \
  --name tg-sebas2 \
  --protocol TCP \
  --port 80 \
  --vpc-id $VPC_ID \
  --target-type instance \
  --query 'TargetGroups[0].TargetGroupArn' --output text)

# Registrar instancias
aws elbv2 register-targets \
    --target-group-arn ${TG_ARN} \
    --targets Id=${INS_G} Id=${INS_B}

# Creacion Balanceador de carga
LB_ARN=$(aws elbv2 create-load-balancer \
  --name elbsebas2 \
  --subnets $SUBNET \
  --security-groups $SG_ID \
  --type network \
  --scheme internet-facing \
  --ip-address-type ipv4 \
  --query 'LoadBalancers[0].LoadBalancerArn' --output text)

# Crear Listener
aws elbv2 create-listener \
  --load-balancer-arn $LB_ARN \
  --protocol TCP \
  --port 80 \
  --default-actions Type=forward,TargetGroupArn=$TG_ARN \
  --query 'Listeners[0].ListenerArn' --output text
