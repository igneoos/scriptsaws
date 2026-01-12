
#Creo la vpc y devuelvo su id
VPC_ID=$(aws ec2 create-vpc --cidr-block '192.168.0.0/16' --query Vpc.VpcId --output text \
    --instance-tenancy 'default' \
    --tag-specifications 'ResourceType=vpc,Tags=[{Key=Name,Value=vpc-ngw}]' \
    --query Vpc.VpcId --output text)

echo $VPC_ID

#Habilito dns en la vpc
aws ec2 modify-vpc-attribute \
    --vpc-id $VPC_ID \
    --enable-dns-hostnames "{\"Value\":true}"

#Crear las subredes publica
$SUB_ID_PUB=$(aws ec2 create-subnet \
    --vpc-id $VPC_ID \
    --cidr-block '192.168.0.0/24' \
    --tag-specifications 'ResourceType=subnet,Tags=[{Key=Name,Value=vpc-ngw-subnet-public1}]' \
    --query Subnet.SubnetId --output text)

echo $SUB_ID_PUB

$SUB_ID_PRI$=(aws ec2 create-subnet \
    --vpc-id $VPC_ID \
    --cidr-block '192.168.128.0/24' \
    --tag-specifications 'ResourceType=subnet,Tags=[{Key=Name,Value=vpc-ngw-subnet-private1}]' \
    --query Subnet.SubnetId --output text)

echo $SUB_ID_PRI

#Crear Internet Gateway
$IGW_ID$=(aws ec2 create-internet-gateway \
    --tag-specifications 'ResourceType=internet-gateway,Tags=[{Key=Name,Value=igw-vpc-ngw-subnet-public1}]' \
    --query 'InternetGatewat.InternetGatewayId' --output text)

#Adjuntar Internet Gateway a la VPC
aws ec2 attach-internet-gateway --internet-gateway-id $IGW_ID \
    --vpc-id $VPC_ID 

#Crear tabla de enrutamiento Publica
$RTB_ID_PUB$=(aws ec2 create-route-table --vpc-id $VPC_ID \
    --tag-specifications 'ResourceType=route-table,Tags=[{Key=Name,Value=vpc-ngw-rtb-public1}]' \
    --query RouteTable.RouteTableId --output text)

#Crear tabla de enrutamiento Privada
#$RTB_ID_PRI$=(aws ec2 create-route-table --vpc-id $VPC_ID \
#    --tag-specifications '{"resourceType":"route-table","tags":[{"key":"Name","value":"vpc-ngw-rtb-private1"}]}' \
#    --query RouteTable.RouteTableId --output text)

#Crear rutas publica
aws ec2 create-route --route-table-id $RTB_ID_PUB \
    --destination-cidr-block 0.0.0.0/0 \
    --gateway-id $IGW_ID

#Crear ruta Privada
#aws ec2 create-route --route-table-id $RTB_ID_PRI \
#    --destination-cidr-block '0.0.0.0/0' \
#    --gateway-id $IGW_ID

#Asociar rutas a la tabla de enrutamiento
aws ec2 associate-route-table --route-table-id $RTB_ID_PUB \
    --subnet-id $SUB_ID_PUB
