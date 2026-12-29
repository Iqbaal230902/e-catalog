-- CreateTable
CREATE TABLE `Warung` (
    `id` CHAR(36) NOT NULL,
    `name` VARCHAR(100) NOT NULL,
    `address` VARCHAR(255) NULL,
    `timezone` VARCHAR(40) NOT NULL DEFAULT 'Asia/Jakarta',
    `staffCanPurchase` BOOLEAN NOT NULL DEFAULT false,
    `staffCanChangePrice` BOOLEAN NOT NULL DEFAULT true,
    `staffCanGiveCredit` BOOLEAN NOT NULL DEFAULT true,
    `expiryAlertDays` INTEGER NOT NULL DEFAULT 7,
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    `updatedAt` DATETIME(3) NOT NULL,

    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- CreateTable
CREATE TABLE `User` (
    `id` CHAR(36) NOT NULL,
    `warungId` CHAR(36) NOT NULL,
    `name` VARCHAR(80) NOT NULL,
    `phone` VARCHAR(16) NOT NULL,
    `pinHash` VARCHAR(255) NOT NULL,
    `role` ENUM('OWNER', 'STAFF') NOT NULL,
    `isActive` BOOLEAN NOT NULL DEFAULT true,
    `mustChangePin` BOOLEAN NOT NULL DEFAULT false,
    `failedAttempts` INTEGER NOT NULL DEFAULT 0,
    `lockedUntil` DATETIME(3) NULL,
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    `updatedAt` DATETIME(3) NOT NULL,

    UNIQUE INDEX `User_phone_key`(`phone`),
    INDEX `User_warungId_isActive_idx`(`warungId`, `isActive`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- CreateTable
CREATE TABLE `RefreshToken` (
    `id` CHAR(36) NOT NULL,
    `userId` CHAR(36) NOT NULL,
    `familyId` CHAR(36) NOT NULL,
    `tokenHash` CHAR(64) NOT NULL,
    `expiresAt` DATETIME(3) NOT NULL,
    `rotatedAt` DATETIME(3) NULL,
    `revokedAt` DATETIME(3) NULL,
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),

    UNIQUE INDEX `RefreshToken_tokenHash_key`(`tokenHash`),
    INDEX `RefreshToken_userId_idx`(`userId`),
    INDEX `RefreshToken_familyId_idx`(`familyId`),
    INDEX `RefreshToken_expiresAt_idx`(`expiresAt`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- CreateTable
CREATE TABLE `Category` (
    `id` CHAR(36) NOT NULL,
    `warungId` CHAR(36) NOT NULL,
    `name` VARCHAR(50) NOT NULL,
    `sortOrder` INTEGER NOT NULL DEFAULT 0,
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    `updatedAt` DATETIME(3) NOT NULL,

    UNIQUE INDEX `Category_warungId_name_key`(`warungId`, `name`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- CreateTable
CREATE TABLE `Supplier` (
    `id` CHAR(36) NOT NULL,
    `warungId` CHAR(36) NOT NULL,
    `name` VARCHAR(100) NOT NULL,
    `phone` VARCHAR(16) NULL,
    `note` VARCHAR(255) NULL,
    `archivedAt` DATETIME(3) NULL,
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    `updatedAt` DATETIME(3) NOT NULL,

    UNIQUE INDEX `Supplier_warungId_name_key`(`warungId`, `name`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- CreateTable
CREATE TABLE `Product` (
    `id` CHAR(36) NOT NULL,
    `warungId` CHAR(36) NOT NULL,
    `categoryId` CHAR(36) NULL,
    `name` VARCHAR(100) NOT NULL,
    `kind` ENUM('FRESH', 'PACKAGED') NOT NULL,
    `freshDays` INTEGER NULL,
    `minStock` DECIMAL(12, 3) NOT NULL DEFAULT 0,
    `stockQty` DECIMAL(12, 3) NOT NULL DEFAULT 0,
    `avgCost` DECIMAL(14, 4) NOT NULL DEFAULT 0,
    `imagePath` VARCHAR(255) NULL,
    `archivedAt` DATETIME(3) NULL,
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    `updatedAt` DATETIME(3) NOT NULL,

    INDEX `Product_warungId_archivedAt_categoryId_idx`(`warungId`, `archivedAt`, `categoryId`),
    INDEX `Product_warungId_updatedAt_id_idx`(`warungId`, `updatedAt`, `id`),
    UNIQUE INDEX `Product_warungId_name_key`(`warungId`, `name`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- CreateTable
CREATE TABLE `ProductUnit` (
    `id` CHAR(36) NOT NULL,
    `warungId` CHAR(36) NOT NULL,
    `productId` CHAR(36) NOT NULL,
    `name` VARCHAR(20) NOT NULL,
    `factor` DECIMAL(12, 4) NOT NULL,
    `isBase` BOOLEAN NOT NULL DEFAULT false,
    `sellPrice` INTEGER NOT NULL,
    `barcode` VARCHAR(32) NULL,
    `archivedAt` DATETIME(3) NULL,
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    `updatedAt` DATETIME(3) NOT NULL,

    UNIQUE INDEX `ProductUnit_productId_name_key`(`productId`, `name`),
    UNIQUE INDEX `ProductUnit_warungId_barcode_key`(`warungId`, `barcode`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- CreateTable
CREATE TABLE `PriceHistory` (
    `id` CHAR(36) NOT NULL,
    `productUnitId` CHAR(36) NOT NULL,
    `oldPrice` INTEGER NULL,
    `newPrice` INTEGER NOT NULL,
    `changedById` CHAR(36) NOT NULL,
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),

    INDEX `PriceHistory_productUnitId_createdAt_idx`(`productUnitId`, `createdAt`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- CreateTable
CREATE TABLE `StockBatch` (
    `id` CHAR(36) NOT NULL,
    `productId` CHAR(36) NOT NULL,
    `qtyInitial` DECIMAL(12, 3) NOT NULL,
    `qtyRemaining` DECIMAL(12, 3) NOT NULL,
    `receivedAt` DATETIME(3) NOT NULL,
    `expiresOn` DATE NULL,
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),

    INDEX `StockBatch_productId_expiresOn_receivedAt_idx`(`productId`, `expiresOn`, `receivedAt`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- CreateTable
CREATE TABLE `StockTransaction` (
    `id` CHAR(36) NOT NULL,
    `warungId` CHAR(36) NOT NULL,
    `type` ENUM('OPENING', 'PURCHASE', 'SALE', 'WASTE', 'ADJUSTMENT') NOT NULL,
    `status` ENUM('POSTED', 'VOIDED') NOT NULL DEFAULT 'POSTED',
    `clientRef` CHAR(36) NOT NULL,
    `payloadHash` CHAR(64) NOT NULL,
    `occurredAt` DATETIME(3) NOT NULL,
    `supplierId` CHAR(36) NULL,
    `customerId` CHAR(36) NULL,
    `opnameId` CHAR(36) NULL,
    `note` VARCHAR(255) NULL,
    `totalAmount` INTEGER NOT NULL DEFAULT 0,
    `totalCost` INTEGER NOT NULL DEFAULT 0,
    `paidAmount` INTEGER NOT NULL DEFAULT 0,
    `debtAmount` INTEGER NOT NULL DEFAULT 0,
    `createdById` CHAR(36) NOT NULL,
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    `voidedById` CHAR(36) NULL,
    `voidedAt` DATETIME(3) NULL,
    `voidReason` VARCHAR(255) NULL,

    UNIQUE INDEX `StockTransaction_opnameId_key`(`opnameId`),
    INDEX `StockTransaction_warungId_status_type_occurredAt_idx`(`warungId`, `status`, `type`, `occurredAt`),
    INDEX `StockTransaction_warungId_occurredAt_id_idx`(`warungId`, `occurredAt`, `id`),
    INDEX `StockTransaction_customerId_occurredAt_idx`(`customerId`, `occurredAt`),
    UNIQUE INDEX `StockTransaction_warungId_clientRef_key`(`warungId`, `clientRef`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- CreateTable
CREATE TABLE `StockTransactionItem` (
    `id` CHAR(36) NOT NULL,
    `transactionId` CHAR(36) NOT NULL,
    `productId` CHAR(36) NOT NULL,
    `productUnitId` CHAR(36) NOT NULL,
    `productName` VARCHAR(100) NOT NULL,
    `unitName` VARCHAR(20) NOT NULL,
    `factor` DECIMAL(12, 4) NOT NULL,
    `priceMode` ENUM('QTY', 'NOMINAL') NOT NULL DEFAULT 'QTY',
    `qty` DECIMAL(12, 3) NOT NULL,
    `qtyBase` DECIMAL(12, 3) NOT NULL,
    `listPrice` INTEGER NOT NULL DEFAULT 0,
    `unitPrice` INTEGER NOT NULL DEFAULT 0,
    `subtotal` INTEGER NOT NULL DEFAULT 0,
    `costPerBase` DECIMAL(14, 4) NOT NULL,
    `costTotal` INTEGER NOT NULL DEFAULT 0,
    `avgCostBefore` DECIMAL(14, 4) NOT NULL,
    `wasteReason` ENUM('ROTTEN', 'DAMAGED', 'EXPIRED', 'SHRINKAGE', 'OWN_USE', 'OTHER') NULL,

    INDEX `StockTransactionItem_transactionId_idx`(`transactionId`),
    INDEX `StockTransactionItem_productId_idx`(`productId`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- CreateTable
CREATE TABLE `StockMovement` (
    `id` BIGINT NOT NULL AUTO_INCREMENT,
    `productId` CHAR(36) NOT NULL,
    `itemId` CHAR(36) NOT NULL,
    `batchId` CHAR(36) NULL,
    `qtyChange` DECIMAL(12, 3) NOT NULL,
    `balanceAfter` DECIMAL(12, 3) NOT NULL,
    `isReversal` BOOLEAN NOT NULL DEFAULT false,
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),

    INDEX `StockMovement_productId_id_idx`(`productId`, `id`),
    INDEX `StockMovement_itemId_idx`(`itemId`),
    INDEX `StockMovement_batchId_idx`(`batchId`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- CreateTable
CREATE TABLE `StockOpname` (
    `id` CHAR(36) NOT NULL,
    `warungId` CHAR(36) NOT NULL,
    `activeKey` CHAR(36) NULL,
    `status` ENUM('DRAFT', 'COMPLETED', 'CANCELLED') NOT NULL DEFAULT 'DRAFT',
    `note` VARCHAR(255) NULL,
    `createdById` CHAR(36) NOT NULL,
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    `completedAt` DATETIME(3) NULL,

    UNIQUE INDEX `StockOpname_activeKey_key`(`activeKey`),
    INDEX `StockOpname_warungId_createdAt_idx`(`warungId`, `createdAt`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- CreateTable
CREATE TABLE `StockOpnameItem` (
    `id` CHAR(36) NOT NULL,
    `opnameId` CHAR(36) NOT NULL,
    `productId` CHAR(36) NOT NULL,
    `systemQty` DECIMAL(12, 3) NOT NULL,
    `countedQty` DECIMAL(12, 3) NOT NULL,
    `countedAt` DATETIME(3) NOT NULL,

    UNIQUE INDEX `StockOpnameItem_opnameId_productId_key`(`opnameId`, `productId`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- CreateTable
CREATE TABLE `Customer` (
    `id` CHAR(36) NOT NULL,
    `warungId` CHAR(36) NOT NULL,
    `name` VARCHAR(80) NOT NULL,
    `phone` VARCHAR(16) NULL,
    `note` VARCHAR(255) NULL,
    `debtLimit` INTEGER NULL,
    `debtBalance` INTEGER NOT NULL DEFAULT 0,
    `debtSince` DATETIME(3) NULL,
    `lastPaymentAt` DATETIME(3) NULL,
    `archivedAt` DATETIME(3) NULL,
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    `updatedAt` DATETIME(3) NOT NULL,

    INDEX `Customer_warungId_name_idx`(`warungId`, `name`),
    INDEX `Customer_warungId_updatedAt_id_idx`(`warungId`, `updatedAt`, `id`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- CreateTable
CREATE TABLE `DebtRecord` (
    `id` CHAR(36) NOT NULL,
    `warungId` CHAR(36) NOT NULL,
    `customerId` CHAR(36) NOT NULL,
    `type` ENUM('OPENING', 'PAYMENT', 'WRITE_OFF') NOT NULL,
    `status` ENUM('POSTED', 'VOIDED') NOT NULL DEFAULT 'POSTED',
    `clientRef` CHAR(36) NOT NULL,
    `payloadHash` CHAR(64) NOT NULL,
    `amount` INTEGER NOT NULL,
    `occurredAt` DATETIME(3) NOT NULL,
    `note` VARCHAR(255) NULL,
    `createdById` CHAR(36) NOT NULL,
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    `voidedById` CHAR(36) NULL,
    `voidedAt` DATETIME(3) NULL,
    `voidReason` VARCHAR(255) NULL,

    INDEX `DebtRecord_warungId_status_type_occurredAt_idx`(`warungId`, `status`, `type`, `occurredAt`),
    INDEX `DebtRecord_customerId_occurredAt_idx`(`customerId`, `occurredAt`),
    UNIQUE INDEX `DebtRecord_warungId_clientRef_key`(`warungId`, `clientRef`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- CreateTable
CREATE TABLE `DebtEntry` (
    `id` BIGINT NOT NULL AUTO_INCREMENT,
    `customerId` CHAR(36) NOT NULL,
    `transactionId` CHAR(36) NULL,
    `debtRecordId` CHAR(36) NULL,
    `amount` INTEGER NOT NULL,
    `balanceAfter` INTEGER NOT NULL,
    `isReversal` BOOLEAN NOT NULL DEFAULT false,
    `occurredAt` DATETIME(3) NOT NULL,
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),

    INDEX `DebtEntry_customerId_id_idx`(`customerId`, `id`),
    INDEX `DebtEntry_transactionId_idx`(`transactionId`),
    INDEX `DebtEntry_debtRecordId_idx`(`debtRecordId`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- AddForeignKey
ALTER TABLE `User` ADD CONSTRAINT `User_warungId_fkey` FOREIGN KEY (`warungId`) REFERENCES `Warung`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `RefreshToken` ADD CONSTRAINT `RefreshToken_userId_fkey` FOREIGN KEY (`userId`) REFERENCES `User`(`id`) ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `Category` ADD CONSTRAINT `Category_warungId_fkey` FOREIGN KEY (`warungId`) REFERENCES `Warung`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `Supplier` ADD CONSTRAINT `Supplier_warungId_fkey` FOREIGN KEY (`warungId`) REFERENCES `Warung`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `Product` ADD CONSTRAINT `Product_warungId_fkey` FOREIGN KEY (`warungId`) REFERENCES `Warung`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `Product` ADD CONSTRAINT `Product_categoryId_fkey` FOREIGN KEY (`categoryId`) REFERENCES `Category`(`id`) ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `ProductUnit` ADD CONSTRAINT `ProductUnit_warungId_fkey` FOREIGN KEY (`warungId`) REFERENCES `Warung`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `ProductUnit` ADD CONSTRAINT `ProductUnit_productId_fkey` FOREIGN KEY (`productId`) REFERENCES `Product`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `PriceHistory` ADD CONSTRAINT `PriceHistory_productUnitId_fkey` FOREIGN KEY (`productUnitId`) REFERENCES `ProductUnit`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `PriceHistory` ADD CONSTRAINT `PriceHistory_changedById_fkey` FOREIGN KEY (`changedById`) REFERENCES `User`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `StockBatch` ADD CONSTRAINT `StockBatch_productId_fkey` FOREIGN KEY (`productId`) REFERENCES `Product`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `StockTransaction` ADD CONSTRAINT `StockTransaction_warungId_fkey` FOREIGN KEY (`warungId`) REFERENCES `Warung`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `StockTransaction` ADD CONSTRAINT `StockTransaction_supplierId_fkey` FOREIGN KEY (`supplierId`) REFERENCES `Supplier`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `StockTransaction` ADD CONSTRAINT `StockTransaction_customerId_fkey` FOREIGN KEY (`customerId`) REFERENCES `Customer`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `StockTransaction` ADD CONSTRAINT `StockTransaction_opnameId_fkey` FOREIGN KEY (`opnameId`) REFERENCES `StockOpname`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `StockTransaction` ADD CONSTRAINT `StockTransaction_createdById_fkey` FOREIGN KEY (`createdById`) REFERENCES `User`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `StockTransaction` ADD CONSTRAINT `StockTransaction_voidedById_fkey` FOREIGN KEY (`voidedById`) REFERENCES `User`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `StockTransactionItem` ADD CONSTRAINT `StockTransactionItem_transactionId_fkey` FOREIGN KEY (`transactionId`) REFERENCES `StockTransaction`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `StockTransactionItem` ADD CONSTRAINT `StockTransactionItem_productId_fkey` FOREIGN KEY (`productId`) REFERENCES `Product`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `StockTransactionItem` ADD CONSTRAINT `StockTransactionItem_productUnitId_fkey` FOREIGN KEY (`productUnitId`) REFERENCES `ProductUnit`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `StockMovement` ADD CONSTRAINT `StockMovement_productId_fkey` FOREIGN KEY (`productId`) REFERENCES `Product`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `StockMovement` ADD CONSTRAINT `StockMovement_itemId_fkey` FOREIGN KEY (`itemId`) REFERENCES `StockTransactionItem`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `StockMovement` ADD CONSTRAINT `StockMovement_batchId_fkey` FOREIGN KEY (`batchId`) REFERENCES `StockBatch`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `StockOpname` ADD CONSTRAINT `StockOpname_warungId_fkey` FOREIGN KEY (`warungId`) REFERENCES `Warung`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `StockOpname` ADD CONSTRAINT `StockOpname_createdById_fkey` FOREIGN KEY (`createdById`) REFERENCES `User`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `StockOpnameItem` ADD CONSTRAINT `StockOpnameItem_opnameId_fkey` FOREIGN KEY (`opnameId`) REFERENCES `StockOpname`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `StockOpnameItem` ADD CONSTRAINT `StockOpnameItem_productId_fkey` FOREIGN KEY (`productId`) REFERENCES `Product`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `Customer` ADD CONSTRAINT `Customer_warungId_fkey` FOREIGN KEY (`warungId`) REFERENCES `Warung`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `DebtRecord` ADD CONSTRAINT `DebtRecord_warungId_fkey` FOREIGN KEY (`warungId`) REFERENCES `Warung`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `DebtRecord` ADD CONSTRAINT `DebtRecord_customerId_fkey` FOREIGN KEY (`customerId`) REFERENCES `Customer`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `DebtRecord` ADD CONSTRAINT `DebtRecord_createdById_fkey` FOREIGN KEY (`createdById`) REFERENCES `User`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `DebtRecord` ADD CONSTRAINT `DebtRecord_voidedById_fkey` FOREIGN KEY (`voidedById`) REFERENCES `User`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `DebtEntry` ADD CONSTRAINT `DebtEntry_customerId_fkey` FOREIGN KEY (`customerId`) REFERENCES `Customer`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `DebtEntry` ADD CONSTRAINT `DebtEntry_transactionId_fkey` FOREIGN KEY (`transactionId`) REFERENCES `StockTransaction`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `DebtEntry` ADD CONSTRAINT `DebtEntry_debtRecordId_fkey` FOREIGN KEY (`debtRecordId`) REFERENCES `DebtRecord`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- CHECK constraint dari schema.md bagian 5.3 (ditulis manual, Prisma belum mendukungnya)
ALTER TABLE `ProductUnit`
  ADD CONSTRAINT `chk_unit_factor` CHECK (`factor` > 0),
  ADD CONSTRAINT `chk_unit_base` CHECK (`isBase` = FALSE OR `factor` = 1),
  ADD CONSTRAINT `chk_unit_price` CHECK (`sellPrice` >= 0);

ALTER TABLE `Product`
  ADD CONSTRAINT `chk_product_min` CHECK (`minStock` >= 0),
  ADD CONSTRAINT `chk_product_cost` CHECK (`avgCost` >= 0);

ALTER TABLE `StockBatch`
  ADD CONSTRAINT `chk_batch_qty` CHECK (`qtyRemaining` >= 0 AND `qtyRemaining` <= `qtyInitial`);

ALTER TABLE `StockOpnameItem`
  ADD CONSTRAINT `chk_opname_counted` CHECK (`countedQty` >= 0);

ALTER TABLE `StockTransaction`
  ADD CONSTRAINT `chk_tx_payment` CHECK (`paidAmount` >= 0 AND `debtAmount` >= 0);

ALTER TABLE `Customer`
  ADD CONSTRAINT `chk_customer_limit` CHECK (`debtLimit` IS NULL OR `debtLimit` >= 0);

ALTER TABLE `DebtRecord`
  ADD CONSTRAINT `chk_debt_amount` CHECK (`amount` > 0);
