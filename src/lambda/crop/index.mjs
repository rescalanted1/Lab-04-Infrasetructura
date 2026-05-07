import { S3Client, GetObjectCommand, PutObjectCommand } from "@aws-sdk/client-s3";
import sharp from "sharp";

const s3Client = new S3Client({});
const BUCKET = process.env.S3_BUCKET;
const PROCESSED_PREFIX = process.env.PROCESSED_PREFIX; 
export const handler = async (event) => {
    const batchItemFailures = [];

    for (const record of event.Records) {
        let objectKey;
        try {
            
            const sqsBody = JSON.parse(record.body);
            
            const s3Event = sqsBody.Records ? sqsBody.Records[0] : JSON.parse(sqsBody.Message).Records[0];
            objectKey = decodeURIComponent(s3Event.s3.object.key.replace(/\+/g, " "));

            console.log(`Iniciando procesamiento: ${objectKey}`);

            
            const getObjectRes = await s3Client.send(new GetObjectCommand({
                Bucket: BUCKET,
                Key: objectKey
            }));

            const chunks = [];
            for await (const chunk of getObjectRes.Body) {
                chunks.push(chunk);
            }
            const inputBuffer = Buffer.concat(chunks);

            const circleMask = Buffer.from(
                '<svg><circle cx="20" cy="20" r="20" /></svg>'
            );

            const processedBuffer = await sharp(inputBuffer)
                .resize(40, 40, { fit: 'cover' })
                .composite([{
                    input: circleMask,
                    blend: 'dest-in'
                }])
                .png()
                .toBuffer();

            const fileName = objectKey.split('/').pop().split('.')[0];
            const newKey = `${PROCESSED_PREFIX}${fileName}_circular.png`;

            await s3Client.send(new PutObjectCommand({
                Bucket: BUCKET,
                Key: newKey,
                Body: processedBuffer,
                ContentType: "image/png",
                ServerSideEncryption: "AES256" 
            }));

            console.log(`Éxito: Archivo guardado en ${newKey}`);

        } catch (error) {
            console.error(`Error en record ${record.messageId}:`, error.message);
            
            batchItemFailures.push({ itemIdentifier: record.messageId });
        }
    }

    return { batchItemFailures };
};