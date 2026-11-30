
import React, {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
} from 'react';

import type { Session, User } from '@supabase/supabase-js';
import { supabase } from '../../lib/supabase';

export type UserRole = 'student' | 'tutor' | 'admin';

const DEFAULT_SIGNUP_ROLE: Exclude<UserRole, 'admin'> = 'student';

interface AuthContextValue {
  session: Session | null;
  user: User | null;
  role: UserRole | null;
  isAuthLoading: boolean;
  isMFAVerified: boolean;
  authError: string | null;
  signIn: (email: string, password: string) => Promise<void>;
  signInWithGoogle: () => Promise<void>;
  signUp: (
    email: string,
    password: string,
    fullName: string
  ) => Promise<void>;
  signOut: () => Promise<void>;
  clearAuthError: () => void;
}

const AuthContext = createContext<AuthContextValue | undefined>(
  undefined
);

function normalizeRole(role: unknown): UserRole | null {
  if (
    role === 'student' ||
    role === 'tutor' ||
    role === 'admin'
  ) {
    return role;
  }

  return null;
}

function getRedirectUrl() {
  return `${window.location.origin}${import.meta.env.BASE_URL}`;
}

// NEW: Check MFA level locally without extra API requests
function hasVerifiedMFA(session: Session | null): boolean {
  if (!session) return false;

  try {
    const payload = session.access_token.split('.')[1];

    const base64 = payload
      .replace(/-/g, '+')
      .replace(/_/g, '/');

    const decoded = JSON.parse(atob(base64));

    return decoded.aal === 'aal2';
  } catch {
    return false;
  }
}

// Existing role retrieval
async function getRoleForUser(
  user: User | null
): Promise<UserRole | null> {
  if (!user) {
    return null;
  }

  const { data, error } = await supabase
    .from('profiles')
    .select('role')
    .eq('id', user.id)
    .maybeSingle();

  if (!error) {
    const roleFromProfile = normalizeRole(data?.role);

    if (roleFromProfile) {
      return roleFromProfile;
    }
  }

  return normalizeRole(user.user_metadata?.role) ?? 'student';
}

export function AuthProvider({
  children,
}: {
  children: React.ReactNode;
}) {
  const [session, setSession] = useState<Session | null>(null);
  const [role, setRole] = useState<UserRole | null>(null);
  const [isAuthLoading, setIsAuthLoading] = useState(true);
  const [authError, setAuthError] = useState<string | null>(null);

  // NEW: MFA verification state derived from the session
  const isMFAVerified = hasVerifiedMFA(session);

  useEffect(() => {
    let active = true;
    let revision = 0;

    let timer: ReturnType<typeof setTimeout> | undefined;

    let verifiedUserId: string | null = null;

    // Remove the old custom authentication cache
    try {
      window.localStorage.removeItem('fyp-auth-snapshot');
    } catch {
      // Ignore storage failures
    }

    const { data } = supabase.auth.onAuthStateChange(
      (event, nextSession) => {
        if (!active) return;

        setSession(nextSession);

        // Logged out
        if (!nextSession) {
          revision++;
          clearTimeout(timer);

          verifiedUserId = null;

          setRole(null);
          setIsAuthLoading(false);
          return;
        }

        // Logged in but MFA has not been verified
        if (!hasVerifiedMFA(nextSession)) {
          revision++;
          clearTimeout(timer);

          verifiedUserId = null;

          setRole(null);
          setIsAuthLoading(false);
          return;
        }

        // Preserve the existing dashboard during token refresh
        // or repeated auth events for the same verified user
        if (verifiedUserId === nextSession.user.id) {
          return;
        }

        // MFA verified: retrieve the existing user role
        const currentRevision = ++revision;

        clearTimeout(timer);

        setRole(null);
        setIsAuthLoading(true);

        // Run database requests outside the auth callback
        timer = setTimeout(async () => {
          try {
            const nextRole = await getRoleForUser(
              nextSession.user
            );

            if (!active || currentRevision !== revision) {
              return;
            }

            verifiedUserId = nextSession.user.id;

            setRole(nextRole);
            setAuthError(null);
          } catch (err) {
            if (!active || currentRevision !== revision) {
              return;
            }

            setRole(null);

            setAuthError(
              err instanceof Error
                ? err.message
                : 'Gagal memuat data pengguna.'
            );
          } finally {
            if (active && currentRevision === revision) {
              setIsAuthLoading(false);
            }
          }
        }, 0);
      }
    );

    return () => {
      active = false;
      revision++;

      clearTimeout(timer);
      data.subscription.unsubscribe();
    };
  }, []);

  // Existing email/password login
  const signIn = useCallback(
    async (email: string, password: string) => {
      setAuthError(null);

      const { error } =
        await supabase.auth.signInWithPassword({
          email: email.trim(),
          password,
        });

      if (error) {
        setAuthError(error.message);
        throw error;
      }
    },
    []
  );

  // Existing Google login
  const signInWithGoogle = useCallback(async () => {
    setAuthError(null);

    const { error } = await supabase.auth.signInWithOAuth({
      provider: 'google',
      options: {
        redirectTo: getRedirectUrl(),
      },
    });

    if (error) {
      setAuthError(error.message);
      throw error;
    }
  }, []);

  // Existing registration
  const signUp = useCallback(
    async (
      email: string,
      password: string,
      fullName: string
    ) => {
      setAuthError(null);

      const cleanedEmail = email.trim();
      const cleanedFullName = fullName.trim();

      const { error } = await supabase.auth.signUp({
        email: cleanedEmail,
        password,
        options: {
          emailRedirectTo: getRedirectUrl(),
          data: {
            full_name: cleanedFullName,
            name: cleanedFullName,
            role: DEFAULT_SIGNUP_ROLE,
          },
        },
      });

      if (error) {
        setAuthError(error.message);
        throw error;
      }
    },
    []
  );

  // Existing logout
  const signOut = useCallback(async () => {
    setAuthError(null);

    const { error } = await supabase.auth.signOut();

    if (error) {
      setAuthError(error.message);
      throw error;
    }
  }, []);

  const clearAuthError = useCallback(
    () => setAuthError(null),
    []
  );

  const value = useMemo<AuthContextValue>(
    () => ({
      session,
      user: session?.user ?? null,
      role,
      isAuthLoading,
      isMFAVerified,
      authError,
      signIn,
      signInWithGoogle,
      signUp,
      signOut,
      clearAuthError,
    }),
    [
      authError,
      clearAuthError,
      isAuthLoading,
      isMFAVerified,
      role,
      session,
      signIn,
      signInWithGoogle,
      signUp,
      signOut,
    ]
  );

  return (
    <AuthContext.Provider value={value}>
      {children}
    </AuthContext.Provider>
  );
}

export function useAuth() {
  const context = useContext(AuthContext);

  if (!context) {
    throw new Error(
      'useAuth must be used within AuthProvider'
    );
  }

  return context;
}
