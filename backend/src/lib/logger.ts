import { pino, type Logger } from 'pino';

export function createLogger(level: string): Logger {
  return pino({
    level,
    redact: {
      paths: ['req.headers.authorization', '*.pin', '*.currentPin', '*.newPin', '*.accessToken', '*.refreshToken'],
      censor: '[disamarkan]',
    },
  });
}
