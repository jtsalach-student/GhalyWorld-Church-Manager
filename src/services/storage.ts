import { GetObjectCommand, HeadBucketCommand, PutObjectCommand, S3Client } from "@aws-sdk/client-s3";
import { getSignedUrl } from "@aws-sdk/s3-request-presigner";

export const ASSETS_BUCKET = "assets";

export const ALLOWED_STORAGE_CATEGORIES = new Set<string>([
  "attachments",
  "receipts",
  "exports",
  "imports",
  "sermon_media",
  "profile_photos",
]);

export const ALLOWED_UPLOAD_MIME_TYPES = new Set<string>([
  "application/pdf",
  "image/jpeg",
  "image/png",
  "image/webp",
  "text/csv",
  "text/plain",
  "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
  "application/vnd.ms-excel",
  "audio/mpeg",
  "audio/mp4",
  "audio/wav",
  "video/mp4",
  "application/octet-stream",
]);

export const ALLOWED_UPLOAD_EXTENSIONS = new Set<string>([
  "pdf",
  "jpg",
  "jpeg",
  "png",
  "webp",
  "csv",
  "txt",
  "xlsx",
  "xls",
  "mp3",
  "m4a",
  "wav",
  "mp4",
]);

let _s3: S3Client | null = null;

export function getS3Client(): S3Client {
  if (_s3) return _s3;
  const endpoint = process.env.AWS_ENDPOINT_URL_S3;
  const region = process.env.AWS_REGION || "us-east-2";
  const accessKeyId = process.env.AWS_ACCESS_KEY_ID;
  const secretAccessKey = process.env.AWS_SECRET_ACCESS_KEY;
  if (!endpoint || !accessKeyId || !secretAccessKey) {
    throw new Error("Neon Object Storage env vars (AWS_ENDPOINT_URL_S3, AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY) are required.");
  }
  _s3 = new S3Client({
    region,
    endpoint,
    forcePathStyle: true,
    credentials: { accessKeyId, secretAccessKey },
  });
  return _s3;
}

export function validateAndBuildStorageKey(params: {
  tenantId: string;
  category: string;
  fileName: string;
  contentType: string;
}): { ok: true; objectKey: string; safeFileName: string; normalizedContentType: string } | { ok: false; error: string } {
  const category = params.category.trim().toLowerCase();
  if (!ALLOWED_STORAGE_CATEGORIES.has(category)) {
    return { ok: false, error: `Unsupported storage category '${category}'.` };
  }

  const baseContentType = params.contentType.split(";")[0]?.trim().toLowerCase() || "";
  if (!ALLOWED_UPLOAD_MIME_TYPES.has(baseContentType)) {
    return { ok: false, error: `Unsupported or unsafe content type '${baseContentType}'.` };
  }

  const rawName = params.fileName.trim();
  if (!rawName || rawName.includes("..") || rawName.includes("/") || rawName.includes("\\") || rawName.includes("\0")) {
    return { ok: false, error: "Invalid file name." };
  }

  const safeFileName = rawName.replace(/[^a-zA-Z0-9._-]/g, "_").slice(0, 120);
  const ext = safeFileName.includes(".") ? safeFileName.split(".").pop()?.toLowerCase() || "" : "";
  if (!ext || !ALLOWED_UPLOAD_EXTENSIONS.has(ext)) {
    return { ok: false, error: `File extension '.${ext || "none"}' is not allowed.` };
  }

  const objectKey = `tenants/${params.tenantId}/${category}/${Date.now()}-${safeFileName}`;
  return {
    ok: true,
    objectKey,
    safeFileName,
    normalizedContentType: baseContentType,
  };
}

export function isValidTenantStorageKey(tenantId: string, category: string, objectKey: string): boolean {
  const normalizedCategory = category.trim().toLowerCase();
  if (!ALLOWED_STORAGE_CATEGORIES.has(normalizedCategory)) return false;
  if (objectKey.includes("..") || objectKey.includes("\\") || objectKey.includes("%") || objectKey.includes("\0")) {
    return false;
  }
  const prefix = `tenants/${tenantId}/${normalizedCategory}/`;
  if (!objectKey.startsWith(prefix)) return false;
  const remainder = objectKey.slice(prefix.length);
  return /^[a-zA-Z0-9._-]+$/.test(remainder);
}

export async function checkStorageBucket(): Promise<boolean> {
  const s3 = getS3Client();
  await s3.send(new HeadBucketCommand({ Bucket: ASSETS_BUCKET }));
  return true;
}

export async function createPresignedUploadUrl(objectKey: string, contentType: string): Promise<string> {
  const s3 = getS3Client();
  return getSignedUrl(
    s3,
    new PutObjectCommand({ Bucket: ASSETS_BUCKET, Key: objectKey, ContentType: contentType }),
    { expiresIn: 900 }
  );
}

export async function createPresignedDownloadUrl(objectKey: string, fileName?: string): Promise<string> {
  const s3 = getS3Client();
  const safeName = (fileName || objectKey.split("/").pop() || "download").replace(/[^a-zA-Z0-9._-]/g, "_");
  return getSignedUrl(
    s3,
    new GetObjectCommand({
      Bucket: ASSETS_BUCKET,
      Key: objectKey,
      ResponseContentDisposition: `attachment; filename="${safeName}"`,
    }),
    { expiresIn: 900 }
  );
}

export async function putTextObject(objectKey: string, body: string, contentType = "text/plain; charset=utf-8"): Promise<void> {
  const s3 = getS3Client();
  await s3.send(
    new PutObjectCommand({
      Bucket: ASSETS_BUCKET,
      Key: objectKey,
      Body: body,
      ContentType: contentType,
    })
  );
}
