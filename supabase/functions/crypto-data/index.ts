
import { createClient } from 'npm:@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

function jsonResponse(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      ...corsHeaders,
      'Content-Type': 'application/json',
    },
  });
}

function toBase64(bytes: Uint8Array): string {
  let binary = '';
  for (const byte of bytes) {
    binary += String.fromCharCode(byte);
  }
  return btoa(binary);
}

function fromBase64(value: string): Uint8Array {
  const binary = atob(value);
  return Uint8Array.from(binary, (char) => char.charCodeAt(0));
}

async function getEncryptionKey(): Promise<CryptoKey> {
  const secret = Deno.env.get('CRYPTO_KEY');

  if (!secret) {
    throw new Error('CRYPTO_KEY belum dikonfigurasi');
  }

  const rawKey = fromBase64(secret);

  if (rawKey.length !== 32) {
    throw new Error('AES-256 membutuhkan key sepanjang 32 byte');
  }

  return await crypto.subtle.importKey(
    'raw',
    rawKey,
    { name: 'AES-GCM' },
    false,
    ['encrypt', 'decrypt'],
  );
}

async function encryptData(plaintext: string) {
  const key = await getEncryptionKey();

  // AES-GCM menggunakan IV acak 96 bit.
  const iv = crypto.getRandomValues(new Uint8Array(12));

  const encrypted = await crypto.subtle.encrypt(
    {
      name: 'AES-GCM',
      iv,
      tagLength: 128,
    },
    key,
    new TextEncoder().encode(plaintext),
  );

  return {
    version: 1,
    algorithm: 'AES-256-GCM',
    iv: toBase64(iv),
    ciphertext: toBase64(new Uint8Array(encrypted)),
  };
}

async function decryptData(envelope: {
  version: number;
  algorithm: string;
  iv: string;
  ciphertext: string;
}) {
  if (
    envelope.version !== 1 ||
    envelope.algorithm !== 'AES-256-GCM'
  ) {
    throw new Error('Format enkripsi tidak valid');
  }

  const key = await getEncryptionKey();
  const iv = fromBase64(envelope.iv);
  const ciphertext = fromBase64(envelope.ciphertext);

  if (iv.length !== 12 || ciphertext.length < 16) {
    throw new Error('Data enkripsi tidak valid');
  }

  const decrypted = await crypto.subtle.decrypt(
    {
      name: 'AES-GCM',
      iv,
      tagLength: 128,
    },
    key,
    ciphertext,
  );

  return new TextDecoder().decode(decrypted);
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  if (req.method !== 'POST') {
    return jsonResponse({ error: 'Method not allowed' }, 405);
  }

  try {
    // Validasi pengguna yang sedang login.
    const authHeader = req.headers.get('Authorization');

    if (!authHeader?.startsWith('Bearer ')) {
      return jsonResponse({ error: 'Unauthorized' }, 401);
    }

    const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
    const supabaseKey = Deno.env.get('SUPABASE_ANON_KEY')!;

    const supabase = createClient(supabaseUrl, supabaseKey);

    const token = authHeader.substring(7);

    const { data: { user }, error: authError } =
      await supabase.auth.getUser(token);

if (authError || !user) {
  return jsonResponse({ error: 'Invalid session' }, 401);
}

try {
  const payload = token.split('.')[1]
    .replace(/-/g, '+')
    .replace(/_/g, '/');

  const claims = JSON.parse(atob(payload));

  if (claims.aal !== 'aal2') {
    return jsonResponse(
      { error: 'MFA verification required' },
      403
    );
  }
} catch {
  return jsonResponse({ error: 'Invalid token' }, 401);
}

const body = await req.json();

    if (body.action === 'encrypt') {
      if (
        typeof body.plaintext !== 'string' ||
        body.plaintext.length > 16000
      ) {
        return jsonResponse({ error: 'Invalid plaintext' }, 400);
      }

      const result = await encryptData(body.plaintext);

      return jsonResponse({
        success: true,
        data: result,
      });
    }

    if (body.action === 'decrypt') {
      if (
        !body.data ||
        typeof body.data.iv !== 'string' ||
        typeof body.data.ciphertext !== 'string'
      ) {
        return jsonResponse({ error: 'Invalid encrypted data' }, 400);
      }

      const plaintext = await decryptData(body.data);

      return jsonResponse({
        success: true,
        plaintext,
      });
    }

    return jsonResponse({ error: 'Invalid action' }, 400);

  } catch (error) {
    console.error('Crypto operation failed:', error);

    return jsonResponse({
      error: 'Cryptographic operation failed',
    }, 500);
  }
});
