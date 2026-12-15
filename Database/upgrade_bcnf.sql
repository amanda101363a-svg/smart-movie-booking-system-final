-- BCNF 修正：SessionSeat 加流水號主鍵，BookingSeat 改成只記 SessionSeatID（可重複執行）
-- 原本 BookingSeat 同時存 BookingID 與 SessionID，而 BookingID -> SessionID，違反 BCNF。
-- 改後 BookingSeat 不再存 SessionID / SeatID，座位由 SessionSeatID 對應到 (場次, 座位)。
-- 全新安裝時 test.sql 已是新結構，這支腳本不會做任何事。
-- 舊資料庫執行完之後，請再執行 upgrade_admin.sql（更新取消票券的預存程序）。
USE MovieBookingSystem_New;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF COL_LENGTH('BookingSeat', 'SessionID') IS NOT NULL
BEGIN
    BEGIN TRANSACTION;

    -- 1. 先拿掉舊的外鍵與索引
    IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_BookingSeat_SessionSeat')
        ALTER TABLE BookingSeat DROP CONSTRAINT FK_BookingSeat_SessionSeat;
    DROP INDEX IF EXISTS UX_BookingSeat_ActiveSeat ON BookingSeat;

    -- 2. SessionSeat：新增流水號當主鍵，(SessionID, SeatID) 改為唯一
    IF COL_LENGTH('SessionSeat', 'SessionSeatID') IS NULL
        EXEC (N'ALTER TABLE SessionSeat ADD SessionSeatID INT IDENTITY(1,1) NOT NULL');
    ALTER TABLE SessionSeat DROP CONSTRAINT PK_SessionSeat;
    EXEC (N'ALTER TABLE SessionSeat ADD CONSTRAINT PK_SessionSeat PRIMARY KEY (SessionSeatID)');
    EXEC (N'ALTER TABLE SessionSeat ADD CONSTRAINT UQ_SessionSeat_Seat UNIQUE (SessionID, SeatID)');

    -- 3. BookingSeat：用 SessionSeatID 取代 SessionID + SeatID
    EXEC (N'ALTER TABLE BookingSeat ADD SessionSeatID INT NULL');
    EXEC (N'UPDATE bs SET bs.SessionSeatID = ss.SessionSeatID
            FROM BookingSeat bs
            INNER JOIN SessionSeat ss ON ss.SessionID = bs.SessionID AND ss.SeatID = bs.SeatID');
    EXEC (N'ALTER TABLE BookingSeat ALTER COLUMN SessionSeatID INT NOT NULL');
    EXEC (N'ALTER TABLE BookingSeat ADD CONSTRAINT FK_BookingSeat_SessionSeat
            FOREIGN KEY (SessionSeatID) REFERENCES SessionSeat(SessionSeatID)');
    EXEC (N'ALTER TABLE BookingSeat DROP COLUMN SessionID, SeatID');
    EXEC (N'CREATE UNIQUE INDEX UX_BookingSeat_ActiveSeat
            ON BookingSeat(SessionSeatID) WHERE TicketStatus = ''Active''');

    COMMIT TRANSACTION;
END
GO

-- 4. 訂票預存程序改用 SessionSeatID
CREATE OR ALTER PROCEDURE [dbo].[usp_AddBookingSeats]
    @BookingID INT,
    @MemberID INT,
    @SessionID INT,
    @TicketTypeID INT,
    @SeatIDs dbo.SeatIDList READONLY
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @SeatCount INT;
        DECLARE @ExistingCount INT;
        DECLARE @DiscountRate DECIMAL(5,2);
        DECLARE @BasePrice DECIMAL(10,2);
        DECLARE @Price DECIMAL(10,2);

        -- 本次購買的座位數量
        SELECT @SeatCount = COUNT(*)
        FROM @SeatIDs;

        IF @SeatCount = 0
            THROW 50001, N'請至少選擇一個座位。', 1;

        -- 鎖定訂單，避免同一訂單同時新增多批票券
        IF NOT EXISTS (
            SELECT 1
            FROM Booking WITH (UPDLOCK, HOLDLOCK)
            WHERE BookingID = @BookingID
              AND MemberID = @MemberID
              AND SessionID = @SessionID
              AND Status = 'Confirmed'
        )
            THROW 50002, N'訂單不存在或目前無法購票。', 1;

        -- 計算目前有效票數
        SELECT @ExistingCount = COUNT(*)
        FROM BookingSeat
        WHERE BookingID = @BookingID
          AND TicketStatus = 'Active';

        -- 最多六張
        IF @ExistingCount + @SeatCount > 6
            THROW 50003, N'每筆訂單最多只能購買六張電影票。', 1;

        -- 取得票種折扣
        SELECT @DiscountRate = DiscountRate
        FROM TicketType
        WHERE TicketTypeID = @TicketTypeID
          AND IsActive = 1;

        IF @DiscountRate IS NULL
            THROW 50004, N'票種不存在或已停用。', 1;

        -- 取得場次票價
        SELECT @BasePrice = TicketBasePrice
        FROM MovieSession
        WHERE SessionID = @SessionID;

        IF @BasePrice IS NULL
            THROW 50005, N'找不到電影場次。', 1;

        SET @Price = ROUND(@BasePrice * @DiscountRate, 2);

        -- 確認所有座位都屬於該場次，且目前可購買
        IF EXISTS (
            SELECT 1
            FROM @SeatIDs x
            LEFT JOIN SessionSeat ss WITH (UPDLOCK, HOLDLOCK)
                ON ss.SessionID = @SessionID
               AND ss.SeatID = x.SeatID
            WHERE ss.SeatID IS NULL
               OR ss.Status <> 'Available'
        )
            THROW 50006, N'部分座位已售出或不存在，請重新選擇。', 1;

        -- 鎖定並更新座位
        UPDATE ss
        SET Status = 'Sold'
        FROM SessionSeat ss
        INNER JOIN @SeatIDs x
            ON x.SeatID = ss.SeatID
        WHERE ss.SessionID = @SessionID
          AND ss.Status = 'Available';

        IF @@ROWCOUNT <> @SeatCount
            THROW 50007, N'座位更新失敗，請重新選擇。', 1;

        -- 新增電影票
        INSERT INTO BookingSeat
        (
            BookingID,
            SessionSeatID,
            TicketTypeID,
            TicketNumber,
            Price,
            TicketStatus
        )
        SELECT
            @BookingID,
            ss.SessionSeatID,
            @TicketTypeID,
            CONCAT(
                'T',
                @BookingID,
                '-',
                x.SeatID,
                '-',
                REPLACE(CONVERT(VARCHAR(36), NEWID()), '-', '')
            ),
            @Price,
            'Active'
        FROM @SeatIDs x
        INNER JOIN SessionSeat ss
            ON ss.SessionID = @SessionID
           AND ss.SeatID = x.SeatID;

        -- 更新訂單金額
        UPDATE Booking
        SET TotalAmount = (
            SELECT ISNULL(SUM(Price), 0)
            FROM BookingSeat
            WHERE BookingID = @BookingID
              AND TicketStatus = 'Active'
        )
        WHERE BookingID = @BookingID;

        COMMIT TRANSACTION;

        PRINT N'訂票成功。';

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH
END;
GO
