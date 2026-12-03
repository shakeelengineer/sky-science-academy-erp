const projectUrl = process.env.SUPABASE_URL;
const serviceKey = process.env.SUPABASE_SERVICE_ROLE_KEY;
const expectedRef = process.env.SKYPRO_PROJECT_REF;
const testPassword = process.env.SKYPRO_TEST_PASSWORD;

if (process.env.SKYPRO_ALLOW_TEST_TENANT !== 'YES') {
  throw new Error('Set SKYPRO_ALLOW_TEST_TENANT=YES after confirming the target is a non-production test project.');
}
if (!projectUrl || !serviceKey || !expectedRef || !testPassword) {
  throw new Error('Set SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, SKYPRO_PROJECT_REF, and SKYPRO_TEST_PASSWORD.');
}
if (new URL(projectUrl).hostname.split('.')[0] !== expectedRef) {
  throw new Error('SUPABASE_URL does not match SKYPRO_PROJECT_REF.');
}
if (testPassword.length < 12) throw new Error('SKYPRO_TEST_PASSWORD must contain at least 12 characters.');

const headers = {
  apikey: serviceKey,
  Authorization: `Bearer ${serviceKey}`,
  'Content-Type': 'application/json',
};

async function api(path, options = {}) {
  const response = await fetch(`${projectUrl.replace(/\/$/, '')}${path}`, {
    ...options,
    headers: { ...headers, Prefer: 'return=representation', ...options.headers },
  });
  const body = await response.text();
  if (!response.ok) throw new Error(`Supabase request failed (${response.status}): ${body}`);
  return body ? JSON.parse(body) : null;
}

const [academy] = await api('/rest/v1/academies?on_conflict=code&select=id', {
  method: 'POST',
  headers: { Prefer: 'resolution=merge-duplicates,return=representation' },
  body: JSON.stringify({ code: 'SKYTEST', name: 'SkyPro Test Academy', is_active: true }),
});
const grades = ['6th', '7th', '8th', '9th', '10th'];
await api('/rest/v1/classes?on_conflict=academy_id,grade,section', {
  method: 'POST',
  headers: { Prefer: 'resolution=merge-duplicates,return=minimal' },
  body: JSON.stringify(grades.map((grade) => ({ academy_id: academy.id, grade, section: 'A' }))),
});

const users = await api('/auth/v1/admin/users?page=1&per_page=1000');
const roles = [
  ['director', 'director@skypro.test', 'Test Director'],
  ['principal', 'principal@skypro.test', 'Test Principal'],
  ['accountant', 'accountant@skypro.test', 'Test Accountant'],
  ['teacher', 'teacher@skypro.test', 'Test Teacher'],
];

for (const [role, email, fullName] of roles) {
  let user = users.users.find((candidate) => candidate.email?.toLowerCase() === email);
  if (!user) {
    const created = await api('/auth/v1/admin/users', {
      method: 'POST',
      body: JSON.stringify({ email, password: testPassword, email_confirm: true, user_metadata: { full_name: fullName } }),
    });
    user = created.user ?? created;
  }
  const existing = await api(`/rest/v1/profiles?id=eq.${encodeURIComponent(user.id)}&select=academy_id`);
  if (existing.length && existing[0].academy_id !== academy.id) {
    throw new Error(`Refusing to move ${email} from its existing academy.`);
  }
  await api('/rest/v1/profiles?on_conflict=id', {
    method: 'POST',
    headers: { Prefer: 'resolution=merge-duplicates,return=minimal' },
    body: JSON.stringify({
      id: user.id, academy_id: academy.id, email, role, full_name: fullName, is_active: true,
    }),
  });
}

console.log('SKYTEST academy and director, principal, accountant, and teacher test users are ready.');
console.log('Use the value supplied through SKYPRO_TEST_PASSWORD to sign in; it was not printed.');
