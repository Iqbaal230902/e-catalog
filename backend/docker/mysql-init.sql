-- `prisma migrate dev` membuat shadow database sementara. Beri akun pengembangan
-- hak hanya untuk database dengan awalan itu.
GRANT ALL PRIVILEGES ON `prisma\_migrate\_shadow\_db\_%`.* TO 'stokwarung'@'%';
