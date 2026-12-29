-- `prisma migrate dev` membuat shadow database sementara. Beri akun pengembangan
-- hak hanya untuk database dengan awalan itu.
GRANT ALL PRIVILEGES ON `prisma\_migrate\_shadow\_db\_%`.* TO 'stokwarung'@'%';

-- Database untuk `npm test`.
CREATE DATABASE IF NOT EXISTS `stokwarung_test`;
GRANT ALL PRIVILEGES ON `stokwarung\_test`.* TO 'stokwarung'@'%';
