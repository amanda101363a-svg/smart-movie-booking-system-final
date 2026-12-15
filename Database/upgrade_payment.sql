-- 付款方式升級腳本：請在 test.sql 之後執行（可重複執行）
-- 本系統的付款方式只有「臨櫃付款」（Counter）：訂票後到影城櫃台取票並付款。
USE MovieBookingSystem_New;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- 訂單付款方式
IF COL_LENGTH('Booking', 'PaymentMethod') IS NULL
    ALTER TABLE Booking ADD PaymentMethod VARCHAR(20) NOT NULL
        CONSTRAINT DF_Booking_PaymentMethod DEFAULT 'Counter'
        CONSTRAINT CK_Booking_PaymentMethod CHECK (PaymentMethod = 'Counter');
GO
