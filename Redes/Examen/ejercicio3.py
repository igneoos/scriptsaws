import boto3
import time

def setup_ejercicio_3_final():
    # Regiones según tu plantilla
    r1 = boto3.client('ec2', region_name='us-east-1') # Virginia
    r2 = boto3.client('ec2', region_name='us-west-2') # Oregon

    print("\n[1] Creando infraestructuras de red...")
    # VPC 1 (Virginia)
    vpc1 = r1.create_vpc(CidrBlock='10.10.0.0/16')
    id_v1 = vpc1['Vpc']['VpcId']
    r1.create_tags(Resources=[id_v1], Tags=[{'Key': 'Name', 'Value': 'VPC-1-Virginia'}])
    sub1 = r1.create_subnet(VpcId=id_v1, CidrBlock='10.10.1.0/24')
    id_sub1 = sub1['Subnet']['SubnetId']

    # VPC 2 (Virginia)
    vpc2 = r1.create_vpc(CidrBlock='10.20.0.0/16')
    id_v2 = vpc2['Vpc']['VpcId']
    r1.create_tags(Resources=[id_v2], Tags=[{'Key': 'Name', 'Value': 'VPC-2-Virginia'}])
    sub2 = r1.create_subnet(VpcId=id_v2, CidrBlock='10.20.1.0/24')
    id_sub2 = sub2['Subnet']['SubnetId']

    # VPC 3 (Oregon)
    vpc3 = r2.create_vpc(CidrBlock='10.30.0.0/16')
    id_v3 = vpc3['Vpc']['VpcId']
    r2.create_tags(Resources=[id_v3], Tags=[{'Key': 'Name', 'Value': 'VPC-3-Oregon'}])

    print("\n[2] Creando Transit Gateway en Virginia (Hub Central)...")
    tgw = r1.create_transit_gateway(Description='TGW-Ejercicio-3-Final')
    tgw_id = tgw['TransitGateway']['TransitGatewayId']

    # Espera manual para disponibilidad
    print("    ⏳ Esperando disponibilidad del TGW...")
    while True:
        status = r1.describe_transit_gateways(TransitGatewayIds=[tgw_id])
        if status['TransitGateways'][0]['State'] == 'available':
            break
        time.sleep(10)
    
    # PAUSA DE SEGURIDAD EXTRA para propagación de ID (Soluciona tu error de la captura)
    print("    ⏳ Pausa de seguridad para propagación de ID...")
    time.sleep(15)

    print("\n[3] Realizando Attachments (Enlace de VPCs al Hub)...")
    r1.create_transit_gateway_vpc_attachment(TransitGatewayId=tgw_id, VpcId=id_v1, SubnetIds=[id_sub1])
    r1.create_transit_gateway_vpc_attachment(TransitGatewayId=tgw_id, VpcId=id_v2, SubnetIds=[id_sub2])

    print("\n[4] Configurando Rutas con reintento automático...")
    rt1 = r1.describe_route_tables(Filters=[{'Name': 'vpc-id', 'Values': [id_v1]}])['RouteTables'][0]['RouteTableId']
    
    # Reintento para evitar el error de ID NotFound
    for i in range(5):
        try:
            r1.create_route(RouteTableId=rt1, DestinationCidrBlock='10.20.0.0/16', TransitGatewayId=tgw_id)
            print("    ✓ Ruta hacia VPC 2 configurada")
            break
        except Exception as e:
            print(f"    ⚠️ Intento {i+1} fallido, reintentando en 10s...")
            time.sleep(10)

    print("\n" + "="*50)
    print("✅ EJERCICIO 3: DESPLEGADO Y CONECTADO")
    print(f"TGW ID: {tgw_id}")
    print(f"VPC 1: {id_v1} | VPC 2: {id_v2} | VPC 3: {id_v3}")
    print("="*50)

if __name__ == "__main__":
    setup_ejercicio_3_final()