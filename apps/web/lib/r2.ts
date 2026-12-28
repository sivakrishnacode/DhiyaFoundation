import 'server-only';
import { GetObjectCommand, PutObjectCommand, S3Client } from '@aws-sdk/client-s3';
import { getSignedUrl } from '@aws-sdk/s3-request-presigner';

export const SHARE_DAYS = 7; // the longest a presigned URL may live

function config() {
  const { R2_ACCOUNT_ID: account, R2_ACCESS_KEY_ID: id, R2_SECRET_ACCESS_KEY: secret, R2_BUCKET: bucket, R2_ENDPOINT: endpoint } = process.env;
  if (!id || !secret || !bucket || !(account || endpoint)) return null;
  return {
    bucket,
    client: new S3Client({
      region: 'auto', forcePathStyle: true,
      endpoint: endpoint ?? `https://${account}.r2.cloudflarestorage.com`,
      credentials: { accessKeyId: id, secretAccessKey: secret },
    }),
  };
}
export const r2Enabled = () => config() !== null;

/** Stores a PDF in the private bucket and returns a link that expires. */
export async function sharePdf(key: string, body: Uint8Array, fileName: string): Promise<string> {
  const c = config();
  if (!c) throw new Error('R2 is not configured');
  await c.client.send(new PutObjectCommand({ Bucket: c.bucket, Key: key, Body: body, ContentType: 'application/pdf' }));
  return getSignedUrl(c.client, new GetObjectCommand({
    Bucket: c.bucket, Key: key, ResponseContentDisposition: `inline; filename="${fileName}"`,
  }), { expiresIn: SHARE_DAYS * 86_400 });
}
