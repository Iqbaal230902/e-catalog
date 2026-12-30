import { spawn } from 'node:child_process';
import { once } from 'node:events';

/**
 * Menyiapkan `mysql` atau `mysqldump` untuk database di `url`.
 * Password lewat environment, bukan argumen, supaya tidak terbaca di daftar proses.
 */
export function mysqlCli(program: 'mysql' | 'mysqldump', url: string, args: string[] = []) {
  const { hostname, port, username, password, pathname } = new URL(url);
  const directory = process.env.MYSQL_BIN_DIR;
  const child = spawn(
    directory ? `${directory}/${program}` : program,
    [
      `--host=${hostname}`,
      `--port=${port || '3306'}`,
      `--user=${decodeURIComponent(username)}`,
      '--default-character-set=utf8mb4',
      ...args,
      decodeURIComponent(pathname.slice(1)),
    ],
    { stdio: ['pipe', 'pipe', 'inherit'], env: { ...process.env, MYSQL_PWD: decodeURIComponent(password) } },
  );
  const finished = once(child, 'close').then(([code]) => {
    if (code !== 0) throw new Error(`${program} gagal dengan kode ${String(code)}`);
  });
  return { child, finished };
}
