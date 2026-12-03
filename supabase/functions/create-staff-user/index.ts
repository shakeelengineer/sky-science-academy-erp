import { createClient } from 'npm:@supabase/supabase-js@2';

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

Deno.serve(async (request: Request) => {
  if (request.method === 'OPTIONS') return new Response('ok', { headers: cors });
  if (request.method !== 'POST') return json({ error: 'Method not allowed.' }, 405);

  const url = Deno.env.get('SUPABASE_URL');
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY');
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  const authorization = request.headers.get('Authorization');
  if (!url || !anonKey || !serviceKey || !authorization) return json({ error: 'Service is not configured.' }, 500);

  const callerClient = createClient(url, anonKey, { global: { headers: { Authorization: authorization } } });
  const bearerToken = authorization.replace(/^Bearer\s+/i, '');
  const { data: authData, error: authError } = await callerClient.auth.getUser(bearerToken);
  if (authError || !authData.user) return json({ error: 'Sign in again to continue.' }, 401);

  const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: actor, error: actorError } = await admin.from('profiles')
    .select('academy_id,role,is_active').eq('id', authData.user.id).single();
  if (actorError || !actor?.is_active || !['director', 'principal'].includes(actor.role)) {
    return json({ error: 'Only an active academy director or principal can create staff accounts.' }, 403);
  }

  let input: Record<string, unknown>;
  try { input = await request.json(); } catch { return json({ error: 'Invalid request body.' }, 400); }
  const email = typeof input.email === 'string' ? input.email.trim().toLowerCase() : '';
  const password = typeof input.password === 'string' ? input.password : '';
  const fullName = typeof input.full_name === 'string' ? input.full_name.trim() : '';
  const phone = typeof input.phone === 'string' ? input.phone.trim() : '';
  const role = input.role;
  if (input.academy_id !== actor.academy_id) return json({ error: 'Academy mismatch.' }, 403);
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || fullName.length < 2 || password.length < 12 ||
      !['principal','accountant','teacher'].includes(String(role))) {
    return json({ error: 'Enter a valid email and name, a password with at least 12 characters, and an allowed staff role.' }, 400);
  }

  const { data: created, error: createError } = await admin.auth.admin.createUser({
    email, password, email_confirm: true, user_metadata: { full_name: fullName },
  });
  if (createError || !created.user) return json({ error: createError?.message ?? 'Could not create the account.' }, 400);

  const { error: profileError } = await admin.from('profiles').insert({
    id: created.user.id, academy_id: actor.academy_id, email, role, full_name: fullName,
    phone: phone || null, is_active: true,
  });
  if (profileError) {
    await admin.auth.admin.deleteUser(created.user.id);
    return json({ error: 'Account setup failed. No staff account was kept.' }, 500);
  }
  return json({ id: created.user.id, email, role }, 201);
});

function json(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, 'Content-Type': 'application/json' },
  });
}
