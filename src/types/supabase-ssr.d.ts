declare module '@supabase/ssr' {
  import type { SupabaseClient } from '@supabase/supabase-js';

  type CookieOptions = {
    path?: string;
    domain?: string;
    maxAge?: number;
    expires?: Date;
    httpOnly?: boolean;
    secure?: boolean;
    sameSite?: boolean | 'lax' | 'strict' | 'none';
    [key: string]: unknown;
  };

  type Cookie = {
    name: string;
    value: string;
    options?: CookieOptions;
  };

  type CookieMethods = {
    getAll?: () => { name: string; value: string }[];
    setAll?: (cookies: Cookie[]) => void;
  };

  type ClientOptions = {
    cookies?: CookieMethods;
    [key: string]: unknown;
  };

  export function createBrowserClient(
    supabaseUrl: string,
    supabaseKey: string,
    options?: ClientOptions
  ): SupabaseClient;

  export function createServerClient(
    supabaseUrl: string,
    supabaseKey: string,
    options?: ClientOptions
  ): SupabaseClient;

  export function clearAuthCookiesAtScopes(...args: unknown[]): unknown;
}
