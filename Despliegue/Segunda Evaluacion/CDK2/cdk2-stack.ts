import * as cdk from 'aws-cdk-lib';
import { Construct } from 'constructs';
// import * as sqs from 'aws-cdk-lib/aws-sqs';

export class Cdk2Stack extends cdk.Stack {
  constructor(scope: Construct, id: string, props?: cdk.StackProps) {
    super(scope, id, props);

    // Constructor L1 para crear bucket S3
    /*new cdk.aws_s3.CfnBucket(this, 'HelloBucket', {
      bucketName: 'hello-bucket-' + cdk.Aws.ACCOUNT_ID + '-' + cdk.Aws.REGION
    });*/

    // Constructor L2 para crear bucket S3
    const bucket = new cdk.aws_s3.Bucket(this, 'MyFirstBucket', {
      bucketName: "my-first-bucket-" + cdk.Aws.ACCOUNT_ID,
    });

    // Subir un archivo
    new cdk.aws_s3_deployment.BucketDeployment(this, 'DeployFiles', {
      sources: [cdk.aws_s3_deployment.Source.asset('./assets')],
      destinationBucket: bucket
    });
  }
}
