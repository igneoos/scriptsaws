#creacion de instancia rds 
aws rds create-db-instance \
  --db-instance-identifier instancia-ec2-seb-bbd-2 \
  --db-instance-class db.t3.micro \
  --engine mysql \
  --allocated-storage 20 \
  --master-username admin \
  --master-user-password adminadmin \
  --backup-retention-period 0 \
  --no-multi-az \
  --publicly-accessible

#creacion de s3 bucket
  aws s3api create-bucket \
  --bucket jsmb-1612-1
  
#obtener un AMI Valida
aws ec2 describe-images \
  --owners amazon \
  --filters "Name=name,Values=amzn2-ami-hvm-2.0.*-x86_64-gp2" \
  --query "Images | sort_by(@, &CreationDate)[-1].ImageId" \
  --output text
  
#crear dos ec2
aws ec2 run-instances \
  --image-id ami-03f9680ef0c07a3d1 \
  --instance-type t2.micro \
  --count 2