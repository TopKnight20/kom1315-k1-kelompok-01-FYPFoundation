
import { useRef, useState } from 'react';
import { ShieldCheck, Loader2 } from 'lucide-react';
import { supabase } from '../../lib/supabase';
import { useAuth } from '../context/AuthContext';

export function MFAAuth() {
  const { signOut } = useAuth();

  const [factorId, setFactorId] = useState('');
  const [qrCode, setQrCode] = useState('');
  const [secret, setSecret] = useState('');
  const [code, setCode] = useState('');
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');
  const [verified, setVerified] = useState(false);

  const busy = useRef(false);

  async function prepareMFA() {
    if (busy.current || factorId) return;

    busy.current = true;
    setLoading(true);
    setError('');

    try {
      const { data, error } =
        await supabase.auth.mfa.listFactors();

      if (error) throw error;

      const existingFactor = data.totp.find(
        (factor) => factor.status === 'verified'
      );

      // Existing user with MFA enabled
      if (existingFactor) {
        setFactorId(existingFactor.id);
        return;
      }

      // Remove incomplete previous enrollments
      for (const factor of data.all) {
        if (
          factor.factor_type === 'totp' &&
          factor.status === 'unverified'
        ) {
          const { error: removeError } =
            await supabase.auth.mfa.unenroll({
              factorId: factor.id,
            });

          if (removeError) throw removeError;
        }
      }

      // First-time MFA enrollment
      const { data: enrollment, error: enrollError } =
        await supabase.auth.mfa.enroll({
          factorType: 'totp',
          friendlyName: 'FYP Foundation',
          issuer: 'FYP Foundation',
        });

      if (enrollError) throw enrollError;

      setFactorId(enrollment.id);
      setQrCode(enrollment.totp.qr_code);
      setSecret(enrollment.totp.secret);

    } catch (err) {
      setError(
        err instanceof Error
          ? err.message
          : 'Gagal menyiapkan autentikasi.'
      );
    } finally {
      busy.current = false;
      setLoading(false);
    }
  }

  async function verifyMFA() {
    if (busy.current || verified || !factorId) return;

    if (!/^\d{6}$/.test(code)) {
      setError('Masukkan 6 digit kode autentikasi.');
      return;
    }

    busy.current = true;
    setLoading(true);
    setError('');

    try {
      const { error } =
        await supabase.auth.mfa.challengeAndVerify({
          factorId,
          code,
        });

      if (error) throw error;

      setVerified(true);
      setCode('');
      setQrCode('');
      setSecret('');

    } catch (err) {
      setError(
        err instanceof Error
          ? err.message
          : 'Kode autentikasi gagal diverifikasi.'
      );
      setCode('');
    } finally {
      busy.current = false;
      setLoading(false);
    }
  }

  async function handleSignOut() {
    if (busy.current) return;

    busy.current = true;
    setLoading(true);
    setError('');

    try {
      await signOut();
    } catch (err) {
      setError(
        err instanceof Error
          ? err.message
          : 'Gagal keluar dari akun.'
      );
    } finally {
      busy.current = false;
      setLoading(false);
    }
  }

  return (
    <div className="min-h-screen flex items-center justify-center bg-secondary px-4 py-10">
      <div className="w-full max-w-md rounded-2xl bg-white p-8 shadow-lg">

        <div className="flex justify-center mb-4">
          <ShieldCheck className="w-14 h-14 text-primary" />
        </div>

        <h1 className="text-2xl font-bold text-center text-primary">
          Multi-Factor Authentication
        </h1>

        <p className="text-sm text-gray-500 text-center mt-2 mb-6">
          Lindungi akun FYP Foundation Anda.
        </p>

        {!factorId && (
          <button
            type="button"
            onClick={prepareMFA}
            disabled={loading}
            className="w-full rounded-lg bg-primary text-white py-3 font-semibold disabled:opacity-50"
          >
            Lanjutkan Autentikasi
          </button>
        )}

        {qrCode && (
          <div className="mb-6 text-center">
            <p className="text-sm mb-4">
              Scan QR Code menggunakan Google Authenticator
              atau aplikasi authenticator lainnya.
            </p>

            <img
              src={qrCode}
              alt="MFA QR Code"
              className="w-48 h-48 mx-auto"
            />

            <p className="text-xs text-gray-500 mt-4">
              Tidak bisa scan QR? Masukkan setup key berikut:
            </p>

            <p className="text-xs font-mono break-all bg-gray-100 p-3 rounded-lg mt-2 select-all">
              {secret}
            </p>
          </div>
        )}

        {factorId && !verified && (
          <form
            onSubmit={(event) => {
              event.preventDefault();
              void verifyMFA();
            }}
          >
            <label className="block text-sm font-semibold mb-2">
              Kode Autentikasi
            </label>

            <input
              type="text"
              inputMode="numeric"
              autoComplete="one-time-code"
              maxLength={6}
              value={code}
              onChange={(event) =>
                setCode(
                  event.target.value.replace(/\D/g, '')
                )
              }
              placeholder="000000"
              disabled={loading}
              className="w-full border rounded-lg py-3 text-center text-2xl tracking-[0.4em] outline-none focus:border-primary"
            />

            <button
              type="submit"
              disabled={loading || code.length !== 6}
              className="w-full mt-4 rounded-lg bg-primary text-white py-3 font-semibold disabled:opacity-50"
            >
              Verifikasi
            </button>
          </form>
        )}

        {loading && (
          <Loader2 className="animate-spin mx-auto mt-4 text-primary" />
        )}

        {verified && (
          <p className="text-green-600 text-center text-sm mt-4">
            Autentikasi berhasil. Memuat dashboard...
          </p>
        )}

        {error && (
          <p role="alert" className="text-red-600 text-sm text-center mt-4">
            {error}
          </p>
        )}

        <button
          type="button"
          onClick={handleSignOut}
          disabled={loading}
          className="w-full mt-6 text-sm text-gray-500 hover:text-primary disabled:opacity-50"
        >
          Keluar dari akun
        </button>

      </div>
    </div>
  );
}
