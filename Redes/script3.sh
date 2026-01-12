#creo la vpc y devuelvo su id
VPC_ID=$(aws ec2 create-vpc --cidr-block 192.168.0.0/24 --query Vpc.VpcId --output text \
    --tag-specifications 'ResourceType=vpc,Tags=[{Key=Name,Value=Vpc-dele},{Key=entorno,Value=prueba}]' \
    --query Vpc.VpcId --output text)

echo "Se ha creado una VPC con ID:$VPC_ID"

#crear una subnet
SUB_ID=$(aws ec2 create-subnet \
    --vpc-id $VPC_ID \
    --cidr-block 192.168.0.0/28 \
    --tag-specifications 'ResourceType=subnet,Tags=[{Key=Name,Value=subred-dele-1}]' \
    --query Subnet.SubnetId --output text)

SUB_ID2=$(aws ec2 create-subnet \
    --vpc-id $VPC_ID \
    --cidr-block 192.168.0.16/28 \
    --tag-specifications 'ResourceType=subnet,Tags=[{Key=Name,Value=subred-dele-2}]' \
    --query Subnet.SubnetId --output text)

echo "Se han creado las subredes con ID:$SUB_ID, $SUB_ID2"

#Crear grupo de seguridad
SG_ID=$(aws ec2 create-security-group --vpc-id $VPC_ID \
    --group-name gs-dele-1 \
    --description "Mi grupo de seguridad para abrir el puerto 22" \
    --query GroupId --output text)

aws ec2 authorize-security-group-ingress \
    --group-id $SG_ID \
    --ip-permissions '[{"IpProtocol": "tcp", "FromPort": 22, "ToPort": 22, "IpRanges": [{"CidrIp": "0.0.0.0/0", "Description": "SSH access"}]}]'


echo "Se ha creado los grupos de seguridad con ID:$SG_ID"

#Creo un EC2
EC2_ID=$(aws ec2 run-instances \
    --image-id ami-0360c520857e3138f \
    --instance-type t2.micro \
    --key-name vockey \
    --subnet-id $SUB_ID \
    --security-group-ids $SG_ID \
    --associate-public-ip-address \
    --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=ec2-dele1}]' \
    --query Instances[0].InstanceId --output text)

EC2_ID2=$(aws ec2 run-instances \
    --image-id ami-0360c520857e3138f \
    --instance-type t2.micro \
    --key-name vockey \
    --subnet-id $SUB_ID2 \
    --security-group-ids $SG_ID \
    --associate-public-ip-address \
    --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=ec2-dele2}]' \
    --query Instances[0].InstanceId --output text)

echo "Se han creado las Instancias con ID:$EC2_ID, $EC2_ID2"
