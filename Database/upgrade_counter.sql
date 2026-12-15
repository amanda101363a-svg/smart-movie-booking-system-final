-- 改成臨櫃付款：把舊資料庫（有儲值金、信用卡、LINE PAY、最新消息的版本）升級（可重複執行）
-- 全新安裝時 upgrade_payment.sql 已經是最終結構，這支腳本不會做任何事。
USE MovieBookingSystem_New;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- 1. 訂單付款方式：舊的三種方式限制拿掉，所有訂單統一改成臨櫃付款
IF EXISTS (SELECT 1 FROM sys.check_constraints
           WHERE name = 'CK_Booking_PaymentMethod' AND definition LIKE '%StoredValue%')
    ALTER TABLE Booking DROP CONSTRAINT CK_Booking_PaymentMethod;
GO

UPDATE Booking SET PaymentMethod = 'Counter'
WHERE PaymentMethod IS NULL OR PaymentMethod <> 'Counter';
GO

ALTER TABLE Booking ALTER COLUMN PaymentMethod VARCHAR(20) NOT NULL;
GO

IF NOT EXISTS (SELECT 1 FROM sys.default_constraints WHERE name = 'DF_Booking_PaymentMethod')
    ALTER TABLE Booking ADD CONSTRAINT DF_Booking_PaymentMethod DEFAULT 'Counter' FOR PaymentMethod;
GO

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Booking_PaymentMethod')
    ALTER TABLE Booking ADD CONSTRAINT CK_Booking_PaymentMethod CHECK (PaymentMethod = 'Counter');
GO

-- 2. 不再有儲值金：移除退款 Trigger 與會員餘額欄位
DROP TRIGGER IF EXISTS trg_BookingSeat_Refund;
GO

IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Member_Balance')
    ALTER TABLE Member DROP CONSTRAINT CK_Member_Balance;
GO

IF EXISTS (SELECT 1 FROM sys.default_constraints WHERE name = 'DF_Member_Balance')
    ALTER TABLE Member DROP CONSTRAINT DF_Member_Balance;
GO

IF COL_LENGTH('Member', 'Balance') IS NOT NULL
    ALTER TABLE Member DROP COLUMN Balance;
GO

-- 3. 移除最新消息
DROP TABLE IF EXISTS News;
GO

-- 4. AI 客服的規定改成和新做法一致
UPDATE FaqRule SET Content = N'本系統採臨櫃付款，訂票時不需要付款，所以取消票券不需要退款，座位會釋出給其他人訂。'
WHERE Title = N'退款方式';

UPDATE FaqRule SET Content = N'先登入會員，到「快速訂票」或電影的「訂票」按鈕，依序選日期、地區、影城、場次、張數，再選座位與票種，確認後即完成訂票，付款在取票時到影城櫃台辦理。'
WHERE Title = N'購票流程';

UPDATE FaqRule SET Content = N'付款方式只有臨櫃付款：訂票完成後，請到影城櫃台取票並付款。'
WHERE Title = N'付款方式';
GO
