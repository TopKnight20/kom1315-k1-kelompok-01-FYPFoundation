
import {
  randomBytes,
  createCipheriv,
  createDecipheriv,
} from 'node:crypto';
import { readFileSync } from 'node:fs';

// Ambil key dari file .env tanpa menampilkan nilainya.
const env = readFileSync('supabase/functions/.env', 'utf8');
const match = env.match(/^CRYPTO_KEY=(.+)$/m);

if (!match) {
  throw new Error('CRYPTO_KEY tidak ditemukan');
}

const key = Buffer.from(match[1].trim(), 'base64');

if (key.length !== 32) {
  throw new Error('Key harus 32 byte untuk AES-256');
}

// Data contoh
const plaintext = 'Data rahasia FYP Security Module';

// Enkripsi AES-256-GCM
const iv = randomBytes(12);
const cipher = createCipheriv('aes-256-gcm', key, iv);

const encrypted = Buffer.concat([
  cipher.update(plaintext, 'utf8'),
  cipher.final(),
]);

const authTag = cipher.getAuthTag();
const ciphertext = Buffer.concat([encrypted, authTag]);

// Dekripsi AES-256-GCM
const decipher = createDecipheriv('aes-256-gcm', key, iv);
decipher.setAuthTag(authTag);

const decrypted = Buffer.concat([
  decipher.update(encrypted),
  decipher.final(),
]).toString('utf8');

console.log('Algoritma:', 'AES-256-GCM');
console.log('IV:', iv.toString('base64'));
console.log('Ciphertext:', ciphertext.toString('base64'));
console.log('Hasil dekripsi:', decrypted);
console.log('Data cocok:', decrypted === plaintext);

// Tes integritas: ubah ciphertext satu byte.
const tampered = Buffer.from(ciphertext);
tampered[0] ^= 1;

try {
  const test = createDecipheriv('aes-256-gcm', key, iv);
  test.setAuthTag(tampered.subarray(-16));
  test.update(tampered.subarray(0, -16));
  test.final();

  console.log('Tes integritas: GAGAL');
} catch {
  console.log('Tes integritas: BERHASIL (perubahan data terdeteksi)');
}
