-- MDash & OneUp ERP Migration 019 (Idempotent / MariaDB 10+ & MySQL-safe)
-- Allow NULL customer_id on erp_invoices so unlinked legacy Main Tracker & uploaded invoice rows
-- (where customerID = 0 / account_name not yet matched to customer table) sync cleanly into OneUp ERP.

SET SQL_MODE = "NO_AUTO_VALUE_ON_ZERO";
SET NAMES utf8mb4;

SET @has_erp_inv = (
    SELECT COUNT(*) FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'erp_invoices'
);

SET @is_nullable_cust = (
    SELECT CASE WHEN UPPER(COALESCE(IS_NULLABLE, 'NO')) = 'YES' THEN 1 ELSE 0 END
    FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'erp_invoices' AND COLUMN_NAME = 'customer_id'
    LIMIT 1
);

SET @fk_inv_exists = (
    SELECT COUNT(*) FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS
    WHERE CONSTRAINT_SCHEMA = DATABASE()
      AND TABLE_NAME = 'erp_invoices'
      AND CONSTRAINT_NAME = 'fk_erp_inv_customer'
);

SET @sql_drop_fk_inv = IF(
    @has_erp_inv > 0 AND @fk_inv_exists > 0 AND COALESCE(@is_nullable_cust, 0) = 0,
    'ALTER TABLE `erp_invoices` DROP FOREIGN KEY `fk_erp_inv_customer`',
    'SELECT 1'
);
PREPARE stmt_drop_fk_inv FROM @sql_drop_fk_inv;
EXECUTE stmt_drop_fk_inv;
DEALLOCATE PREPARE stmt_drop_fk_inv;

SET @sql_mod_inv_cust = IF(
    @has_erp_inv > 0 AND COALESCE(@is_nullable_cust, 0) = 0,
    'ALTER TABLE `erp_invoices` MODIFY COLUMN `customer_id` INT(11) NULL DEFAULT NULL',
    'SELECT 1'
);
PREPARE stmt_mod_inv_cust FROM @sql_mod_inv_cust;
EXECUTE stmt_mod_inv_cust;
DEALLOCATE PREPARE stmt_mod_inv_cust;

-- Normalize any orphan or zero customer_id values on erp_invoices to NULL
SET @sql_clear_inv_orphans = IF(
    @has_erp_inv > 0,
    'UPDATE `erp_invoices` i LEFT JOIN `customer` c ON c.`customer_id` = i.`customer_id` SET i.`customer_id` = NULL WHERE i.`customer_id` IS NOT NULL AND c.`customer_id` IS NULL',
    'SELECT 1'
);
PREPARE stmt_clear_inv_orphans FROM @sql_clear_inv_orphans;
EXECUTE stmt_clear_inv_orphans;
DEALLOCATE PREPARE stmt_clear_inv_orphans;

-- Re-attach fk_erp_inv_customer permitting NULL customer_id while validating non-NULL references
SET @fk_inv_exists_after = (
    SELECT COUNT(*) FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS
    WHERE CONSTRAINT_SCHEMA = DATABASE()
      AND TABLE_NAME = 'erp_invoices'
      AND CONSTRAINT_NAME = 'fk_erp_inv_customer'
);
SET @inv_orphans_after = IF(
    @has_erp_inv > 0,
    (
        SELECT COUNT(*) FROM `erp_invoices` i
        LEFT JOIN `customer` c ON c.`customer_id` = i.`customer_id`
        WHERE i.`customer_id` IS NOT NULL AND c.`customer_id` IS NULL
    ),
    1
);
SET @sql_add_fk_inv = IF(
    @has_erp_inv > 0 AND @fk_inv_exists_after = 0 AND @inv_orphans_after = 0,
    'ALTER TABLE `erp_invoices` ADD CONSTRAINT `fk_erp_inv_customer` FOREIGN KEY (`customer_id`) REFERENCES `customer` (`customer_id`) ON UPDATE CASCADE ON DELETE SET NULL',
    'SELECT 1'
);
PREPARE stmt_add_fk_inv FROM @sql_add_fk_inv;
EXECUTE stmt_add_fk_inv;
DEALLOCATE PREPARE stmt_add_fk_inv;
