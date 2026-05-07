import { S3Client, PutObjectCommand } from "@aws-sdk/client-s3";
import { v4 as uuidv4 } from "uuid";
import Busboy from "busboy";

const s3Client = new S3Client({});
const BUCKET_NAME = process.env.S3_BUCKET;
const UPLOAD_PREFIX = process.env.UPLOAD_PREFIX;

export const handler = async (event) => {
    return new Promise((resolve, reject) => {
        const busboy = Busboy({ 
            headers: { 'content-type': event.headers['content-type'] || event.headers['Content-Type'] },
            limits: { fileSize: 10 * 1024 * 1024 } 
        });

        let fileUploadPromise;

        busboy.on('file', (name, file, info) => {
            const { filename, mimeType } = info;
            const allowedExtensions = ['jpg', 'jpeg', 'png', 'gif', 'webp'];
            const fileExtension = filename.split('.').pop().toLowerCase();
            
            if (!allowedExtensions.includes(fileExtension)) {
                return resolve({
                    statusCode: 400,
                    body: JSON.stringify({ message: "Formato no permitido. Use jpg, png, gif o webp." })
                });
            }

            const key = `${UPLOAD_PREFIX}${uuidv4()}.${fileExtension}`;

            fileUploadPromise = s3Client.send(new PutObjectCommand({
                Bucket: BUCKET_NAME,
                Key: key,
                Body: file, 
                ContentType: mimeType,
                ServerSideEncryption: "AES256" 
            }));
        });

        busboy.on('finish', async () => {
            try {
                await fileUploadPromise;
                resolve({
                    statusCode: 201,
                    body: JSON.stringify({ message: "Carga exitosa", status: "processing" })
                });
            } catch (err) {
                resolve({ statusCode: 500, body: JSON.stringify({ message: "Error en S3" }) });
            }
        });

        const encoding = event.isBase64Encoded ? 'base64' : 'utf8';
        busboy.write(Buffer.from(event.body, encoding));
        busboy.end();
    });
};