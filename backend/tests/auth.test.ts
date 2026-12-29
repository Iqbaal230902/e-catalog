import { randomUUID } from 'node:crypto';
import { SignJWT } from 'jose';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { DEFAULT_CATEGORIES } from '../src/modules/categories/default-categories.js';
import { isWeakPin, normalizePhone } from '../src/modules/auth/phone-pin.js';
import { resetOwnerPin } from '../src/modules/auth/service.js';
import { createStaff, errorOf, login, PIN, randomPhone, registerOwner, type Account } from './support/accounts.js';
import { buildApp, call, config, prisma } from './support/app.js';

const app = buildApp();
afterAll(() => prisma.$disconnect());

const tryLogin = (phone: string, pin: string) => call(app, 'post', '/auth/login').send({ phone, pin });
const refresh = (refreshToken: string) => call(app, 'post', '/auth/refresh').send({ refreshToken });
const me = (token: string) => call(app, 'get', '/me', token);
const tokensOf = (res: { body: unknown }) => (res.body as { data: { accessToken: string; refreshToken: string } }).data;

describe('nomor HP', () => {
  it.each([
    ['081234567890', '+6281234567890'],
    ['6281234567890', '+6281234567890'],
    ['+62 812-3456-7890', '+6281234567890'],
    ['0812345678', '+62812345678'],
    ['081234567', null],
    ['08123456789012', null],
    ['0212345678', null],
    ['+1 5551234567', null],
    ['', null],
  ])('%s → %s', (input, expected) => {
    expect(normalizePhone(input)).toBe(expected);
  });
});

describe('PIN lemah', () => {
  it.each(['111111', '123456', '654321', '789012', '210987', '567890'])('%s ditolak', (pin) => {
    expect(isWeakPin(pin, '+6281234511223')).toBe(true);
  });
  it('enam digit terakhir nomor HP ditolak', () => {
    expect(isWeakPin('739154', '+6281234739154')).toBe(true);
  });
  it.each(['482913', '112233', '135790'])('%s diterima', (pin) => {
    expect(isWeakPin(pin, '+6281234511223')).toBe(false);
  });
});

describe('POST /auth/register', () => {
  it('membuat warung, OWNER, dan kategori awal', async () => {
    const res = await call(app, 'post', '/auth/register')
      .send({ warungName: '  Warung   Bu Sri ', name: 'Sri', phone: '0813-1111-2222', pin: PIN, timezone: 'Asia/Makassar' })
      .expect(201);
    expect(res.body).toEqual({
      data: {
        accessToken: expect.any(String) as string,
        refreshToken: expect.any(String) as string,
        user: { id: expect.any(String) as string, name: 'Sri', phone: '+6281311112222', role: 'OWNER', mustChangePin: false },
        warung: {
          id: expect.any(String) as string,
          name: 'Warung Bu Sri',
          address: null,
          timezone: 'Asia/Makassar',
          staffCanPurchase: false,
          staffCanChangePrice: true,
          staffCanGiveCredit: true,
          expiryAlertDays: 7,
        },
      },
    });
    const { warung } = (res.body as { data: { warung: { id: string } } }).data;
    const categories = await prisma.category.findMany({ where: { warungId: warung.id }, orderBy: { sortOrder: 'asc' } });
    expect(categories.map((c) => c.name)).toEqual([...DEFAULT_CATEGORIES]);
  });

  it('PIN dan refresh token tidak disimpan apa adanya', async () => {
    const owner = await registerOwner(app);
    const user = await prisma.user.findUniqueOrThrow({ where: { id: owner.userId }, include: { refreshTokens: true } });
    expect(user.pinHash).toMatch(/^\$argon2id\$/);
    expect(user.refreshTokens[0]?.tokenHash).toMatch(/^[0-9a-f]{64}$/);
    expect(user.refreshTokens[0]?.tokenHash).not.toBe(owner.refreshToken);
  });

  it('nomor sama dalam format lain → PHONE_TAKEN', async () => {
    const owner = await registerOwner(app);
    const res = await call(app, 'post', '/auth/register')
      .send({ warungName: 'Lain', name: 'Lain', phone: owner.phone.replace('+62', '0'), pin: PIN, timezone: 'Asia/Jakarta' })
      .expect(409);
    expect(errorOf(res).code).toBe('PHONE_TAKEN');
  });

  it('dua pendaftaran bersamaan dengan nomor sama: satu berhasil, tanpa warung yatim', async () => {
    const phone = randomPhone();
    const warungName = `Balapan ${randomUUID()}`;
    const results = await Promise.all(
      [1, 2].map(() =>
        call(app, 'post', '/auth/register').send({ warungName, name: 'Sri', phone, pin: PIN, timezone: 'Asia/Jakarta' }),
      ),
    );
    expect(results.map((r) => r.status).sort()).toEqual([201, 409]);
    expect(await prisma.warung.count({ where: { name: warungName } })).toBe(1);
  });

  it('PIN lemah dan field salah ditolak', async () => {
    const body = { warungName: 'Warung', name: 'Sri', phone: randomPhone(), pin: '123456', timezone: 'Asia/Jakarta' };
    expect(errorOf(await call(app, 'post', '/auth/register').send(body).expect(400)).code).toBe('WEAK_PIN');

    const res = await call(app, 'post', '/auth/register')
      .send({ warungName: ' a ', name: '', phone: '123', pin: '12', timezone: 'Asia/Tokyo', role: 'OWNER' })
      .expect(400);
    expect(errorOf(res)).toMatchObject({
      code: 'VALIDATION_ERROR',
      details: {
        fields: {
          warungName: 'Isi nama warung',
          name: 'Isi nama Anda',
          phone: 'Nomor HP belum benar',
          pin: 'PIN harus 6 digit',
          timezone: 'Pilih zona waktu',
          role: 'Field tidak dikenal',
        },
      },
    });
  });
});

describe('POST /auth/login', () => {
  it('nomor tidak terdaftar dan PIN salah membalas error yang sama', async () => {
    const owner = await registerOwner(app);
    const unknown = await tryLogin(randomPhone(), PIN).expect(401);
    const wrong = await tryLogin(owner.phone, '739154').expect(401);
    expect(errorOf(unknown).code).toBe('INVALID_CREDENTIALS');
    expect(errorOf(wrong).code).toBe('INVALID_CREDENTIALS');
  });

  it('5 kali salah mengunci 15 menit, juga untuk PIN yang benar', async () => {
    const owner = await registerOwner(app);
    for (let i = 0; i < 4; i++) await tryLogin(owner.phone, '739154').expect(401);
    await tryLogin(owner.phone, '739154').expect(423);

    const locked = await tryLogin(owner.phone, PIN).expect(423);
    expect(errorOf(locked).code).toBe('ACCOUNT_LOCKED');
    const seconds = errorOf(locked).details.retryAfterSeconds as number;
    expect(seconds).toBeGreaterThan(14 * 60);
    expect(seconds).toBeLessThanOrEqual(15 * 60);

    await prisma.user.update({ where: { id: owner.userId }, data: { lockedUntil: new Date(Date.now() - 1000) } });
    await tryLogin(owner.phone, PIN).expect(200);
    const user = await prisma.user.findUniqueOrThrow({ where: { id: owner.userId } });
    expect(user).toMatchObject({ failedAttempts: 0, lockedUntil: null });
  });

  it('setelah masa kunci habis, hitungan mulai dari awal', async () => {
    const owner = await registerOwner(app);
    await prisma.user.update({
      where: { id: owner.userId },
      data: { failedAttempts: 5, lockedUntil: new Date(Date.now() - 1000) },
    });
    for (let i = 0; i < 4; i++) await tryLogin(owner.phone, '739154').expect(401);
    await tryLogin(owner.phone, '739154').expect(423);
  });

  it('berhasil masuk mengembalikan hitungan ke 0', async () => {
    const owner = await registerOwner(app);
    for (let i = 0; i < 4; i++) await tryLogin(owner.phone, '739154').expect(401);
    await tryLogin(owner.phone, PIN).expect(200);
    await tryLogin(owner.phone, '739154').expect(401);
  });

  it('tebakan bersamaan tetap terhitung semua', async () => {
    const owner = await registerOwner(app);
    const results = await Promise.all(Array.from({ length: 8 }, () => tryLogin(owner.phone, '739154')));
    expect(results.filter((r) => r.status === 401)).toHaveLength(4);
    expect(results.filter((r) => r.status === 423)).toHaveLength(4);
  });

  it('akun nonaktif hanya diberi tahu jika PIN benar', async () => {
    const owner = await registerOwner(app);
    const staff = await createStaff(app, owner.warungId);
    await prisma.user.update({ where: { id: staff.userId }, data: { isActive: false } });
    expect(errorOf(await tryLogin(staff.phone, '739154').expect(401)).code).toBe('INVALID_CREDENTIALS');
    expect(errorOf(await tryLogin(staff.phone, PIN).expect(403)).code).toBe('ACCOUNT_INACTIVE');
  });
});

describe('access token', () => {
  const sign = (sub: string, fid: string, exp: number, secret = config.jwtSecret) =>
    new SignJWT({ fid }).setProtectedHeader({ alg: 'HS256' }).setSubject(sub).setExpirationTime(exp).sign(new TextEncoder().encode(secret));
  const now = () => Math.floor(Date.now() / 1000);

  it('GET /me membalas akun dan warung', async () => {
    const owner = await registerOwner(app);
    const res = await me(owner.token).expect(200);
    expect(res.body).toMatchObject({ data: { user: { id: owner.userId, role: 'OWNER' }, warung: { id: owner.warungId } } });
  });

  it('kedaluwarsa → TOKEN_EXPIRED; kosong, rusak, atau kunci lain → SESSION_EXPIRED', async () => {
    const owner = await registerOwner(app);
    expect(errorOf(await me(await sign(owner.userId, randomUUID(), now() - 10)).expect(401)).code).toBe('TOKEN_EXPIRED');
    expect(errorOf(await call(app, 'get', '/me').expect(401)).code).toBe('SESSION_EXPIRED');
    expect(errorOf(await me('rusak').expect(401)).code).toBe('SESSION_EXPIRED');
    const forged = await sign(owner.userId, randomUUID(), now() + 900, 'kunci-lain-yang-juga-minimal-32-karakter');
    expect(errorOf(await me(forged).expect(401)).code).toBe('SESSION_EXPIRED');
  });

  it('E21: STAFF dinonaktifkan saat tokennya masih berlaku → ACCOUNT_INACTIVE', async () => {
    const owner = await registerOwner(app);
    const staff = await createStaff(app, owner.warungId);
    await me(staff.token).expect(200);
    await prisma.user.update({ where: { id: staff.userId }, data: { isActive: false } });
    expect(errorOf(await me(staff.token).expect(403)).code).toBe('ACCOUNT_INACTIVE');
    expect(errorOf(await refresh(staff.refreshToken).expect(403)).code).toBe('ACCOUNT_INACTIVE');
  });
});

describe('POST /auth/refresh', () => {
  let owner: Account;
  beforeAll(async () => {
    owner = await registerOwner(app);
  });

  const backdate = (userId: string, seconds: number) =>
    prisma.refreshToken.updateMany({
      where: { userId, rotatedAt: { not: null } },
      data: { rotatedAt: new Date(Date.now() - seconds * 1000) },
    });

  it('merotasi token, dan token lama masih diterima dalam 60 detik', async () => {
    const session = await login(app, owner.phone);
    const first = tokensOf(await refresh(session.refreshToken).expect(200));
    expect(first.refreshToken).not.toBe(session.refreshToken);
    await me(first.accessToken).expect(200);
    await backdate(owner.userId, 50);
    await refresh(session.refreshToken).expect(200);
    await refresh(first.refreshToken).expect(200);
  });

  it('E22: dipakai ulang setelah penggantinya terpakai → seluruh keluarga token dicabut', async () => {
    const other = await login(app, owner.phone);
    const session = await login(app, owner.phone);
    const second = tokensOf(await refresh(session.refreshToken).expect(200));
    const latest = tokensOf(await refresh(second.refreshToken).expect(200));
    await backdate(owner.userId, 61);

    expect(errorOf(await refresh(session.refreshToken).expect(401)).code).toBe('SESSION_EXPIRED');
    expect(errorOf(await refresh(latest.refreshToken).expect(401)).code).toBe('SESSION_EXPIRED');
    expect(errorOf(await me(latest.accessToken).expect(401)).code).toBe('SESSION_EXPIRED');
    // Sesi di HP lain tidak ikut berakhir.
    await me(other.token).expect(200);
  });

  it('E22b: respons hilang dan baru dicoba lagi setelah 60 detik → sesi tetap hidup', async () => {
    const session = await login(app, owner.phone);
    await refresh(session.refreshToken).expect(200); // Responsnya tidak pernah sampai ke HP.
    await backdate(owner.userId, 3600);
    const retried = tokensOf(await refresh(session.refreshToken).expect(200));
    await me(retried.accessToken).expect(200);
    await refresh(retried.refreshToken).expect(200);
  });

  it('pencuri memakai token lama lebih dulu: refresh pemilik mengakhiri sesi keduanya', async () => {
    const session = await login(app, owner.phone);
    const victim = tokensOf(await refresh(session.refreshToken).expect(200));
    await backdate(owner.userId, 61);
    const thief = tokensOf(await refresh(session.refreshToken).expect(200));

    expect(errorOf(await refresh(victim.refreshToken).expect(401)).code).toBe('SESSION_EXPIRED');
    await me(thief.accessToken).expect(401);
    await refresh(thief.refreshToken).expect(401);
  });

  it('dua refresh bersamaan dengan token sama sama-sama berhasil', async () => {
    const session = await login(app, owner.phone);
    const results = await Promise.all([refresh(session.refreshToken), refresh(session.refreshToken)]);
    expect(results.map((r) => r.status)).toEqual([200, 200]);
  });

  it('token kedaluwarsa atau tidak dikenal → SESSION_EXPIRED', async () => {
    const other = await registerOwner(app);
    await prisma.refreshToken.updateMany({ where: { userId: other.userId }, data: { expiresAt: new Date(Date.now() - 1000) } });
    expect(errorOf(await refresh(other.refreshToken).expect(401)).code).toBe('SESSION_EXPIRED');
    expect(errorOf(await refresh('tidak-dikenal').expect(401)).code).toBe('SESSION_EXPIRED');
  });
});

describe('POST /auth/logout', () => {
  it('mengakhiri sesi ini saja', async () => {
    const owner = await registerOwner(app);
    const other = await login(app, owner.phone);
    await call(app, 'post', '/auth/logout', owner.token).send({ refreshToken: owner.refreshToken }).expect(204);
    await refresh(owner.refreshToken).expect(401);
    await me(owner.token).expect(401);
    await me(other.token).expect(200);
  });
});

describe('POST /me/pin', () => {
  const change = (token: string, currentPin: string, newPin: string) =>
    call(app, 'post', '/me/pin', token).send({ currentPin, newPin });

  it('mengganti PIN, sesi lain berakhir, sesi ini tetap hidup', async () => {
    const owner = await registerOwner(app);
    const other = await login(app, owner.phone);
    await change(owner.token, PIN, '739154').expect(204);
    await me(owner.token).expect(200);
    await refresh(owner.refreshToken).expect(200);
    await me(other.token).expect(401);
    await refresh(other.refreshToken).expect(401);
    await tryLogin(owner.phone, PIN).expect(401);
    await tryLogin(owner.phone, '739154').expect(200);
  });

  it('PIN baru lemah atau sama ditolak', async () => {
    const owner = await registerOwner(app);
    expect(errorOf(await change(owner.token, PIN, '111111').expect(400)).code).toBe('WEAK_PIN');
    expect(errorOf(await change(owner.token, PIN, PIN).expect(400)).code).toBe('VALIDATION_ERROR');
  });

  it('PIN lama yang salah ikut mengunci akun', async () => {
    const owner = await registerOwner(app);
    for (let i = 0; i < 4; i++) {
      expect(errorOf(await change(owner.token, '739154', '846205').expect(401)).code).toBe('INVALID_CREDENTIALS');
    }
    await change(owner.token, '739154', '846205').expect(423);
    expect(errorOf(await change(owner.token, PIN, '846205').expect(423)).code).toBe('ACCOUNT_LOCKED');
  });

  it('PIN sementara: hanya /me, /me/pin, dan /auth yang terbuka sampai diganti', async () => {
    const owner = await registerOwner(app);
    const staff = await createStaff(app, owner.warungId, true);
    await me(staff.token).expect(200);
    expect(errorOf(await call(app, 'get', '/categories', staff.token).expect(403)).code).toBe('PIN_CHANGE_REQUIRED');
    await change(staff.token, PIN, '739154').expect(204);
    await call(app, 'get', '/categories', staff.token).expect(200);
  });
});

describe('reset PIN oleh admin', () => {
  it('menetapkan PIN acak, membuka kunci, dan mengakhiri semua sesi', async () => {
    const owner = await registerOwner(app);
    await prisma.user.update({
      where: { id: owner.userId },
      data: { failedAttempts: 5, lockedUntil: new Date(Date.now() + 60_000) },
    });
    const { pin } = await resetOwnerPin(prisma, owner.phone);
    await me(owner.token).expect(401);
    const res = await tryLogin(owner.phone, pin).expect(200);
    expect(res.body).toMatchObject({ data: { user: { mustChangePin: true } } });
  });

  it('menolak akun penjaga', async () => {
    const owner = await registerOwner(app);
    const staff = await createStaff(app, owner.warungId);
    await expect(resetOwnerPin(prisma, staff.phone)).rejects.toThrow('penjaga');
  });
});

describe('batas laju', () => {
  it('sesi yang sudah berakhir dibatasi per IP, sesi yang sah tidak ikut terhitung', async () => {
    const limited = buildApp({ rateLimits: { auth: 1000, general: 1000, unauthorized: 3 } });
    const active = await registerOwner(app);
    const ended = await registerOwner(app);
    await call(app, 'post', '/auth/logout', ended.token).send({ refreshToken: ended.refreshToken }).expect(204);

    for (let i = 0; i < 10; i++) await call(limited, 'get', '/me', active.token).expect(200);
    for (let i = 0; i < 3; i++) await call(limited, 'get', '/me', ended.token).expect(401);
    const res = await call(limited, 'get', '/me', ended.token).expect(429);
    expect(errorOf(res).code).toBe('RATE_LIMITED');
  });

  it('masuk dan daftar dibatasi per IP dengan Retry-After', async () => {
    const limited = buildApp({ rateLimits: { auth: 2, general: 100, unauthorized: 1000 } });
    const attempt = () => call(limited, 'post', '/auth/login').send({ phone: randomPhone(), pin: PIN });
    await attempt().expect(401);
    await attempt().expect(401);
    const res = await attempt().expect(429);
    expect(errorOf(res).code).toBe('RATE_LIMITED');
    expect(Number(res.headers['retry-after'])).toBeGreaterThan(0);
  });

  it('endpoint lain dibatasi per pengguna, bukan per IP', async () => {
    const limited = buildApp({ rateLimits: { auth: 100, general: 2, unauthorized: 1000 } });
    const [a, b] = [await registerOwner(limited), await registerOwner(limited)];
    await call(limited, 'get', '/me', a.token).expect(200);
    await call(limited, 'get', '/me', a.token).expect(200);
    await call(limited, 'get', '/me', a.token).expect(429);
    await call(limited, 'get', '/me', b.token).expect(200);
  });
});
