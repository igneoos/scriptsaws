import boto3
import time
import sys

# ============================================================================
# CONFIGURACIÓN
# ============================================================================
REGION = 'us-east-1' 
VPC_CIDR = '15.0.0.0/20'
# Subredes requeridas 
SUBNETS_CONFIG = {
    'frontend': {'cidr': '15.0.0.0/24', 'public': True},
    'backend':  {'cidr': '15.0.1.0/24', 'public': False},
    'database': {'cidr': '15.0.2.0/24', 'public': False}
}
AMI_ID = 'ami-07ff62358b87c7116' #Amazon Linux (Virgina)

def print_step(desc):
    print(f"\n[>] {desc}")

def main():
    ec2 = boto3.client('ec2', region_name=REGION)
    r = {}

    print_step("Creando VPC (15.0.0.0/20)")
    vpc = ec2.create_vpc(CidrBlock=VPC_CIDR)
    r['vpc_id'] = vpc['Vpc']['VpcId']
    ec2.create_tags(Resources=[r['vpc_id']], Tags=[{'Key': 'Name', 'Value': 'VPC-Examen'}])
    
    # 1. Crear Subredes
    print_step("Creando subredes: Frontend, Backend y Database")
    subnets = {}
    for name, config in SUBNETS_CONFIG.items():
        sn = ec2.create_subnet(VpcId=r['vpc_id'], CidrBlock=config['cidr'])
        sn_id = sn['Subnet']['SubnetId']
        ec2.create_tags(Resources=[sn_id], Tags=[{'Key': 'Name', 'Value': f'Subnet-{name}'}])
        subnets[name] = sn_id
        if config['public']:
            ec2.modify_subnet_attribute(SubnetId=sn_id, MapPublicIpOnLaunch={'Value': True})

    # 2. Internet Gateway para el Frontend
    print_step("Configurando Internet Gateway")
    igw = ec2.create_internet_gateway()
    igw_id = igw['InternetGateway']['InternetGatewayId']
    ec2.attach_internet_gateway(InternetGatewayId=igw_id, VpcId=r['vpc_id'])

    # 3. NAT Gateway para que las privadas actualicen (apt-get update) [cite: 12]
    print_step("Creando NAT Gateway (esto puede tardar un poco...)")
    eip = ec2.allocate_address(Domain='vpc')
    nat = ec2.create_nat_gateway(SubnetId=subnets['frontend'], AllocationId=eip['AllocationId'])
    nat_id = nat['NatGateway']['NatGatewayId']
    
    # Esperar a que el NAT esté listo
    waiter = ec2.get_waiter('nat_gateway_available')
    waiter.wait(NatGatewayIds=[nat_id])

    # 4. Tablas de enrutamiento 
    print_step("Configurando tablas de enrutamiento")
    # Tabla Pública (Frontend -> IGW)
    pub_rt = ec2.create_route_table(VpcId=r['vpc_id'])
    ec2.create_route(RouteTableId=pub_rt['RouteTable']['RouteTableId'], DestinationCidrBlock='0.0.0.0/0', GatewayId=igw_id)
    ec2.associate_route_table(RouteTableId=pub_rt['RouteTable']['RouteTableId'], SubnetId=subnets['frontend'])

    # Tabla Privada (Backend/DB -> NAT Gateway) [cite: 12]
    priv_rt = ec2.create_route_table(VpcId=r['vpc_id'])
    ec2.create_route(RouteTableId=priv_rt['RouteTable']['RouteTableId'], DestinationCidrBlock='0.0.0.0/0', NatGatewayId=nat_id)
    ec2.associate_route_table(RouteTableId=priv_rt['RouteTable']['RouteTableId'], SubnetId=subnets['backend'])
    ec2.associate_route_table(RouteTableId=priv_rt['RouteTable']['RouteTableId'], SubnetId=subnets['database'])

    # 5. Instancias para pruebas [cite: 15]
    print_step("Lanzando instancias en subred pública y privada")
    # Instancia Backend (Privada) para probar apt-get update [cite: 13]
    ec2.run_instances(
        ImageId=AMI_ID, 
        InstanceType='t2.micro', 
        MinCount=1, MaxCount=1,
        KeyName='vockey',
        SubnetId=subnets['backend'],
        TagSpecifications=[{'ResourceType': 'instance', 'Tags': [{'Key': 'Name', 'Value': 'Backend-Server'}]}]
    )

    print("\n" + "="*40)
    print("INFRAESTRUCTURA LISTA")
    print(f"VPC ID: {r['vpc_id']}")
    print(f"Subredes: {subnets}")
    print("="*40)

if __name__ == '__main__':
    main()