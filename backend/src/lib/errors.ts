/** Error yang aman ditampilkan ke klien. Daftar kode ada di api-contract.md bagian 10. */
export class AppError extends Error {
  constructor(
    readonly code: string,
    readonly httpStatus: number,
    readonly details: Record<string, unknown> = {},
    message: string = code,
  ) {
    super(message);
    this.name = 'AppError';
  }
}
